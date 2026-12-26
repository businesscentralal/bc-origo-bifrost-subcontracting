namespace Origo.Bifrost.Subcontracting.Test;

using Origo.Bifrost;
using System.Utilities;

/// <summary>
/// Runs WIP reopening through the dispatcher so a refusal can be observed under lowered permissions.
/// </summary>
codeunit 97364 "Sub WIP Reopen Run ori"
{
    var
        LanguageId: Integer;
        RequestText: Text;
        ResponseText: Text;

    /// <summary>Sets the JSON request and the language to send.</summary>
    /// <param name="NewRequestText">The data JSON to send.</param>
    /// <param name="NewLanguageId">The Windows language ID of the message.</param>
    procedure SetRequest(NewRequestText: Text; NewLanguageId: Integer)
    begin
        RequestText := NewRequestText;
        LanguageId := NewLanguageId;
        ResponseText := '';
    end;

    /// <summary>Returns the response text of the last run.</summary>
    procedure GetResponse(): Text
    begin
        exit(ResponseText);
    end;

    trigger OnRun()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseStream: InStream;
        ContentType: Text[100];
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        RequestContent.AddText(RequestText);
        // false matches queue dispatch, where the handler checks the write gate before its isolated Codeunit.Run.
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.WIPLedger.Reopen", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ContentType, ResponseTime, false);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseStream.Read(ResponseText);
    end;
}
