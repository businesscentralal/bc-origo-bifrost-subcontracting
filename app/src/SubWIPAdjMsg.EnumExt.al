namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>
/// Registers the subcontracting WIP adjustment message on Foundation's message type enum.
/// </summary>
enumextension 10036899 "Sub WIP Adj Msg ori" extends "Message Type ori"
{
    /// <summary>Sets a new WIP quantity for one production order operation and creates the adjustment WIP ledger entry.</summary>
    value(10036900; "Subcontracting.WIPLedger.Adjust")
    {
        Caption = 'Subcontracting.WIPLedger.Adjust', Locked = true;
        Implementation = "Msg Interface ori" = "Sub WIP Adj Impl ori", "Msg Discovery ori" = "Sub WIP Adj Impl ori", "Msg Contract ori" = "Sub WIP Adj Impl ori";
    }
}
