# Changelog

## [28.0.0.0] - Unreleased

- Minimum Business Central version is 28.5 (application 28.5.0.0), because Microsoft's Subcontracting app first ships in 28.5; documented in the README (issue #29). No AL object IDs changed.
- Added `Subcontracting.WIPLedger.Reopen` (#16), using the native Finished-to-Released production order operation and WIP subscriber. Added objects 10036960–10036963 and test objects 97360–97363.

- Added a guarded Microsoft Subcontracting CI startup-install fragment and regression checks (issue #21). CI activates it through a pinned Alpaca startup bundle (`alpaca.startupScriptUrl`). No AL object IDs changed.
- Repository scaffolded from Bifrost Subscription Billing setup.
- Added Foundation application registration (codeunit 10036887), base/full/read permission sets and Foundation role extensions (10036888–10036892).
- Added installed-app registration and licence-admin discovery smoke tests (97302), with no message types or copied Microsoft code.
- Kept Subcontracting help links and bilingual permission captions available through Foundation discovery.
- Fixed the keyword translation guard for registration-only scaffolds; keyword-less message declarations still fail, with applicability regression checks.
