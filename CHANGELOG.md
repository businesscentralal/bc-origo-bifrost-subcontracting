# Changelog

## [29.0.2.0] - Unreleased

### Changed

- #65: the app registers with Foundation as not needing outbound HTTP (codeunit 10036887, five-parameter `App Registry ori.AddApp` with `HttpRequired` = false), so the Foundation setup wizard shows it as "Not needed" and does not wait for it. The Foundation floor is raised from 28.0.22.0 to 28.0.26.0, the first version with that overload. Test codeunit 97302 checks the registered value in English and Icelandic. No new object IDs. Until this app's release the build probes the latest build of Foundation `main`; the release work returns it to the published Foundation 28.0.26.

### Fixed

- #69: `Subcontracting.Setup.Configure`, `Subcontracting.Worksheet.Calculate`, `Subcontracting.Worksheet.CarryOut` and `Subcontracting.WIPLedger.Adjust` refuse a text key sent as an object or an array with `InvalidParameterFormat` and a next step to correct the value, in English and Icelandic. Required keys returned `MissingParameter` before, and the optional keys of Calculate and Adjust were accepted. `newQuantityBase` and `prodOrderLineNo` in Adjust get the same split with their number guidance. The next step of a too-long value now also asks for a correction. Absent and empty keys, numbers sent in a text key and valid requests behave as before. Dispatcher tests in 97310, 97314, 97316 and 97334. No new object IDs.
- #74: `Subcontracting.Setup.Configure` (codeunit 10036921) refuses `defaultComponentLocation` Company without Location Code in Company Information, and Manufacturing without Components at Location in Manufacturing Setup, with `PreconditionFailed` and a next step, before anything is written. It applies only when Legacy Subcontracting is off or gone. The help states the condition of each value. Tests in 97334.
- #73: `Subcontracting.Worksheet.CarryOut` directs a missing `lineNo` to `Data.Records.Get` on Requisition Line and an existing worksheet line, in English and Icelandic. Malformed values retain whole-number advice; runtime help uses the same missing-line guidance. Regression tests extend codeunit 97314. No new object IDs.
- #70: `Subcontracting.DispatchList.Get` and `Subcontracting.Worksheet.ShowCard` now tell callers to remove unknown keys or consult `Help.Implementation.Get`, in English and Icelandic. Malformed text values have a separate correction step; missing-key guidance is unchanged. Dispatcher regression tests in 97320 and 97340 check recovery and no business writes. No new object IDs. The four write types remain outside this change (#69).

- #67: `Subcontracting.Worksheet.CarryOut` (codeunit 10036897) checks for blocked vendors before the standard report starts. A vendor with Blocked = All or Privacy Blocked, or a pay-to vendor with such a block, on an accepted line that creates a new order refuses the whole call. The refusal lists every blocked vendor and has a next step in English and Icelandic, returns the batch name or line number in `received` exactly as it was sent, and no purchase order is created for the other vendors in the batch. **Changed error code:** this case answered `BusinessCentralError` in 29.0.1.0 and now answers `PreconditionFailed`. Other Business Central errors still answer `BusinessCentralError`, and their help now says that orders finished before the error can remain. Tests in 97314. No new object IDs.

- #68: a new test in 97360, `Reopen_NoWriteGate_PermissionDenied`, sends `Subcontracting.WIPLedger.Reopen` through the dispatcher as a caller without the WIP write permission, in English and Icelandic. It checks the refusal code, text and next step, and that the order and its WIP entries are unchanged. Test-only; new test codeunit 97364, no product changes.

- #62: worksheet calculation tests (97310) seed their work-center posting group and filter to their own production order, so incomplete records left by earlier suites cannot fail the fixture. Added an unrelated incomplete-order regression test. Test-only; no new object IDs or product changes.

## [29.0.1.0] - Unreleased

### Fixed

- #60: the Runtime Package workflow is synced from core#1832 (core main 19d3bfc): a matrix BC major below `app.json` `application` is skipped with a step-summary line instead of failing the job. CI tooling only; no AL, message type or page change.

- #58: the Alpaca v2.11 container wait no longer hangs when Test reconnects to the container Default already started (port of iceland#394). A live app-info answer skips the replayed log, which does not contain `Ready for connections!`. Any wait that still runs fails with a clear message: Test after 10 minutes (5 with no new log line), Default after 20 minutes (10 with no new log line). CI tooling only; no AL, message type or page change.

- `Help.Apps.Get` returns the app status and all four completed setup steps to the Read + SC Read + API roles (#54). The status provider uses scoped indirect table reads, backed by indirect worksheet setup reads in `BIFROST SC Read ori`; no direct table reads or write permissions are added. Test 97342 requires the wizard registration and verifies admin parity in English and Icelandic.

- Fixed test 97320 `DispatchList_LanguageCode_Respected` to verify that the session and default language each retain their original value after a dispatch-list language override, including is-IS sessions (#52). No app changes or new object IDs.

## [29.0.0.0] - Unreleased

- Foundation floor is 28.0.22.0 (issue #41) so this app can answer `Help.Apps.Get`. Codeunit 10036964 reports Manufacturing Setup, the subcontracting worksheet template and batch, Legacy Subcontracting when that field exists, and the Subcontracting Setup Wizard when page 20505 is registered. Until 28.0.22 is released, the core probe uses the latest main build. Tests: codeunit 97342. The core probe returns to the released 28.0.22 package before merge.
- Retargeted the first release to Business Central 29 and runtime 18.0 (Gunnar's decision 05.12.2026, issue #39): app and test app version 29.0.0.0, platform and application 29.0.0.0, Microsoft Subcontracting dependency 29.0.0.0. Foundation floor was 28.0.19.0 at that change. No AL object or ID changes.
- AppSource release preparation (07.12.2026): `.AL-Go/settings.json` probes the released Bifrost Foundation **28.0.20** (`release_status: release`, live on AppSource as 28.0.20.865) instead of `latestBuild`, and the build now fails on any warning with CodeCop, UICop and AppSourceCop on the app and the test app (`failOn: warning`, `enableCodeAnalyzersOnTestApps`), the same gate as Bifrost Warehouse and CSP. No AL change.

- Release preparation for 28.0.0: Bifrost Foundation minimum raised from 28.0.5.590 to 28.0.19.0 (app and test app), the floor the other feature apps use; Runtime Package workflow and packager added as byte-identical copies of core main (one runtime package per BC major, bc28 on 28.5 and bc29). No AL change.
- Added read message type `Subcontracting.Worksheet.ShowCard` (issue #5): enum extension 10036930 (value 10036931) and codeunit 10036931. It returns the worksheet line with its item, work center and released production routing line (the data behind codeunit Req. Wksh.-Show Card), with an `include` filter. It is granted by BIFROST Subc ori and BIFROST SC Read ori. Refusals: MissingParameter, InvalidParameter (both selectors, unknown section, non-subcontracting template), RecordNotFound and PermissionDenied (no Requisition Line read). Without Item, Work Center or routing line read, only that section is null with a warning. Tests: codeunit 97340 (13 tests, incl. help build) and test permission set 97341. is-IS translations regenerated. AA0021 variable order fixed in codeunit 10036921 (no behaviour change).
- Subcontracting.Setup.Configure is version-adaptive: page 20505 is addressed by ID only; on 28.5 (no wizard) it returns assistedSetupCompleted false plus an AssistedSetupNotAvailable warning (severity low) and still saves template and batch.
- Added message type Subcontracting.Setup.Configure (enum extension 10036920, codeunit 10036921) with acceptance tests 97334 and 97335 and test permission set 97332. It saves the subcontracting worksheet template and batch on Manufacturing Setup and completes the Subcontracting Setup Wizard (issue #17).
- Minimum Business Central version is 28.5 (application 28.5.0.0), because Microsoft's Subcontracting app first ships in 28.5; documented in the README (issue #29). No AL object IDs changed.
- Added `Subcontracting.WIPLedger.Reopen` (#16), using the native Finished-to-Released production order operation and WIP subscriber. Added objects 10036960–10036963 and test objects 97360–97363.
- Added `Subcontracting.SubcontractorPrice.Apply` (#9): enum extension 10036910 and implementation codeunit 10036911; full-role execution only, atomic price application, strict request validation and bilingual runtime help. Tests: codeunits 97330 and 97331.
- Added message type `Subcontracting.DispatchList.Get` (issue #10): renders report Subc. Dispatching List for one subcontracting purchase order as a PDF into Foundation staging (enum extension 10036905, value 10036906; codeunits 10036906-10036907; test codeunit 97320). Effect read: archiving, interaction logging and the No. Printed counter are forced off.
- Retains the Business Central 28.5 minimum approved by Gunnar for Microsoft Subcontracting (issue #28); Microsoft does not ship this app in BC 28.0.

- Added a guarded Microsoft Subcontracting CI startup-install fragment and regression checks (issue #21). CI activates it through a pinned Alpaca startup bundle (`alpaca.startupScriptUrl`). No AL object IDs changed.
- Repository scaffolded from Bifrost Subscription Billing setup.
- Added Foundation application registration (codeunit 10036887), base/full/read permission sets and Foundation role extensions (10036888–10036892).
- Added installed-app registration and licence-admin discovery smoke tests (97302), with no message types or copied Microsoft code.
- Kept Subcontracting help links and bilingual permission captions available through Foundation discovery.
- Fixed the keyword translation guard for registration-only scaffolds; keyword-less message declarations still fail, with applicability regression checks.
- Added Subcontracting.WIPLedger.Adjust (enumextension 10036899, codeunit 10036900), issue #14. It mirrors CreateAdjustmentEntries of page Subc. WIP Adjustment (20561): the same three refusals, one Insert(true) of a Subcontractor WIP Ledger Entry (Adjustment (Manual), Positive or Negative Adjustment), no Commit, and the same target inserts nothing. Permission set 10036888 executes the codeunit. Tests are 97316 (including TestPage 20561 parity for positive, negative and no-op) and 97317. is-IS translations added.
- Added Subcontracting.Worksheet.Calculate (enumextension 10036893, codeunit 10036894). It runs report Subc. Calculate Subcontracts for one subcontracting worksheet batch. The effect chapter records a write, no Commit(), idempotency, permission set BIFROST Subc ori and the preconditions. Permission set 10036888 executes the codeunit. The call is refused with PermissionDenied when the caller cannot write requisition lines or read production routing lines. Tests are 97310 and 97311.
- Added Subcontracting.Worksheet.CarryOut (enumextension 10036898, value and codeunit 10036897). It runs report Carry Out Action Msg. - Req. for accepted lines of one subcontracting worksheet batch. Permission set 10036888 executes the codeunit. Tests are 97314 and 97315.
- Worksheet carry-out (codeunit 10036897) refuses a caller who lacks permission set 10036888 before it reads or changes the worksheet. Table 10036885 is the write gate for that set. Test 97314 checks the refusal in restrictive mode.
- Test 97314 calculates subcontract requirements only for the work center that the test created, so a leftover company work center cannot fail the run. No new object IDs.
