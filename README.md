# Bifröst Subcontracting

**App name:** Bifrost Subcontracting
**Publisher:** Origo — **Version:** 28.0.0.0 — **Target:** Cloud (BC 28.5, runtime 17.0)
**App ID:** `a1a7e927-8beb-4ab5-b2c3-68d0f339e43b` — **Test app ID:** `81cc895f-e3a4-4ef2-93e4-1ef8da227d59`
**Object ID range:** 10036885–10036984 (tests 97300–97399) — **Namespace:** `Origo.Bifrost.Subcontracting`

Bifrost Subcontracting will make Microsoft's **Subcontracting** app callable from outside Business Central through
Bifröst message types, so an agent can operate it end to end. It is built on the same basis as
[Bifrost Subscription Billing](https://github.com/businesscentralal/bc-origo-bifrost-subscription-billing).

**Microsoft source:** <https://github.com/microsoft/BCApps/tree/main/src/Apps/W1/Subcontracting>

**Scope:** `Subcontracting.Worksheet.ShowCard`, Foundation registration, permission roles, `Subcontracting.SubcontractorPrice.Apply`, `Subcontracting.Worksheet.Calculate`, `Subcontracting.Worksheet.CarryOut`, `Subcontracting.Setup.Configure`, `Subcontracting.WIPLedger.Reopen` and `Subcontracting.DispatchList.Get`.

| Message type | Effect | What it does |
| --- | --- | --- |
| `Subcontracting.DispatchList.Get` | read (one staging row) | Returns the subcontractor dispatch list of one subcontracting purchase order as a PDF in Bifröst staging. Nothing is archived, logged or printed. |
| `Subcontracting.Worksheet.ShowCard` | read | Returns the item, work center and production routing line behind one subcontracting worksheet line in one read. Nothing changes and no page opens. Without Item, Work Center or routing line read, only that section is null with a warning. |

### Reopen WIP

Send `{"type":"Subcontracting.WIPLedger.Reopen","data":{"no":"XWIP001"}}` for one finished production order.
The operation moves the order and its related records to Released through standard Business Central;
Microsoft's subscriber changes its existing subcontracting WIP entries to Released. It does not post ledger entries.
The response includes `no`, the new `systemId`, `productionOrderStatus`, `reopened` and `wipEntryCount`.
The native once-only and output checks apply. An order with no WIP returns count 0. Repeat calls fail without changes.
Requires BIFROST SC Full ori and standard manufacturing permissions. Read-only roles cannot execute it.
Complete request, error, effect and workflow chapters are available through `Help.Implementation.Get`.
Public EN/IS help pages are published with the first AppSource release.

Microsoft first shipped Subcontracting in BC 28.5. Gunnar approved this app retaining the **28.5 minimum** on 26 November 2026 (issue #28).

## Subcontracting.SubcontractorPrice.Apply

Write · idempotent for unchanged prices, work centers, quantities, exchange rates and work date.

Re-applies Microsoft subcontractor pricing without a full production order refresh. The handler calls
`Subc. Price Management.GetSubcPriceList` for selected subcontracting operations. Microsoft calculates
quantity breaks, unit conversion, currency conversion, direct cost, indirect cost and overhead.
A line without a usable nonzero price keeps its existing costs. Internal operations are reported as skipped.

```json
{"prodOrderStatus":"released","prodOrderNo":"XPROD001","expectedCount":1,"operationNo":"10"}
```

| Key | Required | Meaning |
| --- | --- | --- |
| prodOrderStatus | Yes | `planned`, `firmPlanned` (or `firm planned`), `released` |
| prodOrderNo | Yes | Exact production order number, at most 20 characters |
| expectedCount | Yes | Nonnegative integer; exact count of selected subcontracting lines, including lines without a price |
| routingNo | No | Exact routing number, at most 20 characters |
| operationNo | No | Exact operation number, at most 10 characters |
| lineNo | No | Nonnegative integer; production order line, mapped to its routing reference |

Unknown keys, wrong JSON types, empty strings, surrounding whitespace and overlong strings are refused before writes.
Finished orders are refused. Missing orders/production lines, no subcontracting operations and count mismatches
change nothing. Microsoft pricing must be enabled in Manufacturing Setup.

A successful response contains `status`, `updatedCount`, and `lines`. Every selected routing line has
`lineNo` (routing reference), `routingNo`, `operationNo`, `workCenterNo`, `skipped`, `priceFound`,
`directUnitCost`, `unitCost`, `unitOfMeasure`, and `currency`. `unitCost` is **Unit Cost per** on the routing line.
`currency` is blank because Microsoft converts routing costs into local currency. `priceFound` means a usable
nonzero price selected by Microsoft's filters and quantity break; a zero price does not replace costs.
The no-match detector only reads prices; it never calculates or assigns cost fields.

Requires **BIFROST SC Full ori**, inherited through **BIFROST Full ori**, plus Microsoft manufacturing data
permissions. The read role has no execution grant for the write handler. All routing changes are atomic:
a failure on any operation rolls back the whole call. There is no delete operation and no external provider call.

Runtime help is available in en-US and is-IS through Foundation's message-type help.
Related: `Manufacturing.ProductionOrder.Refresh` also applies subcontractor pricing as part of a full refresh.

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
| BIFROST Subc ori | Execute registration, Subcontracting.DispatchList.Get, Subcontracting.Worksheet.Calculate, Subcontracting.Worksheet.CarryOut and Subcontracting.Worksheet.ShowCard |
| BIFROST SC Full ori | Includes the base set; included by Foundation Full |
| BIFROST SC Read ori | Metadata discovery only; included by Foundation Read |

Foundation's Bifröst Setup page lists the installed app through its application registry.
The app has no setup page and grants no Microsoft table data. The full role grants execution of price application. `Subcontracting.DispatchList.Get`, `Subcontracting.Worksheet.Calculate` and `Subcontracting.Worksheet.CarryOut` execute through permission set BIFROST Subc ori, which Foundation Full includes; `Subcontracting.Worksheet.CarryOut` calls the standard carry-out report. Licence administrators can discover the app without that set. `Subcontracting.Setup.Configure` saves the worksheet template and batch on Manufacturing Setup and completes the Subcontracting Setup Wizard when it exists.

Help: [English](https://docs.bifrost.origo.is/en-us/subcontracting/) · [Íslenska](https://docs.bifrost.origo.is/is-is/subcontracting/).

## Subcontracting.Worksheet.ShowCard

```json
{"type":"Subcontracting.Worksheet.ShowCard","data":{"worksheetTemplateName":"SUBCON","journalBatchName":"DEFAULT","lineNo":10000,"include":["item","workCenter","routingLine"]}}
```

Use `systemId` alone instead of the template/batch/line selector. The response always contains `line`; `include` defaults to all three related sections. Unrequested sections are absent. A requested section without a related record is null. Restricted Item or Work Center reads null only that section with a warning. Restricted inventory calculation omits `item.inventory` with `FieldReadRestricted` rather than returning zero.

A missing selector returns `MissingParameter`; conflicting or invalid selectors and non-subcontracting templates return `InvalidParameter`; an unknown line returns `RecordNotFound`; missing Requisition Line read permission returns `PermissionDenied`. Every refusal includes `nextStep`. No business record is written or page opened. The canonical field-level contract is available in `Help.Implementation.Get` / Bifröst Message Types help in 1033 and 1039. Foundation Read and Full include execution; Microsoft business-data read permissions must be assigned separately.
