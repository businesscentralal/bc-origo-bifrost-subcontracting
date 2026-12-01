<#
.SYNOPSIS
Builds the Alpaca startup bundle that alpaca.startupScriptUrl points to (issue #21).

.DESCRIPTION
alpaca.startupScriptUrl replaces COSMO Alpaca's entry in the image's 'folders' setting
(nav-docker start.ps1, format <target folder>=<zip url>). CI run 46643329609 proved it: with
the setting, only our zip was downloaded and none of COSMO's startup scripts ran. So the
setting reads c:un=<raw URL of this zip>, and the zip starts from COSMO's current
build-container package, byte for byte, and only adds two files:
  my/AdditionalSetup.ps1       = StartupWrapper.ps1
  my/SubcontractingInstall.ps1 = AdditionalSetup.ps1 (the guarded install fragment)
COSMO's package has no my/AdditionalSetup.ps1; the script refuses to overwrite one.
Output: the zip and its SHA-256. Commit the zip, then pin startupScriptUrl to that commit.
#>
param(
    [string] $CosmoPackageUrl = 'https://cosmo-alpaca-enterprise.westeurope.cloudapp.azure.com/automation/0.11/startupfile/package/build',
    [string] $OutFile = (Join-Path $PSScriptRoot 'bundle/alpaca-startup-v4.zip')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$work = Join-Path ([IO.Path]::GetTempPath()) ('bifrost-startup-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $cosmoZip = Join-Path $work 'cosmo.zip'
    Invoke-WebRequest -Uri $CosmoPackageUrl -OutFile $cosmoZip
    Write-Host "COSMO package SHA-256: $((Get-FileHash $cosmoZip -Algorithm SHA256).Hash)"
    $added = [ordered]@{
        'my/AdditionalSetup.ps1'       = Join-Path $PSScriptRoot 'StartupWrapper.ps1'
        'my/SubcontractingInstall.ps1' = Join-Path $PSScriptRoot 'AdditionalSetup.ps1'
    }
    New-Item -ItemType Directory -Path (Split-Path $OutFile) -Force | Out-Null
    if (Test-Path $OutFile) { Remove-Item $OutFile }
    Copy-Item $cosmoZip $OutFile
    $zip = [IO.Compression.ZipFile]::Open($OutFile, 'Update')
    try {
        foreach ($name in $added.Keys) {
            if ($zip.Entries | Where-Object { $_.FullName.Replace('\', '/') -ieq $name }) {
                throw "COSMO package already contains $name; review the wrapper before rebuilding."
            }
            $entry = $zip.CreateEntry($name, 'Optimal')
            $entry.LastWriteTime = [DateTimeOffset]::new(2026, 12, 1, 0, 0, 0, [TimeSpan]::Zero)
            $stream = $entry.Open()
            try { $bytes = [IO.File]::ReadAllBytes($added[$name]); $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    Write-Host "Bundle: $OutFile"
    Write-Host "Bundle SHA-256: $((Get-FileHash $OutFile -Algorithm SHA256).Hash)"
} finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
