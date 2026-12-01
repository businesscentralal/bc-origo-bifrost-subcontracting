namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>
/// Registers Subcontracting.Setup.Configure on Foundation's message type enum.
/// </summary>
enumextension 10036920 "Sub Setup Msg ori" extends "Message Type ori"
{
    /// <summary>Saves subcontracting company defaults and completes the assisted setup.</summary>
    value(10036921; "Subcontracting.Setup.Configure")
    {
        Caption = 'Subcontracting.Setup.Configure', Locked = true;
        Implementation = "Msg Interface ori" = "Sub Setup Impl ori", "Msg Discovery ori" = "Sub Setup Impl ori", "Msg Contract ori" = "Sub Setup Impl ori";
    }
}
