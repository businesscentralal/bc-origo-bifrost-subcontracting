namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>
/// Grants Foundation's read role metadata discovery and the read message types without any business-data writes.
/// Codeunits are listed directly (not through IncludedPermissionSets: AS0112/AA0052); Microsoft table rights (AS0110/AA0050) come from the codeunits' own Permissions.
/// </summary>
permissionsetextension 10036890 "BIFROST SubcRead ori" extends "BIFROST Read ori"
{
    Permissions = codeunit "Sub Registration ori" = X,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X,
        codeunit "Sub Wksh Card Impl ori" = X,
        codeunit "Sub App Status ori" = X;
}
