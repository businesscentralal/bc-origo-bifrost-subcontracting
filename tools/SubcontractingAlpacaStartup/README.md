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

`alpaca.startupScriptUrl` in `.AL-Go/settings.json` replaces the startup package
COSMO Alpaca downloads into `C:\Run` (the image's `folders` setting; COSMO's
default for build containers is
`https://cosmo-alpaca-enterprise.westeurope.cloudapp.azure.com/automation/0.11/startupfile/package/build`).
So the bundle must carry all of COSMO's scripts, not just ours.

`Build-StartupBundle.ps1` builds `bundle/alpaca-startup-v1.zip`:

- COSMO's current build package, unchanged (every file, same paths);
- `my/AdditionalSetup.ps1` = `StartupWrapper.ps1`;
- `my/SubcontractingInstall.ps1` = `AdditionalSetup.ps1` (this fragment).

COSMO's package has no `my/AdditionalSetup.ps1`, and the build refuses to
overwrite one. The image's `navstart.ps1` runs `C:\Run\my\AdditionalSetup.ps1`
in place of `C:\Run\AdditionalSetup.ps1`. The wrapper installs Subcontracting
first and then runs COSMO's `C:\Run\AdditionalSetup.ps1` unchanged, so COSMO's
health-check marker is written only after the dependency is installed.

`startupScriptUrl` is pinned to a raw.githubusercontent.com URL at the exact
commit that added the zip, so the content cannot change under the setting. A
change means a new zip name (`-v2`), a new commit and a new pinned URL. The
bundle holds no credentials or licence data; COSMO's scripts read those from
the container environment at runtime.

Trade-off: the bundle freezes COSMO's startup scripts as of the build date.
When COSMO ships startup fixes we need (for example for BC 29), rebuild the
bundle with `Build-StartupBundle.ps1` and pin the new commit.

`tools/Test-SubcontractingAlpacaStartup.ps1` executes the fragment with mocked
platform cmdlets. It runs through `Test-SharedAlpacaContainer.ps1`, already called
by the pipeline-guard workflow. Its result is a local regression result, not a
live installation, native AL full-suite, UI or MCP result. Main currently has
zero AL source/test files; a zero-test build cannot establish a full-suite pass.

References:

- Alpaca setting behavior: https://docs.cosmoconsult.com/en-us/cloud-service/alpaca/github/setup-al-go-settings.html
- Docker startup ordering: https://github.com/microsoft/nav-docker/blob/main/HOWTO.md#additionalsetupps1
- Platform tenant readback: https://learn.microsoft.com/en-us/powershell/module/microsoft.businesscentral.apps.management/get-navappinfo?view=businesscentral-ps-28
