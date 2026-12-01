namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>Registers the approved subcontracting WIP reopen operation.</summary>
enumextension 10036960 "Sub WIP Msg Type ori" extends "Message Type ori"
{
    /// <summary>Reopens one finished order and its WIP through the native status change.</summary>
    value(10036960; "Subcontracting.WIPLedger.Reopen")
    {
        Caption = 'Subcontracting.WIPLedger.Reopen', Locked = true;
        Implementation = "Msg Interface ori" = "Sub WIP Reopen Impl ori", "Msg Discovery ori" = "Sub WIP Reopen Impl ori", "Msg Contract ori" = "Sub WIP Reopen Impl ori";
    }
}
