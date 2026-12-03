namespace Origo.Bifrost.Subcontracting.Test;

/// <summary>Object coverage for the test-only ShowCard fixtures and Modify observer.</summary>
permissionset 97349 "Sub Show Card Test ori"
{
    Assignable = false;
    Caption = 'ShowCard test fixture', Locked = true;
    Permissions = table "Sub Show Card Fixture ori" = X,
        tabledata "Sub Show Card Fixture ori" = RIMD,
        codeunit "Sub Show Card Run ori" = X,
        codeunit "Sub Show Card Observe ori" = X;
}
