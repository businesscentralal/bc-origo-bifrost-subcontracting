# Changelog

## [28.0.0.0] - Unreleased

- Added message type Subcontracting.Setup.Configure (enum extension 10036920, codeunit 10036921) with acceptance tests 97330 and 97331 and test permission set 97332. It saves the subcontracting worksheet template and batch on Manufacturing Setup and completes the Subcontracting Setup Wizard (issue #17).
- Minimum Business Central version is 28.5 (application 28.5.0.0), because Microsoft's Subcontracting app first ships in 28.5; documented in the README (issue #29). No AL object IDs changed.
- Added a guarded Microsoft Subcontracting CI startup-install fragment and regression checks (issue #21). CI activates it through a pinned Alpaca startup bundle (`alpaca.startupScriptUrl`). No AL object IDs changed.
- Repository scaffolded from Bifrost Subscription Billing setup.
- Added Foundation application registration (codeunit 10036887), base/full/read permission sets and Foundation role extensions (10036888–10036892).
- Added installed-app registration and licence-admin discovery smoke tests (97302), with no message types or copied Microsoft code.
- Kept Subcontracting help links and bilingual permission captions available through Foundation discovery.
- Fixed the keyword translation guard for registration-only scaffolds; keyword-less message declarations still fail, with applicability regression checks.
- Added Subcontracting.WIPLedger.Adjust (enumextension 10036899, codeunit 10036900), issue #14. It mirrors CreateAdjustmentEntries of page Subc. WIP Adjustment (20561): the same three refusals, one Insert(true) of a Subcontractor WIP Ledger Entry (Adjustment (Manual), Positive or Negative Adjustment), no Commit, and the same target inserts nothing. Permission set 10036888 executes the codeunit. Tests are 97316 (including TestPage 20561 parity for positive, negative and no-op) and 97317. is-IS translations added.
- Added Subcontracting.Worksheet.Calculate (enumextension 10036893, codeunit 10036894). It runs report Subc. Calculate Subcontracts for one subcontracting worksheet batch. The effect chapter records a write, no Commit(), idempotency, permission set BIFROST Subc ori and the preconditions. Permission set 10036888 executes the codeunit. The call is refused with PermissionDenied when the caller cannot write requisition lines or read production routing lines. Tests are 97310 and 97311.
