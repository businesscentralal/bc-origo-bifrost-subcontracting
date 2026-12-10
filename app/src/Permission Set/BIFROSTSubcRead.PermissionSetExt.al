namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Requisition;
using Origo.Bifrost;

/// <summary>
/// Grants Foundation's read role metadata discovery and the read message types without any business-data writes.
/// Permissions are listed directly (not through IncludedPermissionSets) because "BIFROST SC Read ori" holds Microsoft table rights (AS0112/AA0052).
/// Keep in sync with "BIFROST SC Read ori".
/// </summary>
permissionsetextension 10036890 "BIFROST SubcRead ori" extends "BIFROST Read ori"
{
    Permissions = codeunit "Sub Registration ori" = X,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X,
        codeunit "Sub Wksh Card Impl ori" = X,
        codeunit "Sub App Status ori" = X,
        tabledata "Req. Wksh. Template" = R,
        tabledata "Requisition Wksh. Name" = R;
}
