namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Requisition;
using Microsoft.CRM.Interaction;
using Microsoft.CRM.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Subcontracting;
using Microsoft.Purchases.Archive;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Setup;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.Globalization;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.DispatchList.Get through the Foundation dispatcher on self-created data.
/// </summary>
codeunit 97320 "Sub Disp List Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        Initialized: Boolean;
        LastResponseText: Text;

    /// <summary>A subcontracting order renders a PDF into staging and changes no business data.</summary>
    [Test]
    procedure DispatchList_HappyPath_PdfInStagingNoBusinessChange()
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseHeaderArchive: Record "Purchase Header Archive";
        InteractionLogEntry: Record "Interaction Log Entry";
        Response: JsonObject;
        ArchivesBefore: Integer;
        LogsBefore: Integer;
        PrintedBefore: Integer;
        ModifiedBefore: DateTime;
    begin
        // [GIVEN] A subcontracting purchase order with a subcontracting line, archiving and interaction logging switched on.
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, true, true);
        PrintedBefore := PurchaseHeader."No. Printed";
        ModifiedBefore := PurchaseHeader.SystemModifiedAt;
        ArchivesBefore := PurchaseHeaderArchive.Count();
        LogsBefore := InteractionLogEntry.Count();
        // [WHEN] The dispatch list is requested.
        Response := RunJson(OrderRequest(PurchaseHeader."No."));
        // [THEN] The response names a staging row that holds a PDF, and nothing else changed.
        Assert.AreEqual('Success', ValueOf(Response, 'status'), 'The request should succeed: ' + LastResponseText);
        Assert.AreEqual('application/pdf', ValueOf(Response, 'contentType'), 'The content type should be PDF.');
        Assert.AreEqual(StrSubstNo('DispatchList-%1.pdf', PurchaseHeader."No."), ValueOf(Response, 'fileName'), 'Unexpected file name.');
        AssertStagedPdf(Response);
        PurchaseHeader.Get(PurchaseHeader."Document Type", PurchaseHeader."No.");
        Assert.AreEqual(PrintedBefore, PurchaseHeader."No. Printed", 'No. Printed must not change.');
        Assert.AreEqual(ModifiedBefore, PurchaseHeader.SystemModifiedAt, 'The purchase order must not be modified.');
        Assert.AreEqual(ArchivesBefore, PurchaseHeaderArchive.Count(), 'The order must not be archived.');
        Assert.AreEqual(LogsBefore, InteractionLogEntry.Count(), 'No interaction may be logged.');
    end;

    /// <summary>A second call creates a second staging row.</summary>
    [Test]
    procedure DispatchList_SecondCall_SecondStagingRow()
    var
        PurchaseHeader: Record "Purchase Header";
        First: JsonObject;
        Second: JsonObject;
    begin
        // [GIVEN] A subcontracting purchase order.
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, true, false);
        // [WHEN] The dispatch list is requested twice.
        First := RunJson(OrderRequest(PurchaseHeader."No."));
        Second := RunJson(OrderRequest(PurchaseHeader."No."));
        // [THEN] Each call has its own staging row.
        Assert.AreNotEqual(ValueOf(First, 'stagingId'), ValueOf(Second, 'stagingId'), 'Each call should create a new staging row.');
        AssertStagedPdf(First);
        AssertStagedPdf(Second);
    end;

    /// <summary>An unknown order is refused with RecordNotFound.</summary>
    [Test]
    procedure DispatchList_UnknownOrder_NotFound()
    var
        ResponseText: Text;
    begin
        // [GIVEN] An order number that does not exist.
        Initialize();
        // [WHEN] The dispatch list is requested.
        ResponseText := RunText(OrderRequest('SUBTSTNONE'));
        // [THEN] The call is refused.
        AssertRefused(ResponseText, 'RecordNotFound');
    end;

    /// <summary>A purchase order that is not a subcontracting order is refused.</summary>
    [Test]
    procedure DispatchList_NotSubcontractingOrder_PreconditionFailed()
    var
        PurchaseHeader: Record "Purchase Header";
    begin
        // [GIVEN] A purchase order with a production-order line but without Subc. Order.
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, false, false);
        // [WHEN] / [THEN] The call is refused with PreconditionFailed.
        AssertRefused(RunText(OrderRequest(PurchaseHeader."No.")), 'PreconditionFailed');
    end;

    /// <summary>A subcontracting order without subcontracting lines is refused.</summary>
    [Test]
    procedure DispatchList_NoSubcontractingLines_PreconditionFailed()
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
    begin
        // [GIVEN] A subcontracting order whose line is not linked to a production order.
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, true, false);
        PurchaseLine.SetRange("Document Type", PurchaseHeader."Document Type");
        PurchaseLine.SetRange("Document No.", PurchaseHeader."No.");
        PurchaseLine.ModifyAll("Prod. Order No.", '');
        // [WHEN] / [THEN] The call is refused with PreconditionFailed.
        AssertRefused(RunText(OrderRequest(PurchaseHeader."No.")), 'PreconditionFailed');
    end;

    /// <summary>Missing, unknown and malformed keys are refused.</summary>
    [Test]
    procedure DispatchList_InvalidRequests_Refused()
    begin
        // [GIVEN] No data is needed.
        Initialize();
        // [WHEN] / [THEN] Each malformed request is refused with its code.
        AssertRefused(RunText('{}'), 'MissingParameter');
        AssertRefused(RunText('{"purchaseOrderNo":""}'), 'MissingParameter');
        AssertRefused(RunText('{"purchaseOrderNo":"1","archive":true}'), 'UnknownParameter');
        AssertRefused(RunText('{"purchaseOrderNo":"123456789012345678901"}'), 'InvalidParameterFormat');
        AssertRefused(RunText('{"purchaseOrderNo":{"no":"1"}}'), 'InvalidParameterFormat');
        AssertRefused(RunText('{"purchaseOrderNo":"1","languageCode":"ABCDEFGHIJK"}'), 'InvalidParameterFormat');
    end;

    /// <summary>languageCode is checked, echoed and used only for this call.</summary>
    [Test]
    procedure DispatchList_LanguageCode_Respected()
    var
        PurchaseHeader: Record "Purchase Header";
        LanguageRec: Record Language;
        LanguageMgt: Codeunit Language;
        OriginalGlobalLanguage: Integer;
        OriginalDefaultLanguage: Integer;
        Response: JsonObject;
    begin
        // Issue #52, AC1/AC3 | Time: independent of Today()/WorkDate() | Risk: session and default languages may differ.
        // [GIVEN] A subcontracting order and a language other than the session language.
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, true, false);
        LanguageRec.SetFilter("Windows Language ID", '<>0&<>%1', GlobalLanguage());
        Assert.IsTrue(LanguageRec.FindFirst(), 'A second language is needed.');
        OriginalGlobalLanguage := GlobalLanguage();
        OriginalDefaultLanguage := LanguageMgt.GetLanguageIdOrDefault('');
        // [WHEN] An unknown language is sent, then a known one.
        AssertRefused(RunText(StrSubstNo('{"purchaseOrderNo":"%1","languageCode":"ZZZZZZ"}', PurchaseHeader."No.")), 'RecordNotFound');
        Response := RunJson(StrSubstNo('{"purchaseOrderNo":"%1","languageCode":"%2"}', PurchaseHeader."No.", LanguageRec.Code));
        // [THEN] The known language renders, is echoed, and the override ends with the call.
        Assert.AreEqual('Success', ValueOf(Response, 'status'), 'The request should succeed: ' + LastResponseText);
        Assert.AreEqual(LanguageRec.Code, ValueOf(Response, 'languageCode'), 'languageCode should be echoed.');
        AssertStagedPdf(Response);
        Assert.AreEqual(OriginalGlobalLanguage, GlobalLanguage(), 'The session language override must not outlive the call.');
        Assert.AreEqual(OriginalDefaultLanguage, LanguageMgt.GetLanguageIdOrDefault(''), 'The default language override must not outlive the call.');
    end;

    /// <summary>A user who cannot read purchase orders is refused and nothing is staged.</summary>
    [Test]
    procedure DispatchList_NoPurchaseRead_PermissionDenied()
    var
        PurchaseHeader: Record "Purchase Header";
        ResponseText: Text;
    begin
        // [GIVEN] A subcontracting order and a user with only the Bifröst read role (no purchase order read).
        Initialize();
        CreateSubcontractingOrder(PurchaseHeader, true, false);
        Commit();
        LibraryLowerPermissions.SetExactPermissionSet('BIFROST Read ori');
        // [WHEN] The dispatch list is requested.
        ResponseText := RunText(OrderRequest(PurchaseHeader."No."));
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The call is refused with PermissionDenied and nothing is staged.
        AssertRefused(ResponseText, 'PermissionDenied');
    end;

    /// <summary>Issue 70: removing an unknown key advances validation without business writes in both languages.</summary>
    [Test]
    procedure DispatchList_UnknownKey_RecoveryBilingual()
    var
        OriginalLanguage: Integer;
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        OriginalLanguage := GlobalLanguage();
        CheckUnknownKeyRecovery(1033);
        CheckUnknownKeyRecovery(1039);
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>Issue 70: missing and malformed text keys have distinct recovery guidance in both languages.</summary>
    [Test]
    procedure DispatchList_TextRecovery_Bilingual()
    var
        OriginalLanguage: Integer;
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        OriginalLanguage := GlobalLanguage();
        CheckTextRecovery(1033);
        CheckTextRecovery(1039);
        GlobalLanguage(OriginalLanguage);
    end;

    local procedure CheckUnknownKeyRecovery(LanguageId: Integer)
    var
        Request: JsonObject;
        UnknownNextStep: Text;
        RecordNextStep: Text;
        ExpectedKeys: Text;
    begin
        GlobalLanguage(LanguageId);
        UnknownNextStep := 'Remove this key or consult Help.Implementation.Get for the declared parameters.';
        RecordNextStep := 'Send the number of a subcontracting purchase order that has subcontracting lines.';
        ExpectedKeys := 'One of the keys purchaseOrderNo or languageCode';
        if LanguageId = 1039 then begin
            UnknownNextStep := 'Fjarlægðu þennan lykil eða skoðaðu Help.Implementation.Get til að sjá skilgreind viðföng.';
            RecordNextStep := 'Sendu númer undirverktakapöntunar sem hefur undirverktakalínur.';
            ExpectedKeys := 'Einn af lyklunum purchaseOrderNo eða languageCode';
        end;
        Request.ReadFrom('{"purchaseOrderNo":"X70NONE"}');
        Request.Add('m12UnknownKey', true);
        AssertRecovery(Format(Request), 'UnknownParameter', 'm12UnknownKey', UnknownNextStep, ExpectedKeys);
        Request.Remove('m12UnknownKey');
        AssertRecovery(Format(Request), 'RecordNotFound', 'purchaseOrderNo', RecordNextStep, '');
        Request.Replace('purchaseOrderNo', 'X123456789012345678X');
        AssertRecovery(Format(Request), 'RecordNotFound', 'purchaseOrderNo', RecordNextStep, '');
    end;

    local procedure CheckTextRecovery(LanguageId: Integer)
    var
        MissingNextStep: Text;
        CorrectNextStep: Text;
    begin
        GlobalLanguage(LanguageId);
        MissingNextStep := 'Send the key in data and call again.';
        CorrectNextStep := 'Correct the value of this key and call again.';
        if LanguageId = 1039 then begin
            MissingNextStep := 'Sendu lykilinn í data og kallaðu aftur.';
            CorrectNextStep := 'Leiðréttu gildi þessa lykils og kallaðu aftur.';
        end;
        AssertRecovery('{}', 'MissingParameter', 'purchaseOrderNo', MissingNextStep, '');
        AssertRecovery('{"purchaseOrderNo":""}', 'MissingParameter', 'purchaseOrderNo', MissingNextStep, '');
        AssertRecovery('{"purchaseOrderNo":null}', 'MissingParameter', 'purchaseOrderNo', MissingNextStep, '');
        AssertRecovery('{"purchaseOrderNo":{}}', 'InvalidParameterFormat', 'purchaseOrderNo', CorrectNextStep, '');
        AssertRecovery('{"purchaseOrderNo":[]}', 'InvalidParameterFormat', 'purchaseOrderNo', CorrectNextStep, '');
        AssertRecovery('{"purchaseOrderNo":"123456789012345678901"}', 'InvalidParameterFormat', 'purchaseOrderNo', CorrectNextStep, '');
        AssertRecovery('{"purchaseOrderNo":"X70NONE","languageCode":{}}', 'InvalidParameterFormat', 'languageCode', CorrectNextStep, '');
        AssertRecovery('{"purchaseOrderNo":"X70NONE","languageCode":"12345678901"}', 'InvalidParameterFormat', 'languageCode', CorrectNextStep, '');
    end;

    local procedure AssertRecovery(RequestText: Text; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNextStep: Text; ExpectedKeys: Text)
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        PurchaseHeaderArchive: Record "Purchase Header Archive";
        InteractionLogEntry: Record "Interaction Log Entry";
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
        CountsBefore: array[5] of Integer;
    begin
        CountsBefore[1] := PurchaseHeader.Count();
        CountsBefore[2] := PurchaseLine.Count();
        CountsBefore[3] := PurchaseHeaderArchive.Count();
        CountsBefore[4] := InteractionLogEntry.Count();
        CountsBefore[5] := RequisitionLine.Count();
        Response := RunRecovery(RequestText);
        Assert.AreEqual('Error', RecoveryTextAt(Response, 'status'), Format(Response));
        Assert.AreEqual(ExpectedCode, RecoveryTextAt(Response, 'code'), Format(Response));
        Assert.AreEqual(ExpectedParameter, RecoveryTextAt(Response, 'parameter'), Format(Response));
        Assert.AreEqual(ExpectedNextStep, RecoveryTextAt(Response, 'nextStep'), Format(Response));
        if ExpectedKeys <> '' then
            Assert.AreEqual(ExpectedKeys, RecoveryTextAt(Response, 'expected'), Format(Response));
        Assert.IsFalse(Format(Response).Contains('stagingId'), 'A refusal must not stage a file.');
        Assert.AreEqual(CountsBefore[1], PurchaseHeader.Count(), 'Purchase headers changed.');
        Assert.AreEqual(CountsBefore[2], PurchaseLine.Count(), 'Purchase lines changed.');
        Assert.AreEqual(CountsBefore[3], PurchaseHeaderArchive.Count(), 'Purchase archives changed.');
        Assert.AreEqual(CountsBefore[4], InteractionLogEntry.Count(), 'Interaction log changed.');
        Assert.AreEqual(CountsBefore[5], RequisitionLine.Count(), 'Requisition lines changed.');
    end;

    local procedure RunRecovery(RequestText: Text) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        ResponseText: Text;
        ResponseContentType: Text[100];
        ResponseTime: Duration;
        TaskId: Guid;
        MessageId: Guid;
    begin
        RequestContent.AddText(RequestText);
        // Execute uses the setup language; pass the test language through the public dispatcher explicitly.
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.DispatchList.Get", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, GlobalLanguage(), MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher returns JSON: ' + ResponseText);
    end;

    local procedure RecoveryTextAt(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(KeyName, Token), 'Missing response key: ' + KeyName);
        exit(Token.AsValue().AsText());
    end;

    local procedure Initialize()
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        if Initialized then
            exit;
        Initialized := true;
    end;

    local procedure CreateSubcontractingOrder(var PurchaseHeader: Record "Purchase Header"; SubcOrder: Boolean; ArchiveAndLog: Boolean)
    var
        Vendor: Record Vendor;
        Item: Record Item;
        PurchaseLine: Record "Purchase Line";
        PurchasesPayablesSetup: Record "Purchases & Payables Setup";
        InteractionTemplate: Record "Interaction Template";
        InteractionTemplateSetup: Record "Interaction Template Setup";
    begin
        if ArchiveAndLog then begin
            PurchasesPayablesSetup.Get();
            PurchasesPayablesSetup."Archive Orders" := true;
            PurchasesPayablesSetup.Modify();
            if not InteractionTemplate.Get('SUBTST') then begin
                InteractionTemplate.Init();
                InteractionTemplate.Code := 'SUBTST';
                InteractionTemplate.Insert();
            end;
            if not InteractionTemplateSetup.Get() then
                InteractionTemplateSetup.Insert();
            InteractionTemplateSetup."Purch. Orders" := InteractionTemplate.Code;
            InteractionTemplateSetup.Modify();
        end;
        LibraryPurchase.CreateVendor(Vendor);
        LibraryInventory.CreateItem(Item);
        LibraryPurchase.CreatePurchHeader(PurchaseHeader, PurchaseHeader."Document Type"::Order, Vendor."No.");
        LibraryPurchase.CreatePurchaseLine(PurchaseLine, PurchaseHeader, PurchaseLine.Type::Item, Item."No.", 3);
        PurchaseLine."Prod. Order No." := 'SUBTST-PO';
        if SubcOrder then
            PurchaseLine."Subc. Purchase Line Type" := PurchaseLine."Subc. Purchase Line Type"::LastOperation;
        PurchaseLine.Modify();
        PurchaseHeader.Get(PurchaseHeader."Document Type", PurchaseHeader."No.");
    end;

    local procedure OrderRequest(OrderNo: Code[20]): Text
    begin
        exit(StrSubstNo('{"purchaseOrderNo":"%1"}', OrderNo));
    end;

    local procedure AssertStagedPdf(Response: JsonObject)
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        StagingId: Guid;
        InStr: InStream;
        Marker: Text;
        Size: Integer;
    begin
        Assert.IsTrue(Evaluate(StagingId, ValueOf(Response, 'stagingId')), 'stagingId should be a GUID.');
        Assert.IsTrue(BlobStaging.Exists(StagingId), 'The staging row should belong to the caller.');
        Evaluate(Size, ValueOf(Response, 'sizeBytes'));
        Assert.IsTrue(BlobStaging.Take(StagingId, TempBlob), 'The staging row should be readable.');
        Assert.AreEqual(Size, TempBlob.Length(), 'sizeBytes should match the staged content.');
        TempBlob.CreateInStream(InStr);
        InStr.ReadText(Marker, 4);
        Assert.AreEqual('%PDF', Marker, 'The staged content should be a PDF.');
    end;

    local procedure AssertRefused(ResponseText: Text; ErrorCode: Text)
    begin
        Assert.IsTrue(ResponseText.Contains('"status":"Error"'), 'Expected an error response: ' + ResponseText);
        Assert.IsTrue(ResponseText.Contains(ErrorCode), StrSubstNo('Expected %1: %2', ErrorCode, ResponseText));
        Assert.IsFalse(ResponseText.Contains('stagingId'), 'A refusal must not stage a file: ' + ResponseText);
    end;

    local procedure RunJson(RequestText: Text) Response: JsonObject
    var
        ResponseText: Text;
    begin
        ResponseText := RunText(RequestText);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
    end;

    local procedure RunText(RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.DispatchList.Get", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
        LastResponseText := ResponseText;
    end;

    local procedure ValueOf(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
    end;
}
