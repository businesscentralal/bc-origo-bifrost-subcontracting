namespace Origo.Bifrost.Subcontracting;

using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;

/// <summary>Reopens one finished production order and its WIP using Microsoft's status-change subscriber.</summary>
codeunit 10036961 "Sub WIP Reopen Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    var
        WIPNotReopenedLbl: Label 'The standard Subcontracting subscriber did not reopen every WIP entry. Check that Microsoft Subcontracting is enabled. Nothing was changed.', Comment = 'is-IS=Staðlaða áskriftin fyrir undirverktaka opnaði ekki allar færslur verks í vinnslu aftur. Athugaðu hvort Microsoft Subcontracting sé virkt. Engu var breytt.';
        InvalidNoLbl: Label 'Send no as nonblank text of at most 20 characters.', Comment = 'is-IS=Sendu no sem texta sem er ekki auður og er í mesta lagi 20 stafir.';
        MissingLbl: Label 'A finished production order number is required.', Comment = 'is-IS=Númer lokinnar framleiðslupöntunar er áskilið.';
        NotFoundLbl: Label 'Finished production order %1 was not found.', Comment = '%1 = order number, is-IS=Lokin framleiðslupöntun %1 fannst ekki.';
        NextLbl: Label 'Select a finished production order that has not been reopened before.', Comment = 'is-IS=Veldu lokna framleiðslupöntun sem hefur ekki verið opnuð aftur áður.';
        PermissionLbl: Label 'Subcontracting WIP write permission and manufacturing table permissions are required.', Comment = 'is-IS=Skrifheimild verks í vinnslu hjá undirverktaka og heimildir á framleiðslutöflum eru áskildar.';
        PermissionNextLbl: Label 'Ask an administrator for BIFROST SC Full ori and the standard manufacturing permissions.', Comment = 'is-IS=Biddu stjórnanda um BIFROST SC Full ori og staðlaðar framleiðsluheimildir.';

    trigger OnRun()
    begin
        Apply(Rec);
    end;

    /// <summary>Requires the feature write token for discovery and execution.</summary>
    procedure IsEnabled(): Boolean
    var
        Gate: Record "Sub WIP Write Gate ori";
    begin
        exit(Gate.WritePermission());
    end;

    /// <summary>Identifies the affected WIP ledger table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Subcontractor WIP Ledger Entry");
    end;

    /// <summary>Declares an inbound operation.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Returns the localized catalogue description.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Reopens the WIP entries of one finished production order by moving the order back to Released through standard Business Central. No ledger entries are posted.', Comment = 'is-IS=Opnar aftur verk í vinnslu á einni lokinni framleiðslupöntun með því að færa pöntunina aftur í útgefna stöðu með staðlaðri virkni Business Central. Engar fjárhagsfærslur eru bókaðar.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized search keywords.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, WIP, reopen, finished production order, released', Comment = 'is-IS=undirverktakar, verk í vinnslu, opna aftur, lokin framleiðslupöntun, útgefin';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains that the operation also changes the production order status.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;

    /// <summary>Validates the caller and runs the native move inside a rollback boundary.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        BusinessCentralNextStepTxt: Label 'Correct the standard Business Central error before retrying.', Comment = 'is-IS=Leiðréttu stöðluðu Business Central villuna áður en þú reynir aftur.';
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        if not IsEnabled() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionLbl, '', '', '', PermissionNextLbl);
            exit;
        end;
        Argument.SetErrorContext('', '', BusinessCentralNextStepTxt);
        if Argument."Omit Commit" then
            Apply(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub WIP Reopen Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    local procedure Apply(var Argument: Record "Message Argument ori")
    var
        ProductionOrder: Record "Production Order";
        ReleasedOrder: Record "Production Order";
        WIPEntry: Record "Subcontractor WIP Ledger Entry";
        StatusMgt: Codeunit "Prod. Order Status Management";
        Events: Codeunit "Sub WIP Reopen Events ori";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        OrderNo: Code[20];
        RawNo: Text;
        SerializedNo: Text;
        WIPCount: Integer;
    begin
        Request := Argument.GetRequestJson();
        if not Request.Get('no', Token) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingLbl, 'no', '', '', InvalidNoLbl);
            exit;
        end;
        if not Token.IsValue() then begin
            InvalidNo(Argument);
            exit;
        end;
        Token.WriteTo(SerializedNo);
        if CopyStr(SerializedNo, 1, 1) <> '"' then begin
            InvalidNo(Argument);
            exit;
        end;
        RawNo := Token.AsValue().AsText();
        if (StrLen(RawNo) > MaxStrLen(OrderNo)) or (RawNo.Trim() = '') then begin
            InvalidNo(Argument);
            exit;
        end;
        OrderNo := CopyStr(RawNo, 1, MaxStrLen(OrderNo));
        if not (ProductionOrder.ReadPermission() and ProductionOrder.WritePermission() and WIPEntry.ReadPermission() and WIPEntry.WritePermission()) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionLbl, '', '', '', PermissionNextLbl);
            exit;
        end;
        ProductionOrder.LockTable();
        if not ProductionOrder.Get(ProductionOrder.Status::Finished, OrderNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(NotFoundLbl, OrderNo), 'no', OrderNo, '', NextLbl);
            exit;
        end;
        WIPEntry.SetCurrentKey("Prod. Order No.", "Prod. Order Status", "Prod. Order Line No.", "Routing Reference No.", "Routing No.", "Operation No.", "Location Code");
        WIPEntry.SetRange("Prod. Order No.", OrderNo);
        WIPCount := WIPEntry.Count();
        SetMissingOutputNextStep(Argument, OrderNo);
        Events.SetOrder(ProductionOrder);
        BindSubscription(Events);
        // The public wrapper preserves the native once-only and output checks. Its subscriber
        // changes WIP status. Local subscriber lifetime also unbinds on error.
        StatusMgt.ReopenFinishedProdOrder(ProductionOrder);
        UnbindSubscription(Events);
        WIPEntry.SetFilter("Prod. Order Status", '<>%1', WIPEntry."Prod. Order Status"::Released);
        if not WIPEntry.IsEmpty() then
            Error(WIPNotReopenedLbl);
        ReleasedOrder.Get(ReleasedOrder.Status::Released, OrderNo);
        Response.Add('status', 'Success');
        Response.Add('no', OrderNo);
        Response.Add('systemId', Format(ReleasedOrder.SystemId, 0, 4));
        Response.Add('productionOrderStatus', 'Released');
        Response.Add('reopened', ReleasedOrder.Reopened);
        Response.Add('wipEntryCount', WIPCount);
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    // Business Central says that output is missing but not where, so the next step names the lines.
    local procedure SetMissingOutputNextStep(var Argument: Record "Message Argument ori"; OrderNo: Code[20])
    var
        ProdOrderLine: Record "Prod. Order Line";
        LineNos: Text;
        MissingOutputNextStepTxt: Label 'No output is posted on line(s) %2 of production order %1. Business Central reopens only an order with output on every line, so do not send this order again; create a new released production order for what remains.', Comment = '%1 = production order number, %2 = line numbers; is-IS=Engin framleiðsla er bókuð á línu(r) %2 í framleiðslupöntun %1. Business Central opnar aðeins aftur pöntun með framleiðslu á öllum línum, svo ekki senda þessa pöntun aftur; stofnaðu nýja útgefna framleiðslupöntun fyrir það sem eftir er.';
    begin
        ProdOrderLine.SetRange(Status, ProdOrderLine.Status::Finished);
        ProdOrderLine.SetRange("Prod. Order No.", OrderNo);
        ProdOrderLine.SetRange("Finished Quantity", 0);
        ProdOrderLine.SetLoadFields("Line No.");
        if not ProdOrderLine.FindSet() then
            exit;
        repeat
            if LineNos <> '' then
                LineNos += ', ';
            LineNos += Format(ProdOrderLine."Line No.", 0, 9);
        until ProdOrderLine.Next() = 0;
        Argument.SetErrorContext('', '', StrSubstNo(MissingOutputNextStepTxt, OrderNo, LineNos));
    end;

    local procedure InvalidNo(var Argument: Record "Message Argument ori")
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidNoLbl, 'no', '', '', InvalidNoLbl);
    end;

    /// <summary>Returns the envelope contract chapter.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Envelope.ReadFrom('{"subject":{"use":"notUsed"},"dataRequired":true,"version":"1.0","contentType":"text/json"}');
        exit(true);
    end;

    /// <summary>Returns the target contract chapter.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.ReadFrom('[{"source":"data.no","form":"Code[20]","description":"Exactly one finished production order."}]');
        exit(true);
    end;

    /// <summary>Returns the parameters contract chapter.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.ReadFrom('[{"name":"no","type":"string","required":true,"maxLength":20,"description":"Number of the finished production order to move back to Released, reopening its WIP."}]');
        exit(true);
    end;

    /// <summary>Returns the response contract chapter.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    begin
        Response.ReadFrom('{"contentType":"text/json","fields":[{"name":"status","type":"string","description":"Success"},{"name":"no","type":"string","description":"Production order number."},{"name":"systemId","type":"string","description":"New Released order SystemId; the finished order identity no longer exists."},{"name":"productionOrderStatus","type":"string","description":"Released"},{"name":"reopened","type":"boolean","description":"True after the native reopen."},{"name":"wipEntryCount","type":"integer","description":"Number of existing WIP entries associated with the order; zero is valid."}]}');
        exit(true);
    end;

    /// <summary>Returns the errors contract chapter.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.ReadFrom('[{"code":"MissingParameter","when":"no is absent.","fix":"Send no."},{"code":"InvalidParameterFormat","when":"no is blank, non-text or longer than 20 characters.","fix":"Send a nonblank Code[20]."},{"code":"RecordNotFound","when":"No finished order has that number, including a repeated call after success.","fix":"Read the Released order; do not retry a successful reopen."},{"code":"PermissionDenied","when":"Feature write token or business table permissions are missing.","fix":"Assign BIFROST SC Full ori and standard manufacturing permissions."},{"code":"BusinessCentralError","when":"The native once-only, output or related-record validation fails. All business changes roll back.","fix":"Correct the standard Business Central error before retrying."},{"code":"UnknownParameter","when":"An undeclared data key was sent.","fix":"Send only no."}]');
        exit(true);
    end;

    /// <summary>Returns the effect contract chapter.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.ReadFrom('{"effect":"write","idempotent":false,"permissionSet":"BIFROST SC Full ori plus standard manufacturing permissions","changes":"Moves one finished production order and its related records back to Released. The Microsoft Subcontracting subscriber changes the existing WIP entries to Released. No ledger entries are created or posted. The order receives a new SystemId.","preconditions":["The order is Finished and has not previously been reopened.","All order lines have posted output, as required by standard Business Central."]}');
        exit(true);
    end;

    /// <summary>Returns the related contract chapter.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        Related.ReadFrom('[{"name":"Data.Records.Get","useInsteadWhen":"Inspect the production order or WIP entries without changing them."}]');
        exit(true);
    end;

    /// <summary>Returns the workflow contract chapter.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        Workflow.ReadFrom('{"steps":[{"messageType":"Data.Records.Get","purpose":"Inspect the finished order and its WIP."},{"messageType":"Subcontracting.WIPLedger.Reopen","purpose":"Call once with the finished order no."},{"messageType":"Data.Records.Get","purpose":"Read the Released order by the returned systemId and verify its WIP."}]}');
        exit(true);
    end;

    /// <summary>Returns the examples contract chapter.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    begin
        Examples.ReadFrom('[{"title":"Reopen the WIP and its finished production order.","request":{"type":"Subcontracting.WIPLedger.Reopen","data":{"no":"XWIP001"}},"response":{"status":"Success","no":"XWIP001","productionOrderStatus":"Released","reopened":true,"wipEntryCount":2}}]');
        exit(true);
    end;

    /// <summary>Returns the overview contract chapter.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Reopens WIP by running the standard Finished-to-Released production order operation. The WIP-only routine is local to Microsoft and is not copied or invoked directly.';
        exit(true);
    end;

    /// <summary>Returns the notes contract chapter.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'A successful call also moves the production order and related records. It is not a WIP-only repair operation. When the separate Manufacturing app is installed, Manufacturing.ProductionOrder.Reopen also reopens subcontracting WIP. Native once-only and output checks apply. An order without WIP can be reopened with wipEntryCount 0. Repeating the call finds no Finished order and changes nothing. Omit Commit preserves the caller transaction; ordinary calls commit atomically. No app-specific metering. Public documentation is published with the first AppSource release.';
        exit(true);
    end;

    /// <summary>Leaves metering to Foundation.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;
}
