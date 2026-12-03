namespace Origo.Bifrost.Subcontracting;

/// <summary>
/// Read role: scaffold metadata and the read message types Subcontracting.DispatchList.Get and Subcontracting.Worksheet.ShowCard. No business table data is granted.
/// </summary>
permissionset 10036892 "BIFROST SC Read ori"
{
    Caption = 'Bifrost Subcontracting Read', MaxLength = 30, Comment = 'is-IS=Bifröst undirverktakar lestur';
    Assignable = true;
    Access = Public;

    Permissions = codeunit "Sub Show Card Impl ori" = X,
        codeunit "Sub Registration ori" = X,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X,
        codeunit "Sub Wksh Card Impl ori" = X;
}
