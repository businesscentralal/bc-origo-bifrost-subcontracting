# Microsoft Subcontracting CI prerequisite (issue #21)

Gunnar selected option B on 10 November 2026:
https://github.com/businesscentralal/bc-origo-bifrost-subcontracting/issues/21#issuecomment-6762921548

`AdditionalSetup.ps1` is the guarded install fragment. It synchronizes and
installs the Microsoft Subcontracting package already published in the image,
then confirms tenant installation. It targets only the CI container's `default`
tenant using the image-provided `ServerInstance`. It is not a script to run
against a worker's local BC server or a customer server.

The fragment refuses missing/ambiguous/old/non-Global packages and a different
already-installed version. A restart with the exact version installed performs
no writes. Errors propagate; no publish, Force, schema recreation, upgrade,
licensing, consent, credentials or HTTP changes are performed.

## How it reaches the container

COSMO Alpaca builds the container's `folders` setting (microsoft/nav-docker
`start.ps1`: comma-separated `<target folder>=<zip url>` entries). Its own
startup package comes first:
`c:\run=https://cosmo-alpaca-enterprise.westeurope.cloudapp.azure.com/automation/0.11/startupfile/package/build`.
`alpaca.startupScriptUrl` is sent to the backend as an *additional* folder entry,
so it must use the same `<target>=<url>` form. Ours is

`c:\run\my=https://raw.githubusercontent.com/businesscentralal/bc-origo-bifrost-subcontracting/<commit>/tools/SubcontractingAlpacaStartup/bundle/alpaca-startup-v2.zip`

`Build-StartupBundle.ps1` builds that zip from two files, extracted into `C:\Run\my`:

- `AdditionalSetup.ps1` = `StartupWrapper.ps1`;
- `SubcontractingInstall.ps1` = `AdditionalSetup.ps1` (this fragment).

COSMO's package ships no `my\AdditionalSetup.ps1`, so nothing of COSMO's is
replaced and COSMO's current scripts keep flowing in unchanged. The image's
`navstart.ps1` runs `C:\Run\my\AdditionalSetup.ps1` in place of
`C:\Run\AdditionalSetup.ps1`. The wrapper installs Subcontracting first and then
runs COSMO's `C:\Run\AdditionalSetup.ps1` unchanged, so COSMO's health-check
marker and "Ready for connections!" come only after the dependency is installed.
If the install fails, the wrapper logs an `[ERROR] Bifrost: ...` line and lets
COSMO's setup finish; COSMO's container wait fails the build on that line. A
rethrow would instead stop the container silently and leave CI waiting.

The URL is pinned to the commit that added the zip, so the content cannot change
under the setting. A change means a new zip name (`-v3`), a new commit and a new
pinned URL. The bundle holds no credentials or licence data.

`tools/Test-SubcontractingAlpacaStartup.ps1` executes the fragment with mocked
platform cmdlets. It runs through `Test-SharedAlpacaContainer.ps1`, already called
by the pipeline-guard workflow. Its result is a local regression result, not a
live installation, native AL full-suite, UI or MCP result. Main currently has
zero AL source/test files; a zero-test build cannot establish a full-suite pass.

References:

- Alpaca setting behavior: https://docs.cosmoconsult.com/en-us/cloud-service/alpaca/github/setup-al-go-settings.html
- Docker startup ordering: https://github.com/microsoft/nav-docker/blob/main/HOWTO.md#additionalsetupps1
- Platform tenant readback: https://learn.microsoft.com/en-us/powershell/module/microsoft.businesscentral.apps.management/get-navappinfo?view=businesscentral-ps-28
