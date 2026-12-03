namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;

/// <summary>
/// Test-only read rights for Subcontracting.Worksheet.ShowCard: worksheet lines, work centers and routing lines, but not items.
/// </summary>
permissionset 97341 "Sub Card Tst ori"
{
    Assignable = true;
    Caption = 'Subcontracting card test reads';
    Permissions = tabledata "Requisition Line" = R,
                  tabledata "Req. Wksh. Template" = R,
                  tabledata "Work Center" = R,
                  tabledata "Prod. Order Routing Line" = R;
}
