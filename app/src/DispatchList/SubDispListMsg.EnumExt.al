namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>
/// Registers the subcontractor dispatch list message on Foundation's message type enum.
/// </summary>
enumextension 10036905 "Sub Disp List Msg ori" extends "Message Type ori"
{
    /// <summary>Renders the subcontractor dispatch list of one subcontracting purchase order as a PDF in Foundation staging.</summary>
    value(10036906; "Subcontracting.DispatchList.Get")
    {
        Caption = 'Subcontracting.DispatchList.Get', Locked = true;
        Implementation = "Msg Interface ori" = "Sub Disp List Impl ori", "Msg Discovery ori" = "Sub Disp List Impl ori", "Msg Contract ori" = "Sub Disp List Impl ori";
    }
}
