namespace Origo.Bifrost.Subcontracting;

using Origo.Bifrost;

/// <summary>Registers subcontractor price application.</summary>
enumextension 10036910 "Sub Price Msg ori" extends "Message Type ori"
{
    /// <summary>Re-applies Microsoft subcontractor prices to production routing lines.</summary>
    value(10036911; "Subcontracting.SubcontractorPrice.Apply")
    {
        Caption = 'Subcontracting.SubcontractorPrice.Apply', Locked = true, Comment = 'Published message type key; is-IS=Subcontracting.SubcontractorPrice.Apply';
        Implementation = "Msg Interface ori" = "Sub Price Apply Impl ori", "Msg Discovery ori" = "Sub Price Apply Impl ori", "Msg Contract ori" = "Sub Price Apply Impl ori";
    }
}
