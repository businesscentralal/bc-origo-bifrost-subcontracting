namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Requisition;

/// <summary>
/// Read role: scaffold metadata and the read message types Subcontracting.DispatchList.Get and Subcontracting.Worksheet.ShowCard. Indirect reads of worksheet template and batch setup are used only through the status provider; no direct table access and no write.
/// </summary>
permissionset 10036892 "BIFROST SC Read ori"
{
    Caption = 'Bifrost Subcontracting Read', MaxLength = 30, Comment = 'is-IS=Bifröst undirverktakar lestur';
    Assignable = true;
    Access = Public;

    Permissions = codeunit "Sub Registration ori" = X,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X,
        codeunit "Sub Wksh Card Impl ori" = X,
        codeunit "Sub App Status ori" = X,
        tabledata "Req. Wksh. Template" = r,
        tabledata "Requisition Wksh. Name" = r;
}
