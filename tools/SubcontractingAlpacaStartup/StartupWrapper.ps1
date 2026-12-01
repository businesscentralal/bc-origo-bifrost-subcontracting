# Bifrost Subcontracting CI startup wrapper (issue #21, option B).
# The bundle is extracted into C:\Run\my, so this file is C:\Run\my\AdditionalSetup.ps1. navstart.ps1
# prefers that path over C:\Run\AdditionalSetup.ps1 (COSMO Alpaca's own setup), so this
# wrapper runs first. It installs the Microsoft Subcontracting package the image already
# publishes, then runs COSMO's AdditionalSetup.ps1 unchanged. COSMO writes its health-check
# marker at the end of its setup, so the container only reports ready once the dependency
# is installed.
# A failure is reported as an [ERROR] line instead of being rethrown: the image's start.ps1
# swallows startup exceptions and stops the container, which leaves the pipeline waiting
# for hours. COSMO's container wait fails the build on the first [ERROR] log line instead.
Write-Host 'Bifrost: Subcontracting startup wrapper (issue #21)'
try {
    if (-not (Get-Command Get-NAVAppInfo -ErrorAction SilentlyContinue)) {
        Import-Module (Join-Path $serviceTierFolder 'Microsoft.Dynamics.Nav.Apps.Management.psd1') -DisableNameChecking -ErrorAction Stop
    }
    . (Join-Path $PSScriptRoot 'SubcontractingInstall.ps1')
}
catch {
    Write-Host "[ERROR] Bifrost: Microsoft Subcontracting startup install failed: $($_.Exception.Message)"
}
. 'C:\Run\AdditionalSetup.ps1'
