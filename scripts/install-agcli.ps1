# Copyright (c) 2026 aglow contributors.
# SPDX-License-Identifier: Apache-2.0
#
# One-click Windows PowerShell installer for agcli (Aglow Sandbox CLI).

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:AGLOW_CLI_VERSION) { $env:AGLOW_CLI_VERSION } else { "latest" }),
    [string]$BaseUrl = $(if ($env:AGLOW_DOWNLOAD_BASE_URL) { $env:AGLOW_DOWNLOAD_BASE_URL } else { "https://github.com/AglowOrg/aglow/releases" }),
    [string]$InstallDir = $(if ($env:AGLOW_INSTALL_DIR) { $env:AGLOW_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "aglow\bin" }),
    [string]$Auth = $(if ($env:AGLOW_REGISTRY_AUTH) { $env:AGLOW_REGISTRY_AUTH } else { "" }),
    [switch]$SkipVerify
)

$ErrorActionPreference = "Stop"
$BaseUrl = $BaseUrl.TrimEnd("/")

function Get-DownloadHeaders {
    $headers = @{}
    if (-not [string]::IsNullOrEmpty($Auth)) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Auth)
        $encoded = [Convert]::ToBase64String($bytes)
        $headers["Authorization"] = "Basic $encoded"
    }
    return $headers
}

function Invoke-AgcliDownload {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$OutFile
    )
    $headers = Get-DownloadHeaders
    try {
        Invoke-WebRequest -Uri $Url -Headers $headers -OutFile $OutFile -UseBasicParsing
    } catch {
        $statusCode = $null
        if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
            $statusCode = [int]$_.Exception.Response.StatusCode
        }
        if ($statusCode -eq 401 -or $statusCode -eq 403) {
            throw "Download denied (HTTP $statusCode) for $Url. Pass -Auth '<user:token>' or set AGLOW_REGISTRY_AUTH, or specify a public mirror via -BaseUrl."
        }
        throw "Failed to download $Url : $($_.Exception.Message)"
    }
}

$archRaw = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
switch ($archRaw.ToUpperInvariant()) {
    "AMD64" { $arch = "amd64" }
    "X86_64" { $arch = "amd64" }
    "ARM64" { $arch = "arm64" }
    default { throw "Unsupported Windows architecture '$archRaw' (supported: amd64, arm64)." }
}

$asset = "agcli-windows-$arch.exe"
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("agcli-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $isGitHubReleases = $BaseUrl.EndsWith("/releases")
    if ($Version -eq "latest") {
        $versionFile = Join-Path $tmpDir "VERSION"
        $latestUrl = if ($isGitHubReleases) { "$BaseUrl/latest/download/VERSION" } else { "$BaseUrl/latest/VERSION" }
        Write-Host "Resolving latest agcli version from $latestUrl ..."
        Invoke-AgcliDownload -Url $latestUrl -OutFile $versionFile
        $Version = (Get-Content -Path $versionFile -Raw).Trim()
    }

    if ($Version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$') {
        throw "Invalid semver version '$Version'."
    }

    $binUrl = if ($isGitHubReleases) { "$BaseUrl/download/v$Version/$asset" } else { "$BaseUrl/$Version/$asset" }
    $sumsUrl = if ($isGitHubReleases) { "$BaseUrl/download/v$Version/SHA256SUMS.txt" } else { "$BaseUrl/$Version/SHA256SUMS.txt" }
    $tmpBin = Join-Path $tmpDir $asset
    Write-Host "Downloading $asset (version $Version) ..."
    Invoke-AgcliDownload -Url $binUrl -OutFile $tmpBin

    if (-not $SkipVerify) {
        $sumsFile = Join-Path $tmpDir "SHA256SUMS.txt"
        Write-Host "Verifying SHA256 checksum ..."
        Invoke-AgcliDownload -Url $sumsUrl -OutFile $sumsFile
        $expected = $null
        foreach ($line in Get-Content -Path $sumsFile) {
            if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?\.?/?(.+?)\s*$') {
                if ($Matches[2] -eq $asset) {
                    $expected = $Matches[1].ToLowerInvariant()
                    break
                }
            }
        }
        if (-not $expected) {
            throw "Checksum entry for '$asset' not found in SHA256SUMS.txt."
        }
        $actual = (Get-FileHash -Path $tmpBin -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $expected) {
            throw "SHA256 checksum mismatch for $asset (expected $expected, got $actual)."
        }
        Write-Host "Checksum verified."
    }

    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    $target = Join-Path $InstallDir "agcli.exe"
    $stage = Join-Path $InstallDir ".agcli.tmp.exe"
    Copy-Item -Path $tmpBin -Destination $stage -Force
    Move-Item -Path $stage -Destination $target -Force

    Write-Host "Installed agcli to $target"
    & $target version

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if (-not $userPath -or -not ($userPath.Split(";") -contains $InstallDir)) {
        Write-Host "note: $InstallDir is not in your User PATH. Add it and restart your terminal if needed."
    }
} finally {
    Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
