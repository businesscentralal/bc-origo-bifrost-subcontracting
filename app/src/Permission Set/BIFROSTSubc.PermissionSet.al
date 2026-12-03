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
        codeunit "Sub Show Card Impl ori" = X,
        tabledata "Subc. Carry Gate ori" = RIMD,
        codeunit "Sub Registration ori" = X,
        codeunit "Sub Setup Impl ori" = X,
        codeunit "Sub WIP Adj Impl ori" = X,
        codeunit "Sub Wksh Calc Impl ori" = X,
        codeunit "Sub WIP Reopen Impl ori" = X,
        codeunit "Sub WIP Reopen Events ori" = X,
        table "Sub WIP Write Gate ori" = X,
        tabledata "Sub WIP Write Gate ori" = R,
        codeunit "Sub Disp List Impl ori" = X,
        codeunit "Sub Disp List Guard ori" = X,
        codeunit "Sub Wksh Carry Impl ori" = X,
        codeunit "Sub Wksh Card Impl ori" = X;
}
