# Extension: Bifrost Subcontracting

## Customer
Origo / AppSource

## Prefix
(none - objects use raw names with the mandatory `ori` suffix inside the `Origo.Bifrost.Subcontracting` namespace; same as Bifrost Subscription Billing)

## Namespace
Origo.Bifrost.Subcontracting (tests: Origo.Bifrost.Subcontracting.Test)

## Object ID Range
App:   10036885-10036984
Tests: 97300-97399

| ID | Object | Purpose |
| --- | --- | --- |
| 10036925 | Sub Show Card Msg ori (enum extension) | Worksheet.ShowCard (#5), value 10036926 |
| 10036926 | Sub Show Card Impl ori (codeunit) | Read-only worksheet cards and contract |
| 97340–97342 | ShowCard tests, runner, Modify observer | Issue #5 acceptance |
| 97344 | Sub Show Card Fixture ori (table) | Bounded MCP demo seed/cleanup |
| 97345–97349 | ShowCard test permission sets | Partial-read acceptance and fixture coverage |
| 10036887 | Sub Registration ori (codeunit) | Foundation registration |
| 10036888 | BIFROST Subc ori (permission set) | Base execute rights |
| 10036889 | BIFROST SubcFull ori (permission set extension) | Foundation full role |
| 10036890 | BIFROST SubcRead ori (permission set extension) | Foundation read role |
| 10036891 | BIFROST SC Full ori (permission set) | Full scaffold role |
| 10036892 | BIFROST SC Read ori (permission set) | Read scaffold role |
| 10036960 | Sub WIP Msg Type ori (enum extension and value) | WIPLedger.Reopen |
| 10036961 | Sub WIP Reopen Impl ori (codeunit) | Native reopen and contract |
| 10036962 | Sub WIP Reopen Events ori (codeunit) | Scoped document suppression |
| 10036963 | Sub WIP Write Gate ori (table) | Feature write permission token |
| 97361 | Sub WIP Test Data ori (codeunit) | Shared own-data test fixture |
| 97362 | Sub WIP MCP Fixture ori (table) | Bounded MCP fixture creation and cleanup |
| 97363 | Sub WIP Test ori (permission set) | Test-only fixture object coverage |
| 97360 | Sub WIP Reopen Tests ori (test codeunit) | Issue #16 dispatcher tests |
| 10036910 | Sub Price Msg ori (enumextension) | Subcontractor price message |
| 10036911 | Sub Price Apply Impl ori (codeunit) | Price application |
| 97330 | Sub Price Apply Tests ori (test codeunit) | Issue #9 AC coverage |
| 97331 | Sub Price Apply Run ori (codeunit) | Public dispatcher transaction runner |
| 97302 | Sub Scaffold Tests ori (test codeunit) | Event-path and restricted-role smoke tests |
| 10036905 | Sub Disp List Msg ori (enum extension, value 10036906) | Subcontracting.DispatchList.Get (#10) |
| 10036906 | Sub Disp List Impl ori (codeunit) | Report Subc. Dispatching List to Foundation staging |
| 10036907 | Sub Disp List Guard ori (codeunit, manual subscribers) | Keeps the report read-only (no printed counter, archive, interaction log or commit) |
| 97320 | Sub Disp List Tst ori (test codeunit) | Dispatch list acceptance tests |
| 10036920 | Sub Setup Msg ori (enum extension) | Subcontracting.Setup.Configure |
| 10036921 | Sub Setup Impl ori (codeunit) | Wizard finish: Manufacturing Setup and assisted setup |
| 97334 | Sub Setup Tst ori (test codeunit) | Setup configuration acceptance tests |
| 97335 | Sub Setup Run ori (test codeunit) | Dispatcher runner for refusals |
| 97332 | Subc Tst Run ori (test permission set) | Execute the dispatcher runner under a lowered permission set |
| 10036899 | Sub WIP Adj Msg ori (enum extension) | Subcontracting.WIPLedger.Adjust |
| 10036900 | Sub WIP Adj Impl ori (codeunit) | Mirrors page Subc. WIP Adjustment CreateAdjustmentEntries |
| 97316 | Sub WIP Adj Tst ori (test codeunit) | WIP adjustment tests incl. TestPage 20561 parity |
| 97317 | Sub WIP Adj Run ori (test codeunit) | Dispatcher runner for the permission refusal |
| 10036893 | Sub Wksh Msg ori (enum extension) | Subcontracting.Worksheet.Calculate |
| 10036894 | Sub Wksh Calc Impl ori (codeunit) | Report Subc. Calculate Subcontracts |
| 97310 | Sub Wksh Calc Tst ori (test codeunit) | Worksheet calculation acceptance tests |
| 97311 | Sub Wksh Calc Run ori (test codeunit) | Dispatcher runner for refusals |
| 10036897 | Sub Wksh Carry Impl ori (codeunit) | Subcontracting.Worksheet.CarryOut |
| 10036898 | Sub Wksh Carry Msg ori (enum extension) | Message type registration for CarryOut |
| 97314 | Sub Wksh Carry Tst ori (test codeunit) | Carry-out acceptance tests |
| 97315 | Sub Wksh Carry Run ori (codeunit) | Isolated carry-out dispatcher run |
| 10036930 | Sub Wksh Card Msg ori (enum extension, value 10036931) | Subcontracting.Worksheet.ShowCard (#5) |
| 10036931 | Sub Wksh Card Impl ori (codeunit) | Worksheet line card data (item, work center, routing line) |
| 97340 | Sub Wksh Card Tst ori (test codeunit) | ShowCard acceptance tests |
| 97341 | Sub Card Tst ori (test permission set) | Lowered reads without Item for the AC4 warning test |

10036885-10036886 and 97300-97301 remain reserved by the separate purchase-order candidate PR #20.
Issue #3 adds Subcontracting.Worksheet.Calculate on top of the scaffold. It does not take the reserved IDs. Pull request #23 (10036893-10036894, 97310-97311) is on main.
10036895-10036896 and 97312-97313 remain reserved by the transfer-order candidate.
Issue #4 adds Subcontracting.Worksheet.CarryOut on the scaffold. It does not add the other message types. Pull request #25 (10036897-10036898, 97314-97315) is on main.
Issue #10 uses 10036905-10036907 and 97320 for Subcontracting.DispatchList.Get.
Issue #3 adds Subcontracting.Worksheet.Calculate, issue #4 adds Subcontracting.Worksheet.CarryOut and issue #17 adds Subcontracting.Setup.Configure on top of the scaffold. They do not take those reserved IDs.

## Microsoft source
Wrapped Microsoft app: Subcontracting (`1f32a50d-0057-4b95-b5df-cc04d7e89470`, 28.5.0.0). Source: https://github.com/microsoft/BCApps/tree/main/src/Apps/W1/Subcontracting
Read it there before designing message types.

## Setup Notifications
Setup notifications live **only** on Bifröst Foundation's `Setup ori` page. This app never raises a `Notification` of its own.
It makes itself known to Foundation by subscribing to `App Registry ori.OnRegisterApps` and calling `AddApp` with this
app's module id, its display name and its setup page id (`0` while the app has no setup page). Follow
`app/src/Common/SubRegistration.Codeunit.al` in Bifrost Subscription Billing.

## Target BC Version
28.5 (application 28.5.0.0, platform 28.0.0.0, runtime 17.0)

## Source Control
Platform: GitHub
Organization: businesscentralal
Repository: bc-origo-bifrost-subcontracting
Default branch: main

## Dependencies
- Bifrost Foundation (`7505e808-6e52-4b96-a328-82573391297a`, 28.0.5.590, same floor as Bifrost Subscription Billing)
- Subcontracting (Microsoft, 28.5.0.0; application floor 28.5.0.0)

## Naming Rules
- Every object carries the `ori` suffix (AppSource mandatory affix), max 30 characters.
- The brand name "Bifrost" lives in the namespace, the app name ("Bifrost Subcontracting"), the permission sets and
  user-facing captions - never as an object-name prefix.
- Message type names have three parts: `Domain.Entity.Action`.
- Icelandic captions use "Bifröst".

## Development Standards

This project follows the **Origo BC Development Standards** (https://github.com/OrigoSoftwareSolutions/bc-dev-standards).

Before writing any AL code, load the relevant skills: `origo-bc-al-coding-standards`, `origo-bc-test-writer`, `origo-bc-documentation-writer`.

Key rules always in effect:
- Namespace `Origo.Bifrost.Subcontracting` at the top of every app file (`Origo.Bifrost.Subcontracting.Test` in tests)
- XML documentation on every object and non-local procedure
- Bilingual captions (en-US + is-IS) on all user-facing text
- `SetLoadFields` on all record reads
- `Format(guid, 0, 4)` for GUIDs, `Format(value, 0, 9)` / `Evaluate(var, text, 9)` for culture-invariant serialization
- Never use `Format()` / `Evaluate()` on enum values - use `.Names()`, `.Ordinals()`, `.AsInteger()`, `.FromInteger()`
- Implementation = code + tests + documentation (the contract chapters of `Msg Contract ori`)

## Development Environment
- COSMO Alpaca containers are defined in `app/.vscode/launch.json` (git-ignored, the authority for instance ids).
- Compile locally with alc.exe + CodeCop/UICop/AppSourceCop; AL-Go CI is the gate for AppSource affix rules (AS0011).
- `app/AppSourceCop.json` sets `mandatoryAffixes`/`mandatorySuffix` to `ori` and the supported countries.
- Reference implementation: Bifrost Subscription Billing (businesscentralal/bc-origo-bifrost-subscription-billing).

## Message Type Conventions
- One enum extension of Foundation's `Message Type ori` with one value per type, named `Domain.Entity.Action`. These
  keys are the published external API contract and must never be renamed or removed.
- Each type has an Impl codeunit implementing `Msg Interface ori`, `Msg Discovery ori` and `Msg Contract ori`, with
  `TableNo = "Message Argument ori"` and an `OnRun` that runs its own write, as in Bifrost Subscription Billing.
- Errors are returned as `status = Error` with a helpful message; never let an unhandled exception reach the API.

## Test App Rules
- The test app uses Bifröst Foundation's public API only. Run message types through the public `Dispatcher ori`.

## Testing Through the MCP Server
- Keep MCP calls serial - parallel bursts crash the server.
