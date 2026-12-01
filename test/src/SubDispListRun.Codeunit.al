namespace Origo.Bifrost.Subcontracting.Test;

using Origo.Bifrost;

/// <summary>
/// Runs Subcontracting.DispatchList.Get in its own Codeunit.Run so a permission test can catch a platform error.
/// </summary>
codeunit 97321 "Sub Disp List Run ori"
{
    var
        RequestText: Text;
        ResponseText: Text;

    /// <summary>Sets the JSON request to send.</summary>
    /// <param name="NewRequestText">The request JSON.</param>
    procedure SetRequest(NewRequestText: Text)
    begin
        RequestText := NewRequestText;
    end;

    /// <summary>Returns the response text of the last run.</summary>
    /// <returns>The response JSON text.</returns>
    procedure GetResponse(): Text
    begin
        exit(ResponseText);
    end;

    trigger OnRun()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.DispatchList.Get", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
    end;
}
