# Bifrost Subcontracting CI startup wrapper (issue #21, option B).
# The bundle places this file at C:\Run\my\AdditionalSetup.ps1. The image's navstart.ps1
# prefers that path over C:\Run\AdditionalSetup.ps1 (COSMO Alpaca's own setup), so this
# wrapper runs first. It installs the Microsoft Subcontracting package the image already
# publishes, then runs COSMO's AdditionalSetup.ps1 unchanged. COSMO writes its health-check
# marker at the end of its setup, so the container only reports ready once the dependency
# is installed.
Write-Host 'Bifrost: Subcontracting startup wrapper (issue #21)'
if (-not (Get-Command Get-NAVAppInfo -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $serviceTierFolder 'Microsoft.Dynamics.Nav.Apps.Management.psd1') -DisableNameChecking -ErrorAction Stop
}
. (Join-Path $PSScriptRoot 'SubcontractingInstall.ps1')
. 'C:\Run\AdditionalSetup.ps1'
