namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;

/// <summary>
/// Permission coverage for test-only WIP fixture objects; not part of the product app.
/// The production order and WIP rights leave the WIP write gate as the only right the refused caller in 97360 lacks.
/// </summary>
permissionset 97363 "Sub WIP Test ori"
{
    Assignable = false;
    Caption = 'WIP fixture tests', Locked = true;
    Permissions = tabledata "Sub WIP MCP Fixture ori" = RIMD,
                  table "Sub WIP MCP Fixture ori" = X,
                  codeunit "Sub WIP Test Data ori" = X,
                  codeunit "Sub WIP Reopen Run ori" = X,
                  tabledata "Production Order" = RIMD,
                  tabledata "Subcontractor WIP Ledger Entry" = RIMD;
}
