# Copyright (c) 2026 mbh-smb2 contributors
param(
    [switch]$CustomHeads
)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'build.ps1') -CustomHeads:$CustomHeads
& (Join-Path $PSScriptRoot 'apply.ps1')
Start-Process -FilePath (Join-Path $PSScriptRoot 'Super Mario Bros. 2 Subcon Rescue.nes') -ErrorAction Stop
