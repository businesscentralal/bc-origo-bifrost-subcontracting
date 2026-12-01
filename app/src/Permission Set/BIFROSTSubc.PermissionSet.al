namespace Origo.Bifrost.Subcontracting;

/// <summary>
/// Grants execution of subcontracting messages without granting access to business data.
/// </summary>
permissionset 10036888 "BIFROST Subc ori"
{
    Caption = 'Bifrost Subcontracting', MaxLength = 30, Comment = 'is-IS=Bifröst - undirverktakar';
    Assignable = true;
    Access = Public;

    Permissions =
        codeunit "Sub Registration ori" = X,
        codeunit "Sub WIP Adj Impl ori" = X,
        codeunit "Sub Wksh Calc Impl ori" = X,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X;
}
