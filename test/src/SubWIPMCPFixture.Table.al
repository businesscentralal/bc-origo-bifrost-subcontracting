namespace Origo.Bifrost.Subcontracting.Test;

/// <summary>Test-only MCP seed/cleanup trigger, restricted to two issue-16 demo order numbers.</summary>
table 97362 "Sub WIP MCP Fixture ori"
{
    DataClassification = SystemMetadata;
    Caption = 'WIP MCP test fixture', Locked = true;
    fields
    {
        field(1; Code; Code[20])
        {
            Caption = 'Code', Locked = true;
        }
    }
    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    trigger OnInsert()
    var
        Data: Codeunit "Sub WIP Test Data ori";
    begin
        CheckCode();
        Data.Seed(Code, true);
    end;

    trigger OnDelete()
    var
        Data: Codeunit "Sub WIP Test Data ori";
    begin
        CheckCode();
        Data.Cleanup(Code);
    end;

    trigger OnRename()
    begin
        Error('Test fixture keys cannot be renamed.');
    end;

    local procedure CheckCode()
    begin
        if not (Code in ['XSC16-MCP-EN', 'XSC16-MCP-IS']) then
            Error('Only the issue-16 MCP demo order numbers are allowed.');
    end;
}
