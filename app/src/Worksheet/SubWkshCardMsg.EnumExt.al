namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>
/// Registers Subcontracting.Worksheet.ShowCard on Foundation's message type enum.
/// </summary>
enumextension 10036930 "Sub Wksh Card Msg ori" extends "Message Type ori"
{
    /// <summary>Returns the item, work center and routing line card data behind one subcontracting worksheet line.</summary>
    value(10036931; "Subcontracting.Worksheet.ShowCard")
    {
        Caption = 'Subcontracting.Worksheet.ShowCard', Locked = true;
        Implementation = "Msg Interface ori" = "Sub Wksh Card Impl ori", "Msg Discovery ori" = "Sub Wksh Card Impl ori", "Msg Contract ori" = "Sub Wksh Card Impl ori";
    }
}
