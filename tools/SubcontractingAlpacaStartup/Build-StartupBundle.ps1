<#
.SYNOPSIS
Builds the Alpaca startup bundle that alpaca.startupScriptUrl points to (issue #21).

.DESCRIPTION
COSMO Alpaca passes alpaca.startupScriptUrl to the container as an additional entry of the
image's 'folders' setting (format: <target folder>=<zip url>), after COSMO's own startup
package (c:\run=.../startupfile/package/build). The setting therefore reads
  c:\run\my=https://raw.githubusercontent.com/<repo>/<commit>/tools/SubcontractingAlpacaStartup/bundle/<zip>
and the zip holds only our two files, extracted into C:\Run\my:
  AdditionalSetup.ps1       = StartupWrapper.ps1
  SubcontractingInstall.ps1 = AdditionalSetup.ps1 (the guarded install fragment)
COSMO's package ships no my\AdditionalSetup.ps1, so nothing of COSMO's is replaced.
Output: the zip and its SHA-256. Commit the zip, then pin startupScriptUrl to that commit.
#>
param(
    [string] $OutFile = (Join-Path $PSScriptRoot 'bundle/alpaca-startup-v2.zip')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$files = [ordered]@{
    'AdditionalSetup.ps1'       = Join-Path $PSScriptRoot 'StartupWrapper.ps1'
    'SubcontractingInstall.ps1' = Join-Path $PSScriptRoot 'AdditionalSetup.ps1'
}
New-Item -ItemType Directory -Path (Split-Path $OutFile) -Force | Out-Null
if (Test-Path $OutFile) { Remove-Item $OutFile }
$zip = [IO.Compression.ZipFile]::Open($OutFile, 'Create')
try {
    foreach ($name in $files.Keys) {
        $entry = $zip.CreateEntry($name, 'Optimal')
        $entry.LastWriteTime = [DateTimeOffset]::new(2026, 12, 1, 0, 0, 0, [TimeSpan]::Zero)
        $stream = $entry.Open()
        try { $bytes = [IO.File]::ReadAllBytes($files[$name]); $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
    }
} finally { $zip.Dispose() }
Write-Host "Bundle: $OutFile"
Write-Host "Bundle SHA-256: $((Get-FileHash $OutFile -Algorithm SHA256).Hash)"
