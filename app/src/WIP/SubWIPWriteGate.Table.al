namespace Origo.Bifrost.Subcontracting;

/// <summary>Permission token for WIP writes; no rows are stored.</summary>
table 10036963 "Sub WIP Write Gate ori"
{
    Access = Internal;
    DataClassification = SystemMetadata;
    Caption = 'Subcontracting WIP write permission', Comment = 'is-IS=Skrifheimild verks í vinnslu hjá undirverktaka';
    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key', Comment = 'is-IS=Aðallykill';
        }
    }
    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }
}
