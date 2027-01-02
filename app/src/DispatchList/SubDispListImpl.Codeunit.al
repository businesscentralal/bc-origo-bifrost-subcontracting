namespace Origo.Bifrost.Subcontracting;

using Microsoft.Manufacturing.Subcontracting;
using Microsoft.Purchases.Document;
using System.Globalization;
using System.Utilities;
using Origo.Bifrost;

/// <summary>
/// Renders report Subc. Dispatching List for one subcontracting purchase order as a PDF and stores it in Foundation staging.
/// </summary>
codeunit 10036906 "Sub Disp List Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MissingKeyErr: Label 'Provide %1.', Comment = '%1 = request key||is-IS=Tilgreindu %1.';
        TooLongErr: Label '%1 is longer than the %2 characters Business Central allows.', Comment = '%1 = request key, %2 = max length||is-IS=%1 er lengra en þeir %2 stafir sem Business Central leyfir.';
        NotTextErr: Label '%1 must be a text value.', Comment = '%1 = request key||is-IS=%1 verður að vera textagildi.';
        UnknownKeyErr: Label 'Unknown request key %1.', Comment = '%1 = request key||is-IS=Óþekktur beiðnilykill %1.';
        OrderMissingErr: Label 'Purchase order %1 was not found.', Comment = '%1 = purchase order number||is-IS=Innkaupapöntun %1 fannst ekki.';
        NotSubcontractingErr: Label 'Purchase order %1 is not a subcontracting order.', Comment = '%1 = purchase order number||is-IS=Innkaupapöntun %1 er ekki undirverktakapöntun.';
        NoSubcLinesErr: Label 'Purchase order %1 has no subcontracting lines linked to a production order.', Comment = '%1 = purchase order number||is-IS=Innkaupapöntun %1 hefur engar undirverktakalínur tengdar framleiðslupöntun.';
        LanguageMissingErr: Label 'Language %1 was not found.', Comment = '%1 = language code||is-IS=Tungumálið %1 fannst ekki.';
        NothingRenderedErr: Label 'The dispatch list for purchase order %1 was empty. Check that the Subcontracting app is active in Manufacturing Setup.', Comment = '%1 = purchase order number||is-IS=Afhendingarlisti innkaupapöntunar %1 var tómur. Athugaðu að undirverktakaforritið sé virkt í framleiðslugrunni.';
        NoPermissionErr: Label 'User %1 does not have permission to read purchase orders, so the dispatch list cannot be produced.', Comment = '%1 = User ID||is-IS=Notandinn %1 hefur ekki heimild til að lesa innkaupapantanir, því er ekki hægt að útbúa afhendingarlistann.';
        NextStepPermissionTxt: Label 'Ask an administrator to assign a permission set that reads purchase orders in addition to BIFROST Subc ori.', Comment = 'is-IS=Biddu stjórnanda um að úthluta heimildasamstæðu sem les innkaupapantanir til viðbótar við BIFROST Subc ori.';
        PermissionExpectedTxt: Label 'read permission on purchase headers and purchase lines', Comment = 'is-IS=lesheimild á innkaupahausa og innkaupalínur';
        AtMostTxt: Label 'At most %1 characters', Comment = '%1 = max length||is-IS=Mest %1 stafir';
        NextStepProvideTxt: Label 'Send the key in data and call again.', Comment = 'is-IS=Sendu lykilinn í data og kallaðu aftur.';
        NextStepUnknownTxt: Label 'Remove this key or consult Help.Implementation.Get for the declared parameters.', Comment = 'is-IS=Fjarlægðu þennan lykil eða skoðaðu Help.Implementation.Get til að sjá skilgreind viðföng.';
        NextStepCorrectTxt: Label 'Correct the value of this key and call again.', Comment = 'is-IS=Leiðréttu gildi þessa lykils og kallaðu aftur.';
        NextStepOrderTxt: Label 'Send the number of a subcontracting purchase order that has subcontracting lines.', Comment = 'is-IS=Sendu númer undirverktakapöntunar sem hefur undirverktakalínur.';
        NextStepLanguageTxt: Label 'Send a language code from the Languages page, or leave languageCode out to use the vendor language.', Comment = 'is-IS=Sendu tungumálakóða af síðunni Tungumál, eða slepptu languageCode til að nota tungumál lánardrottins.';
        NextStepSetupTxt: Label 'Turn off Legacy Subcontracting in Manufacturing Setup, then call again.', Comment = 'is-IS=Slökktu á eldri undirverktöku í framleiðslugrunni og kallaðu svo aftur.';
        DescriptionLbl: Label 'Returns the subcontractor dispatch list of one subcontracting purchase order as a PDF in Bifröst staging.', MaxLength = 250, Comment = 'is-IS=Skilar afhendingarlista undirverktaka fyrir eina undirverktakapöntun sem PDF-skrá í Bifröst-geymslu.';
        ExpectLanguageTxt: Label 'A language code', Comment = 'is-IS=Tungumálakóði';
        ExpectNonEmptyTxt: Label 'A non-empty string', Comment = 'is-IS=Strengur sem er ekki tómur';
        ExpectOrderNoTxt: Label 'A purchase order number', Comment = 'is-IS=Númer innkaupapöntunar';
        ExpectSubcLinesTxt: Label 'A purchase order with subcontracting lines', Comment = 'is-IS=Innkaupapöntun með undirverktakalínum';
        ExpectRenderedTxt: Label 'A rendered dispatch list', Comment = 'is-IS=Útbúinn afhendingarlisti';
        ExpectSubcOrderTxt: Label 'A subcontracting purchase order', Comment = 'is-IS=Undirverktakapöntun';
        ExpectKnownKeysTxt: Label 'One of the keys purchaseOrderNo or languageCode', Comment = 'is-IS=Einn af lyklunum purchaseOrderNo eða languageCode';
        ExpectStringTxt: Label 'A string', Comment = 'is-IS=Strengur';
        FileNameTxt: Label 'DispatchList-%1.pdf', Locked = true;
        PdfContentTypeTxt: Label 'application/pdf', Locked = true;
        StagingSourceTxt: Label 'Subcontracting.DispatchList.Get', Locked = true;

    /// <summary>Reports that the dispatch list is available.</summary>
    /// <returns>Always true.</returns>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns the purchase header table this operation reads.</summary>
    /// <returns>The table number of Purchase Header.</returns>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Purchase Header");
    end;

    /// <summary>Describes the subcontractor dispatch list.</summary>
    /// <returns>The translated description.</returns>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns search terms for the dispatch list.</summary>
    /// <returns>Comma-separated keywords.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, dispatch list, subcontractor, purchase order, pdf, print, report', Comment = 'is-IS=undirverktaka, afhendingarlisti, undirverktaki, innkaupapöntun, pdf, prenta, skýrsla';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains what the dispatch list returns.</summary>
    /// <returns>The selection description.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Renders the standard subcontractor dispatch list of one purchase order as a PDF and returns a staging id. Nothing is archived, logged or printed.', Comment = 'is-IS=Útbýr staðlaðan afhendingarlista undirverktaka fyrir eina innkaupapöntun sem PDF-skrá og skilar geymsluauðkenni. Ekkert er sett í skjalasafn, skráð eða prentað.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Describes the request envelope.</summary>
    /// <param name="Envelope">Receives the envelope description.</param>
    /// <returns>True.</returns>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('description', 'The subject is not used.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Describes the purchase order this operation reads.</summary>
    /// <param name="Target">Receives the target entries.</param>
    /// <returns>True.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.purchaseOrderNo', 'purchase order number', 'Subcontracting purchase order whose dispatch list is rendered.'));
        exit(true);
    end;

    /// <summary>Describes the request keys.</summary>
    /// <param name="Parameters">Receives the parameter list.</param>
    /// <returns>True.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('purchaseOrderNo', 'string', true, 'Number of a subcontracting purchase order (Subc. Order) with at least one line linked to a production order. At most 20 characters.'));
        Parameters.Add(ContractMgt.Parameter('languageCode', 'string', false, 'Optional language code from the Languages page. Default: the purchase order language (vendor language), else the user language. At most 10 characters.'));
        exit(true);
    end;

    /// <summary>Describes the successful response.</summary>
    /// <param name="Response">Receives the response description.</param>
    /// <returns>True.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
    begin
        Fields.Add(ResponseField('status', 'string', 'Success when the PDF is in staging.'));
        Fields.Add(ResponseField('stagingId', 'string', 'Foundation staging id of the PDF. It belongs to the calling user and company.'));
        Fields.Add(ResponseField('fileName', 'string', 'File name of the PDF, DispatchList-<order no>.pdf.'));
        Fields.Add(ResponseField('contentType', 'string', 'Always application/pdf.'));
        Fields.Add(ResponseField('sizeBytes', 'integer', 'Size of the PDF in bytes.'));
        Fields.Add(ResponseField('purchaseOrderNo', 'string', 'Purchase order that was rendered.'));
        Fields.Add(ResponseField('languageCode', 'string', 'Language code the caller sent, or empty when the order language was used.'));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Lists the refusals.</summary>
    /// <param name="Errors">Receives the error entries.</param>
    /// <returns>True.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'purchaseOrderNo is missing or empty.', 'Send purchaseOrderNo.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, 'The request contains a key this type does not accept.', 'Remove the key.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key is not text or is longer than Business Central allows.', 'Send valid values.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The purchase order or the language does not exist.', 'Check the order number and the language code.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The order is not a subcontracting order, has no subcontracting lines, or the report rendered nothing.', 'Choose a subcontracting purchase order with subcontracting lines.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read purchase orders.', 'Ask an administrator for a permission set that reads purchase orders.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central refused to render the report.', 'Fix the condition Business Central named. Nothing was stored.'));
        exit(true);
    end;

    /// <summary>Describes the read effect and the one staging row.</summary>
    /// <param name="Effect">Receives the effect description.</param>
    /// <returns>True.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('changes', 'Creates one Foundation staging row with the PDF, owned by the calling user and company. Nothing else changes: the No. Printed counter is kept, the order is not archived, no interaction is logged and nothing is printed or e-mailed.');
        Effect.Add('idempotent', false);
        Effect.Add('idempotentNote', 'Every call creates a new staging row with a new stagingId. Business data is never changed.');
        Effect.Add('permissionSet', 'BIFROST Subc ori');
        exit(true);
    end;

    /// <summary>Declares no additional metering.</summary>
    /// <param name="Metering">Not used.</param>
    /// <returns>False.</returns>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Declares no related message types.</summary>
    /// <param name="Related">Not used.</param>
    /// <returns>False.</returns>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Describes the dispatch list in the subcontracting workflow.</summary>
    /// <param name="Workflow">Receives the workflow steps.</param>
    /// <returns>True.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Steps: JsonArray;
        WorkflowStep: JsonObject;
    begin
        WorkflowStep.Add('messageType', 'Subcontracting.DispatchList.Get');
        WorkflowStep.Add('purpose', 'Render the dispatch list PDF to send to the subcontractor with the material.');
        Steps.Add(WorkflowStep);
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Provides a representative request and response.</summary>
    /// <param name="Examples">Receives the examples.</param>
    /// <returns>True.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        RequestData: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Example: JsonObject;
    begin
        RequestData.Add('purchaseOrderNo', '106001');
        Request.Add('type', 'Subcontracting.DispatchList.Get');
        Request.Add('data', RequestData);
        Response.Add('status', 'Success');
        Response.Add('stagingId', '6f9619ff-8b86-d011-b42d-00c04fc964ff');
        Response.Add('fileName', 'DispatchList-106001.pdf');
        Response.Add('contentType', 'application/pdf');
        Response.Add('sizeBytes', 48213);
        Response.Add('purchaseOrderNo', '106001');
        Response.Add('languageCode', '');
        Example.Add('title', 'Get the dispatch list of a subcontracting purchase order');
        Example.Add('request', Request);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Explains when to get the dispatch list.</summary>
    /// <param name="Overview">Receives the overview text.</param>
    /// <returns>True.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Returns Microsoft''s subcontractor dispatch list (report Subc. Dispatching List) for one subcontracting purchase order as a PDF. The PDF is handed back through Bifröst staging: read it with the stagingId, for example to attach it to an e-mail or store it.';
        exit(true);
    end;

    /// <summary>Documents the effect, the staging hand-off and what is not done.</summary>
    /// <param name="Notes">Receives the notes text.</param>
    /// <returns>True.</returns>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'Effect: read. The only row written is one staging row that holds the PDF for the calling user and company. The report runs without its request page; archiving and interaction logging are forced off and the No. Printed counter is not raised, so no business data changes. Nothing is printed or e-mailed. The layout and fields are Microsoft''s. languageCode overrides the order language for this call only. The Work Center Card variant (several orders) is not covered.';
        exit(true);
    end;

    /// <summary>Returns the inbound message direction.</summary>
    /// <returns>Inbound.</returns>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformGet(Rec);
    end;

    /// <summary>Executes this message type through Bifrost Foundation.</summary>
    /// <param name="Argument">The message argument and response record.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        BusinessCentralNextStepTxt: Label 'Correct the standard Business Central error before retrying.', Comment = 'is-IS=Leiðréttu stöðluðu Business Central villuna áður en þú reynir aftur.';
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        Argument.SetErrorContext('', '', BusinessCentralNextStepTxt);
        if Argument."Omit Commit" then
            PerformGet(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub Disp List Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    local procedure PerformGet(var Argument: Record "Message Argument ori")
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        LanguageRec: Record Language;
        TempBlob: Codeunit "Temp Blob";
        BlobStaging: Codeunit "Blob Staging ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        InStr: InStream;
        OrderNo: Code[20];
        LanguageCode: Code[10];
        ValueText: Text;
        FileName: Text;
        StagingId: Guid;
    begin
        RequestJson := Argument.GetRequestJson();
        if not RejectUnknownKeys(Argument, RequestJson) then
            exit;
        if not ReadCode(RequestJson, 'purchaseOrderNo', Argument, MaxStrLen(OrderNo), true, ValueText) then
            exit;
        OrderNo := CopyStr(ValueText, 1, MaxStrLen(OrderNo));
        if not ReadCode(RequestJson, 'languageCode', Argument, MaxStrLen(LanguageCode), false, ValueText) then
            exit;
        LanguageCode := CopyStr(ValueText, 1, MaxStrLen(LanguageCode));

        if not (PurchaseHeader.ReadPermission() and PurchaseLine.ReadPermission()) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(NoPermissionErr, UserId()), '', '', PermissionExpectedTxt, NextStepPermissionTxt);
            exit;
        end;

        if LanguageCode <> '' then begin
            LanguageRec.SetLoadFields(Code);
            if not LanguageRec.Get(LanguageCode) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(LanguageMissingErr, LanguageCode), 'languageCode', LanguageCode, ExpectLanguageTxt, NextStepLanguageTxt);
                exit;
            end;
        end;

        PurchaseHeader.SetLoadFields("Document Type", "No.", "Subc. Order");
        if not PurchaseHeader.Get(PurchaseHeader."Document Type"::Order, OrderNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(OrderMissingErr, OrderNo), 'purchaseOrderNo', OrderNo, ExpectOrderNoTxt, NextStepOrderTxt);
            exit;
        end;
        PurchaseHeader.CalcFields("Subc. Order");
        if not PurchaseHeader."Subc. Order" then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NotSubcontractingErr, OrderNo), 'purchaseOrderNo', OrderNo, ExpectSubcOrderTxt, NextStepOrderTxt);
            exit;
        end;
        PurchaseLine.SetRange("Document Type", PurchaseHeader."Document Type");
        PurchaseLine.SetRange("Document No.", PurchaseHeader."No.");
        PurchaseLine.SetFilter("Prod. Order No.", '<>%1', '');
        if PurchaseLine.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoSubcLinesErr, OrderNo), 'purchaseOrderNo', OrderNo, ExpectSubcLinesTxt, NextStepOrderTxt);
            exit;
        end;

        RenderDispatchList(PurchaseHeader, LanguageCode, TempBlob);
        if TempBlob.Length() = 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NothingRenderedErr, OrderNo), 'purchaseOrderNo', OrderNo, ExpectRenderedTxt, NextStepSetupTxt);
            exit;
        end;

        FileName := StrSubstNo(FileNameTxt, OrderNo);
        TempBlob.CreateInStream(InStr);
        StagingId := BlobStaging.Create(InStr, FileName, PdfContentTypeTxt, StagingSourceTxt);

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('stagingId', Format(StagingId, 0, 4));
        ResponseJson.Add('fileName', FileName);
        ResponseJson.Add('contentType', PdfContentTypeTxt);
        ResponseJson.Add('sizeBytes', TempBlob.Length());
        ResponseJson.Add('purchaseOrderNo', OrderNo);
        ResponseJson.Add('languageCode', LanguageCode);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure RenderDispatchList(PurchaseHeader: Record "Purchase Header"; LanguageCode: Code[10]; var TempBlob: Codeunit "Temp Blob")
    var
        ReportHeader: Record "Purchase Header";
        SubDispListGuard: Codeunit "Sub Disp List Guard ori";
        LanguageMgt: Codeunit Language;
        RecRef: RecordRef;
        OutStr: OutStream;
    begin
        ReportHeader.SetRange("Document Type", PurchaseHeader."Document Type");
        ReportHeader.SetRange("No.", PurchaseHeader."No.");
        RecRef.GetTable(ReportHeader);
        if LanguageCode <> '' then
            LanguageMgt.SetOverrideLanguageId(LanguageMgt.GetLanguageId(LanguageCode), false);
        BindSubscription(SubDispListGuard);
        TempBlob.CreateOutStream(OutStr);
        Report.SaveAs(Report::"Subc. Dispatching List", '', ReportFormat::Pdf, OutStr, RecRef);
        UnbindSubscription(SubDispListGuard);
        if LanguageCode <> '' then
            LanguageMgt.SetOverrideLanguageId(0, false);
    end;

    local procedure ResponseField(Name: Text; FieldType: Text; Description: Text) Field: JsonObject
    begin
        Field.Add('name', Name);
        Field.Add('type', FieldType);
        Field.Add('description', Description);
    end;

    local procedure RejectUnknownKeys(var Argument: Record "Message Argument ori"; RequestJson: JsonObject): Boolean
    var
        Keys: List of [Text];
        KeyName: Text;
    begin
        Keys := RequestJson.Keys();
        foreach KeyName in Keys do
            if (KeyName <> 'purchaseOrderNo') and (KeyName <> 'languageCode') then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, StrSubstNo(UnknownKeyErr, KeyName), KeyName, '', ExpectKnownKeysTxt, NextStepUnknownTxt);
                exit(false);
            end;
        exit(true);
    end;

    local procedure ReadCode(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; MaxLength: Integer; Required: Boolean; var Result: Text): Boolean
    var
        Token: JsonToken;
        Value: Text;
    begin
        Result := '';
        if RequestJson.Get(KeyName, Token) then
            if not Token.IsValue() then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectStringTxt, NextStepCorrectTxt);
                exit(false);
            end;
        if not RequestJson.Get(KeyName, Token) or Token.AsValue().IsNull() then begin
            if Required then
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', ExpectNonEmptyTxt, NextStepProvideTxt);
            exit(not Required);
        end;
        Value := Token.AsValue().AsText();
        if (Value = '') and Required then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', ExpectNonEmptyTxt, NextStepProvideTxt);
            exit(false);
        end;
        if StrLen(Value) > MaxLength then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TooLongErr, KeyName, MaxLength), KeyName, CopyStr(Value, 1, 80), StrSubstNo(AtMostTxt, MaxLength), NextStepCorrectTxt);
            exit(false);
        end;
        Result := Value;
        exit(true);
    end;
}
