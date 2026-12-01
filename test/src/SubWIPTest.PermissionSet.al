namespace Origo.Bifrost.Subcontracting.Test;

/// <summary>Permission coverage for test-only WIP fixture objects; not part of the product app.</summary>
permissionset 97363 "Sub WIP Test ori"
{
    Assignable = false;
    Caption = 'WIP fixture tests', Locked = true;
    Permissions = tabledata "Sub WIP MCP Fixture ori" = RIMD,
                  table "Sub WIP MCP Fixture ori" = X,
                  codeunit "Sub WIP Test Data ori" = X;
}
