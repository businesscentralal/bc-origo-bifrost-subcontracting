# Changelog

## [28.0.0.0] - Unreleased

- Added read-only `Subcontracting.Worksheet.ShowCard` (#5): exclusive line selectors, optional item/work-center/production-operation sections, partial-permission warnings and bilingual discovery/help. Objects: enum extension 10036925 (value 10036926), codeunit 10036926; acceptance tests/runner/observer 97340–97342, bounded MCP fixture table 97344 and test permission sets 97345–97349.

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
