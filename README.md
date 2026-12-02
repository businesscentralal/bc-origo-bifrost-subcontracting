# Bifröst Subcontracting

**App name:** Bifrost Subcontracting
**Publisher:** Origo — **Version:** 28.0.0.0 — **Target:** Cloud (BC 28.5, runtime 17.0)
**App ID:** `a1a7e927-8beb-4ab5-b2c3-68d0f339e43b` — **Test app ID:** `81cc895f-e3a4-4ef2-93e4-1ef8da227d59`
**Object ID range:** 10036885–10036984 (tests 97300–97399) — **Namespace:** `Origo.Bifrost.Subcontracting`

Bifrost Subcontracting will make Microsoft's **Subcontracting** app callable from outside Business Central through
Bifröst message types, so an agent can operate it end to end. It is built on the same basis as
[Bifrost Subscription Billing](https://github.com/businesscentralal/bc-origo-bifrost-subscription-billing).

**Microsoft source:** <https://github.com/microsoft/BCApps/tree/main/src/Apps/W1/Subcontracting>

**Scope:** registration, permission roles, `Subcontracting.Worksheet.Calculate`, `Subcontracting.Worksheet.CarryOut`, `Subcontracting.WIPLedger.Reopen` and `Subcontracting.DispatchList.Get`.

| Message type | Effect | What it does |
| --- | --- | --- |
| `Subcontracting.DispatchList.Get` | read (one staging row) | Returns the subcontractor dispatch list of one subcontracting purchase order as a PDF in Bifröst staging. Nothing is archived, logged or printed. |

### Reopen WIP

Send `{"type":"Subcontracting.WIPLedger.Reopen","data":{"no":"XWIP001"}}` for one finished production order.
The operation moves the order and its related records to Released through standard Business Central;
Microsoft's subscriber changes its existing subcontracting WIP entries to Released. It does not post ledger entries.
The response includes `no`, the new `systemId`, `productionOrderStatus`, `reopened` and `wipEntryCount`.
The native once-only and output checks apply. An order with no WIP returns count 0. Repeat calls fail without changes.
Requires BIFROST SC Full ori and standard manufacturing permissions. Read-only roles cannot execute it.
Complete request, error, effect and workflow chapters are available through `Help.Implementation.Get`.
Public EN/IS help pages are published with the first AppSource release.

## Minimum Business Central version

Bifrost Subcontracting requires **Business Central 28.5 or later** (application `28.5.0.0`). It depends on
Microsoft's **Subcontracting** app, which first ships in Business Central 28.5, so it cannot be installed on 28.0–28.4.
This is a deliberate exception to the 28.0 application floor used by the other Bifröst apps (Gunnar's decision of
26.11.2026, issue #28).

---

## Object ranges

| Object | Range |
| --- | --- |
| App (`app/`) | 10036885-10036984 |
| Test app (`test/`) | 97300-97399 |

---

## Documentation

All public documentation lives in the [businesscentralal/bifrost](https://github.com/businesscentralal/bifrost)
site repository and is published at <https://docs.bifrost.origo.is>.

| What | Where |
| --- | --- |
| Product documentation | <https://docs.bifrost.origo.is/en-us/subcontracting/> |
| Bifröst documentation home | <https://docs.bifrost.origo.is> |
| Release notes | [CHANGELOG.md](CHANGELOG.md) |

---

## Dependencies

| App | ID | Publisher | Version |
| --- | --- | --- | --- |
| Bifrost Foundation | `7505e808-6e52-4b96-a328-82573391297a` | Origo | 28.0.5.590 |
| Subcontracting | `1f32a50d-0057-4b95-b5df-cc04d7e89470` | Microsoft | 28.5.0.0 |

---

## Repository layout

| Folder | Content |
| --- | --- |
| `app/` | The AppSource app (`Bifrost Subcontracting`), registration and permission roles |
| `test/` | Test app (`Bifrost Subcontracting - Tests`) |
| `tools/` | Pipeline guard scripts |
| `.AL-Go/`, `.github/`, `.alpaca/` | AL-Go for GitHub / COSMO Alpaca pipeline configuration |

## Scaffold roles and discovery

| Role | Scope |
| --- | --- |
| BIFROST Subc ori | Execute registration, Subcontracting.DispatchList.Get, Subcontracting.Worksheet.Calculate and Subcontracting.Worksheet.CarryOut |
| BIFROST SC Full ori | Includes the base set; included by Foundation Full |
| BIFROST SC Read ori | Metadata discovery only; included by Foundation Read |

Foundation's Bifröst Setup page lists the installed app through its application registry.
The app has no setup page and grants no Microsoft table data. `Subcontracting.DispatchList.Get`, `Subcontracting.Worksheet.Calculate` and `Subcontracting.Worksheet.CarryOut` execute through permission set BIFROST Subc ori, which Foundation Full includes; `Subcontracting.Worksheet.CarryOut` calls the standard carry-out report. Licence administrators can discover the app without that set.

Help: [English](https://docs.bifrost.origo.is/en-us/subcontracting/) · [Íslenska](https://docs.bifrost.origo.is/is-is/subcontracting/).
