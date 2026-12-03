namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>Registers the read-only worksheet card message.</summary>
enumextension 10036925 "Sub Show Card Msg ori" extends "Message Type ori"
{
    /// <summary>Returns card data behind a subcontracting worksheet line.</summary>
    value(10036926; "Subcontracting.Worksheet.ShowCard")
    {
        Caption = 'Subcontracting.Worksheet.ShowCard', Locked = true;
        Implementation = "Msg Interface ori" = "Sub Show Card Impl ori", "Msg Discovery ori" = "Sub Show Card Impl ori", "Msg Contract ori" = "Sub Show Card Impl ori";
    }
}
