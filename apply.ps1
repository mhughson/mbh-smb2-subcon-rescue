# Copyright (c) 2026 mbh-smb2 contributors
param(
    [string]$Rom = (Join-Path $PSScriptRoot 'Super Mario Bros. 2 (USA).nes')
)

$ErrorActionPreference = 'Stop'
$source = Get-Item -LiteralPath $Rom
$expected = '47ba60fad332fdea5ae44b7979fe1ee78de1d316ee027fea2ad5fe3c0d86f25a'
if ((Get-FileHash -LiteralPath $source.FullName -Algorithm SHA256).Hash -ne $expected) {
    throw "Expected an unmodified, headered Super Mario Bros. 2 (USA) PRG0 ROM (SHA-256 $expected)."
}

$image = [IO.File]::ReadAllBytes($source.FullName)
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

$output = Join-Path $source.DirectoryName ($source.BaseName + ' - Select.nes')
[IO.File]::WriteAllBytes($output, $image)
Write-Output "Created $output"
