# Changelog

## [28.0.0.0] - Unreleased

- Added a guarded Microsoft Subcontracting CI startup-install fragment and regression checks (issue #21). CI activates it through a pinned Alpaca startup bundle (`alpaca.startupScriptUrl`). No AL object IDs changed.
- Repository scaffolded from Bifrost Subscription Billing setup.
- Added Foundation application registration (codeunit 10036887), base/full/read permission sets and Foundation role extensions (10036888–10036892).
- Added installed-app registration and licence-admin discovery smoke tests (97302), with no message types or copied Microsoft code.
- Kept Subcontracting help links and bilingual permission captions available through Foundation discovery.
- Fixed the keyword translation guard for registration-only scaffolds; keyword-less message declarations still fail, with applicability regression checks.
- Added Subcontracting.WIPLedger.Adjust (enumextension 10036899, codeunit 10036900), issue #14. It mirrors CreateAdjustmentEntries of page Subc. WIP Adjustment (20561): the same three refusals, one Insert(true) of a Subcontractor WIP Ledger Entry (Adjustment (Manual), Positive or Negative Adjustment), no Commit, and the same target inserts nothing. Permission set 10036888 executes the codeunit. Tests are 97316 (including TestPage 20561 parity for positive, negative and no-op) and 97317. is-IS translations added.
