# Copyright (c) 2026 mbh-smb2 contributors
param(
    [switch]$CustomHeads
)

$ErrorActionPreference = 'Stop'
$compiler = Join-Path $PSScriptRoot '.tools\cc65\bin\cl65.exe'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf)) {
    $compiler = (Get-Command cl65 -CommandType Application -ErrorAction Stop).Source
}
$chr = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'hud-heads.chr'))
if ($chr.Length -ne 4096) {
    throw 'Expected hud-heads.chr to be a 4 KiB NES 2bpp CHR bank.'
}

function Get-HudPixel([int]$X, [int]$Y) {
    $tile = ($Y -shr 3) * 16 + ($X -shr 3)
    $offset = $tile * 16 + ($Y -band 7)
    $bit = 7 - ($X -band 7)
    return (($chr[$offset] -shr $bit) -band 1) + 2 * (($chr[$offset + 8] -shr $bit) -band 1)
}

$definitions = @('.if USE_GAME_HEADS')
$names = @('MarioFace', 'LuigiFace', 'ToadFace', 'PeachFace')
for ($variant = 0; $variant -lt 2; $variant++) {
    if ($variant -ne 0) { $definitions += '.else' }
    for ($head = 0; $head -lt $names.Count; $head++) {
        $pixels = [Text.StringBuilder]::new(256)
        for ($y = 0; $y -lt 16; $y++) {
            for ($x = 0; $x -lt 16; $x++) {
                $color = Get-HudPixel ($variant * 16 + $x) ($head * 16 + $y)
                [void]$pixels.Append('.#rw'[$color])
            }
        }
        $definitions += '.define {0} "{1}"' -f $names[$head], $pixels.ToString()
    }
}
$definitions += '.endif'

$ring = New-Object byte[] 32
$ringColumn = 0
if ($CustomHeads) { $ringColumn = 2 }
for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 8; $x++) {
        if ((Get-HudPixel ($ringColumn * 8 + $x) (64 + $y)) -ne
            (Get-HudPixel ($ringColumn * 8 + 15 - $x) (64 + $y))) {
            throw 'The empty ring in hud-heads.chr must be horizontally symmetric; the game mirrors its left half.'
        }
    }
}
[Array]::Copy($chr, 8 * 256 + $ringColumn * 16, $ring, 0, 16)
[Array]::Copy($chr, 9 * 256 + $ringColumn * 16, $ring, 16, 16)

$work = Join-Path ([IO.Path]::GetTempPath()) ('smb2-build-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $work
Push-Location -LiteralPath $PSScriptRoot
try {
    [IO.File]::WriteAllLines((Join-Path $work 'hud-heads.inc'), $definitions, [Text.Encoding]::ASCII)
    [IO.File]::WriteAllBytes((Join-Path $work 'hud-ring.chr'), $ring)
    $style = 1
    if ($CustomHeads) { $style = 0 }
    $output = Join-Path $work 'smb2-subcon-rescue.ips'
    & $compiler -t none --asm-include-dir $work --bin-include-dir $work --asm-define "USE_GAME_HEADS=$style" -o $output .\switch.s
    if ($LASTEXITCODE -ne 0) {
        throw "IPS assembly failed with exit code $LASTEXITCODE."
    }
    $destination = Join-Path $PSScriptRoot 'smb2-subcon-rescue.ips'
    Move-Item -LiteralPath $output -Destination $destination -Force
    Write-Output "Created $destination"
} finally {
    Pop-Location
    Remove-Item -LiteralPath $work -Recurse -Force
}
