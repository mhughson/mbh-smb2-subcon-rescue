# Copyright (c) 2026 mbh-smb2 contributors
param(
    [string]$Rom = (Join-Path $PSScriptRoot 'Super Mario Bros. 2 (USA).nes')
)

$ErrorActionPreference = 'Stop'
$source = Get-Item -LiteralPath $Rom
$image = [IO.File]::ReadAllBytes($source.FullName)
if ($image.Length -ne 262160 -or
    [Text.Encoding]::ASCII.GetString($image, 0, 4) -cne "NES$([char]0x1A)" -or
    $image[4] -ne 8 -or $image[5] -ne 16 -or $image[6] -ne 0x40 -or
    $image[7] -notin @(0, 8) -or
    ($image[7] -eq 8 -and ($image[8] -ne 0 -or $image[9] -ne 0))) {
    throw 'Expected a headered Super Mario Bros. 2 (USA) PRG0 ROM (262,160 bytes, MMC3, iNES or NES 2.0).'
}

$expected = 'cba920f9394733c82253685d7783f26a3033ba58a94623e9abf7892329b969b9'
$payload = [IO.MemoryStream]::new($image)
try {
    $payload.Position = 16
    $actual = (Get-FileHash -InputStream $payload -Algorithm SHA256).Hash
} finally {
    $payload.Dispose()
}
if ($actual -ne $expected) {
    Write-Warning "Expected an unmodified Super Mario Bros. 2 (USA) PRG0 ROM (PRG+CHR SHA-256 $expected; got $actual). Continuing with the patch; the result may not work."
}

$patch = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'smb2-subcon-rescue.ips'))
$end = $patch.Length - 3
if ($end -le 5 -or [Text.Encoding]::ASCII.GetString($patch, 0, 5) -cne 'PATCH' -or
    [Text.Encoding]::ASCII.GetString($patch, $end, 3) -cne 'EOF') {
    throw 'Invalid smb2-subcon-rescue.ips header or trailer.'
}

# The patch uses literal records for both code (PRG) and sprite art (CHR).
$p = 5
while ($p -lt $end) {
    if ($p + 5 -gt $end) { throw 'Truncated IPS record.' }
    $offset = $patch[$p] * 65536 + $patch[$p+1] * 256 + $patch[$p+2]
    $length = $patch[$p+3] * 256 + $patch[$p+4]
    $p += 5
    if (!$length -or $p + $length -gt $end -or $offset -lt 16 -or $offset + $length -gt $image.Length) {
        throw "Invalid ROM patch record at byte $($p - 5)."
    }
    [Array]::Copy($patch, $p, $image, $offset, $length)
    $p += $length
}

$output = Join-Path $source.DirectoryName 'Super Mario Bros. 2 Subcon Rescue.nes'
if ($output -eq $source.FullName) {
    throw 'The input ROM already has the output filename. Rename the original ROM before applying the patch.'
}
[IO.File]::WriteAllBytes($output, $image)
Write-Output "Created $output"
