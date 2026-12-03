namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;
using Origo.Bifrost;
using Origo.Bifrost.Subcontracting;

/// <summary>Test-only lowered role for the ShowCard permission acceptance test.</summary>
permissionset 97348 "Sub Show No Inv ori"
{
    Assignable = false;
    Caption = 'Sub Show No Inv ori', Locked = true;
    IncludedPermissionSets = "BIFROST Read ori", "BIFROST SC Read ori";
    Permissions = codeunit "Sub Show Card Run ori" = X,
        tabledata "Requisition Line" = R,
        tabledata "Req. Wksh. Template" = R,
        tabledata "Item" = R,
        tabledata "Work Center" = R,
        tabledata "Prod. Order Routing Line" = R;
}
