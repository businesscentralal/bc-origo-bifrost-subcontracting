namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Purchases.Document;
using Microsoft.Purchases.Archive;
using Microsoft.CRM.Interaction;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Routing;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.Worksheet.ShowCard through the Foundation dispatcher on self-created data (issue #5).
/// </summary>
codeunit 97340 "Sub Wksh Card Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryPlanning: Codeunit "Library - Planning";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        Initialized: Boolean;
        TemplateName: Code[10];
        BatchName: Code[10];

    /// <summary>AC1: by systemId the line, item, work center and routing line match the records.</summary>
    [Test]
    procedure ShowCard_BySystemId_ReturnsAllSections()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] A subcontracting worksheet line created by Subcontracting.Worksheet.Calculate.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        // [WHEN] The card data is read by systemId.
        Response := RunJson(StrSubstNo('{"systemId":"%1"}', Format(RequisitionLine.SystemId, 0, 4)));
        // [THEN] All four sections match the records.
        AssertAllSections(Response, RequisitionLine, Vendor);
    end;

    /// <summary>AC1: by template, batch and line number the same sections come back.</summary>
    [Test]
    procedure ShowCard_ByTemplateBatchLine_ReturnsAllSections()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] A subcontracting worksheet line created by Subcontracting.Worksheet.Calculate.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        // [WHEN] The card data is read by template, batch and line number.
        Response := RunJson(LineRequest(RequisitionLine, ''));
        // [THEN] All four sections match the records.
        AssertAllSections(Response, RequisitionLine, Vendor);
    end;

    /// <summary>AC2: include limits the sections in the response.</summary>
    [Test]
    procedure ShowCard_Include_LimitsSections()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] A calculated subcontracting worksheet line.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        // [WHEN] Only the work center section is requested.
        Response := RunJson(LineRequest(RequisitionLine, ',"include":["workCenter"]'));
        // [THEN] The line and the work center come back, item and routing line are left out.
        Assert.AreEqual('Success', TextAt(Response, 'status'), Format(Response));
        Assert.IsTrue(Response.Contains('line'), 'line is always returned.');
        Assert.IsTrue(Response.Contains('workCenter'), 'workCenter was requested.');
        Assert.IsFalse(Response.Contains('item'), 'item was not requested.');
        Assert.IsFalse(Response.Contains('routingLine'), 'routingLine was not requested.');
    end;

    /// <summary>AC2: a line without a production order returns routingLine null.</summary>
    [Test]
    procedure ShowCard_NoProdOrder_RoutingLineNull()
    var
        Item: Record Item;
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] A subcontracting worksheet line for an item without a production order.
        Initialize();
        LibraryInventory.CreateItem(Item);
        InsertLine(RequisitionLine, TemplateName, BatchName, Item."No.");
        // [WHEN] The card data is read.
        Response := RunJson(LineRequest(RequisitionLine, ''));
        // [THEN] The item comes back and the routing line and work center are null.
        Assert.AreEqual('Success', TextAt(Response, 'status'), Format(Response));
        Assert.AreEqual(Item."No.", TextAt(Response, 'item.no'), 'The item section should name the item.');
        Assert.IsTrue(Response.SelectToken('routingLine', Token), 'routingLine is returned.');
        Assert.IsTrue(Token.AsValue().IsNull(), 'routingLine is null without a production order.');
        Assert.IsTrue(Response.SelectToken('workCenter', Token), 'workCenter is returned.');
        Assert.IsTrue(Token.AsValue().IsNull(), 'workCenter is null without a work center.');
    end;

    /// <summary>AC3: both selectors are refused with InvalidParameter.</summary>
    [Test]
    procedure ShowCard_BothSelectors_InvalidParameter()
    var
        Response: JsonObject;
    begin
        Initialize();
        Response := RunJson(StrSubstNo('{"systemId":"%1","worksheetTemplateName":"%2","journalBatchName":"%3","lineNo":10000}', Format(CreateGuid(), 0, 4), TemplateName, BatchName));
        AssertRefused(Response, 'InvalidParameter');
    end;

    /// <summary>AC3: no selector is refused with MissingParameter.</summary>
    [Test]
    procedure ShowCard_NoSelector_MissingParameter()
    var
        Response: JsonObject;
    begin
        Initialize();
        Response := RunJson('{"include":["item"]}');
        AssertRefused(Response, 'MissingParameter');
    end;

    /// <summary>AC3: an unknown line is refused with RecordNotFound.</summary>
    [Test]
    procedure ShowCard_UnknownLine_RecordNotFound()
    var
        Response: JsonObject;
    begin
        Initialize();
        Response := RunJson(StrSubstNo('{"systemId":"%1"}', Format(CreateGuid(), 0, 4)));
        AssertRefused(Response, 'RecordNotFound');
    end;

    /// <summary>AC3: a line of a non-subcontracting worksheet template is refused with InvalidParameter.</summary>
    [Test]
    procedure ShowCard_NonSubcontractingTemplate_InvalidParameter()
    var
        Item: Record Item;
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
    begin
        // [GIVEN] A line in a requisition (not subcontracting) worksheet.
        Initialize();
        ReqWkshTemplate.Init();
        ReqWkshTemplate.Name := 'REQCRDTST';
        ReqWkshTemplate.Type := ReqWkshTemplate.Type::"Req.";
        if not ReqWkshTemplate.Insert() then
            ReqWkshTemplate.Modify();
        LibraryPlanning.CreateRequisitionWkshName(RequisitionWkshName, ReqWkshTemplate.Name);
        LibraryInventory.CreateItem(Item);
        InsertLine(RequisitionLine, ReqWkshTemplate.Name, RequisitionWkshName.Name, Item."No.");
        // [WHEN] The card data is read.
        Response := RunJson(LineRequest(RequisitionLine, ''));
        // [THEN] The call is refused.
        AssertRefused(Response, 'InvalidParameter');
    end;

    /// <summary>Invalid input: an unknown include section is refused.</summary>
    [Test]
    procedure ShowCard_UnknownSection_InvalidParameter()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        Response := RunJson(LineRequest(RequisitionLine, ',"include":["vendor"]'));
        AssertRefused(Response, 'InvalidParameter');
    end;

    /// <summary>AC4: without Item read the item section is null with a warning and the rest is returned.</summary>
    [Test]
    procedure ShowCard_NoItemRead_ItemNullWithWarning()
    var
        Item: Record Item;
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
        Token: JsonToken;
        RequestText: Text;
        CouldReadItem: Boolean;
    begin
        // [GIVEN] A calculated line and a user who reads worksheet lines, work centers and routing lines, but not items.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        RequestText := LineRequest(RequisitionLine, '');
        Commit();
        LibraryLowerPermissions.SetExactPermissionSet('BIFROST Read ori');
        LibraryLowerPermissions.AddPermissionSet('Sub Card Tst ori');
        CouldReadItem := Item.ReadPermission();
        // [WHEN] The card data is read.
        Response := RunJson(RequestText);
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The item is null with a warning and the line, work center and routing line come back.
        Assert.IsFalse(CouldReadItem, 'The lowered user must not read items.');
        Assert.AreEqual('Success', TextAt(Response, 'status'), Format(Response));
        Assert.IsTrue(Response.SelectToken('item', Token), 'item is returned.');
        Assert.IsTrue(Token.AsValue().IsNull(), 'item is null without Item read.');
        Assert.IsTrue(Response.SelectToken('warnings', Token), 'A warning is expected: ' + Format(Response));
        Assert.IsTrue(Format(Token).Contains('PermissionDenied'), 'The warning names the missing permission: ' + Format(Token));
        Assert.AreEqual(RequisitionLine."Work Center No.", TextAt(Response, 'workCenter.no'), 'The work center is still returned.');
        Assert.AreEqual(RequisitionLine."Operation No.", TextAt(Response, 'routingLine.operationNo'), 'The routing line is still returned.');
    end;

    /// <summary>AC4: without Requisition Line read the call is refused with PermissionDenied.</summary>
    [Test]
    procedure ShowCard_NoRequisitionRead_PermissionDenied()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
        RequestText: Text;
        CouldReadLines: Boolean;
    begin
        // [GIVEN] A calculated line and a user with only the Bifröst read role.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        RequestText := LineRequest(RequisitionLine, '');
        Commit();
        LibraryLowerPermissions.SetExactPermissionSet('BIFROST Read ori');
        CouldReadLines := RequisitionLine.ReadPermission();
        // [WHEN] The card data is read.
        Response := RunJson(RequestText);
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The call is refused with PermissionDenied.
        Assert.IsFalse(CouldReadLines, 'The lowered user must not read requisition lines.');
        AssertRefused(Response, 'PermissionDenied');
    end;

    /// <summary>AC4: the read changes no record.</summary>
    [Test]
    procedure ShowCard_Read_ModifiesNothing()
    var
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Item: Record Item;
        WorkCenter: Record "Work Center";
        Response: JsonObject;
        LineVersion: BigInteger;
        ItemVersion: BigInteger;
        WorkCenterVersion: BigInteger;
    begin
        // [GIVEN] A calculated line and the row versions of the line, its item and its work center.
        Initialize();
        CreateCalculatedLine(RequisitionLine, Vendor);
        Item.Get(RequisitionLine."No.");
        WorkCenter.Get(RequisitionLine."Work Center No.");
        LineVersion := RequisitionLine.SystemRowVersion;
        ItemVersion := Item.SystemRowVersion;
        WorkCenterVersion := WorkCenter.SystemRowVersion;
        // [WHEN] The card data is read.
        Response := RunJson(LineRequest(RequisitionLine, ''));
        // [THEN] The call succeeds and no row version changed.
        Assert.AreEqual('Success', TextAt(Response, 'status'), Format(Response));
        RequisitionLine.Get(RequisitionLine."Worksheet Template Name", RequisitionLine."Journal Batch Name", RequisitionLine."Line No.");
        Item.Get(Item."No.");
        WorkCenter.Get(WorkCenter."No.");
        Assert.AreEqual(LineVersion, RequisitionLine.SystemRowVersion, 'The worksheet line must not be modified.');
        Assert.AreEqual(ItemVersion, Item.SystemRowVersion, 'The item must not be modified.');
        Assert.AreEqual(WorkCenterVersion, WorkCenter.SystemRowVersion, 'The work center must not be modified.');
    end;

    /// <summary>AC5: the help of the type builds through the dispatcher, including the related and workflow chapters.</summary>
    [Test]
    procedure ShowCard_Help_Builds()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        ResponseText: Text;
    begin
        // [WHEN] The help of Subcontracting.Worksheet.ShowCard is requested.
        Initialize();
        RequestContent.AddText('{}');
        Dispatcher.Execute(Enum::"Message Type ori"::"Help.Implementation.Get", Enum::"Message Version ori"::"1.0", 'Subcontracting.Worksheet.ShowCard', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, ResponseContent.Length());
        // [THEN] The help is returned without an error and names the related worksheet types.
        Assert.IsFalse(ResponseText.Contains('"status":"Error"'), ResponseText);
        Assert.IsTrue(ResponseText.Contains('Subcontracting.Worksheet.CarryOut'), 'The related chapter names CarryOut: ' + CopyStr(ResponseText, 1, 500));
    end;

    local procedure AssertAllSections(Response: JsonObject; RequisitionLine: Record "Requisition Line"; Vendor: Record Vendor)
    var
        WorkCenter: Record "Work Center";
        ProdOrderRoutingLine: Record "Prod. Order Routing Line";
    begin
        Assert.AreEqual('Success', TextAt(Response, 'status'), Format(Response));
        Assert.AreEqual(Format(RequisitionLine.SystemId, 0, 4), TextAt(Response, 'line.systemId'), 'line.systemId');
        Assert.AreEqual(RequisitionLine."No.", TextAt(Response, 'line.no'), 'line.no');
        Assert.AreEqual(RequisitionLine."Prod. Order No.", TextAt(Response, 'line.prodOrderNo'), 'line.prodOrderNo');
        Assert.AreEqual(Vendor."No.", TextAt(Response, 'line.vendorNo'), 'line.vendorNo');
        Assert.AreEqual(RequisitionLine."No.", TextAt(Response, 'item.no'), 'item.no');
        Assert.AreEqual('Prod. Order', TextAt(Response, 'item.replenishmentSystem'), 'item.replenishmentSystem');
        WorkCenter.Get(RequisitionLine."Work Center No.");
        Assert.AreEqual(WorkCenter."No.", TextAt(Response, 'workCenter.no'), 'workCenter.no');
        Assert.AreEqual(WorkCenter.Name, TextAt(Response, 'workCenter.name'), 'workCenter.name');
        Assert.AreEqual(Vendor."No.", TextAt(Response, 'workCenter.subcontractorNo'), 'workCenter.subcontractorNo');
        ProdOrderRoutingLine.SetRange(Status, ProdOrderRoutingLine.Status::Released);
        ProdOrderRoutingLine.SetRange("Prod. Order No.", RequisitionLine."Prod. Order No.");
        ProdOrderRoutingLine.SetRange("Operation No.", RequisitionLine."Operation No.");
        ProdOrderRoutingLine.FindFirst();
        Assert.AreEqual(ProdOrderRoutingLine."Operation No.", TextAt(Response, 'routingLine.operationNo'), 'routingLine.operationNo');
        Assert.AreEqual(ProdOrderRoutingLine."No.", TextAt(Response, 'routingLine.no'), 'routingLine.no');
        Assert.AreEqual(Format(ProdOrderRoutingLine."Starting Date", 0, 9), TextAt(Response, 'routingLine.startingDate'), 'routingLine.startingDate');
    end;

    local procedure AssertRefused(Response: JsonObject; ExpectedCode: Text)
    begin
        Assert.AreEqual('Error', TextAt(Response, 'status'), Format(Response));
        Assert.IsTrue(Format(Response).Contains(ExpectedCode), 'Expected ' + ExpectedCode + ': ' + Format(Response));
        Assert.IsTrue(Format(Response).Contains('nextStep'), 'Each refusal carries a nextStep: ' + Format(Response));
    end;

    local procedure LineRequest(RequisitionLine: Record "Requisition Line"; Extra: Text): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":%3%4}', RequisitionLine."Worksheet Template Name", RequisitionLine."Journal Batch Name", Format(RequisitionLine."Line No.", 0, 9), Extra));
    end;

    /// <summary>Issue 70: removing an unknown key advances validation without business writes in both languages.</summary>
    [Test]
    procedure ShowCard_UnknownKey_RecoveryBilingual()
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
    procedure ShowCard_TextRecovery_Bilingual()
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
        RecordNextStep := 'Read the subcontracting worksheet lines with Data.Records.Get on Requisition Line and send an existing line.';
        ExpectedKeys := 'One of the keys systemId, worksheetTemplateName, journalBatchName, lineNo or include';
        if LanguageId = 1039 then begin
            UnknownNextStep := 'Fjarlægðu þennan lykil eða skoðaðu Help.Implementation.Get til að sjá skilgreind viðföng.';
            RecordNextStep := 'Lestu línur undirverktakavinnublaðsins með Data.Records.Get á Requisition Line og sendu línu sem er til.';
            ExpectedKeys := 'Einn af lyklunum systemId, worksheetTemplateName, journalBatchName, lineNo eða include';
        end;
        Request.ReadFrom('{"worksheetTemplateName":"X70NONE","journalBatchName":"X70NONE","lineNo":10000,"include":["item","workCenter"]}');
        Request.Add('m12UnknownKey', true);
        AssertRecovery(Format(Request), 'UnknownParameter', 'm12UnknownKey', UnknownNextStep, ExpectedKeys);
        Request.Remove('m12UnknownKey');
        AssertRecovery(Format(Request), 'RecordNotFound', 'lineNo', RecordNextStep, '');
        Request.Replace('worksheetTemplateName', 'X12345678X');
        Request.Replace('journalBatchName', 'X12345678X');
        AssertRecovery(Format(Request), 'RecordNotFound', 'lineNo', RecordNextStep, '');
    end;

    local procedure CheckTextRecovery(LanguageId: Integer)
    var
        MissingNextStep: Text;
        CorrectNextStep: Text;
    begin
        GlobalLanguage(LanguageId);
        MissingNextStep := 'Send systemId alone, or worksheetTemplateName, journalBatchName and lineNo together.';
        CorrectNextStep := 'Correct the value of this key and call again.';
        if LanguageId = 1039 then begin
            MissingNextStep := 'Sendu systemId eitt sér, eða worksheetTemplateName, journalBatchName og lineNo saman.';
            CorrectNextStep := 'Leiðréttu gildi þessa lykils og kallaðu aftur.';
        end;
        AssertRecovery('{"worksheetTemplateName":"X70NONE","lineNo":10000}', 'MissingParameter', 'journalBatchName', MissingNextStep, '');
        AssertRecovery('{"worksheetTemplateName":"","journalBatchName":"X70NONE","lineNo":10000}', 'MissingParameter', 'worksheetTemplateName', MissingNextStep, '');
        AssertRecovery('{"worksheetTemplateName":null,"journalBatchName":"X70NONE","lineNo":10000}', 'MissingParameter', 'worksheetTemplateName', MissingNextStep, '');
        AssertRecovery('{"worksheetTemplateName":{},"journalBatchName":"X70NONE","lineNo":10000}', 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep, '');
        AssertRecovery('{"worksheetTemplateName":[],"journalBatchName":"X70NONE","lineNo":10000}', 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep, '');
        AssertRecovery('{"worksheetTemplateName":"12345678901","journalBatchName":"X70NONE","lineNo":10000}', 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep, '');
        AssertRecovery('{"worksheetTemplateName":"X70NONE","journalBatchName":{},"lineNo":10000}', 'InvalidParameterFormat', 'journalBatchName', CorrectNextStep, '');
        AssertRecovery('{"worksheetTemplateName":"X70NONE","journalBatchName":"12345678901","lineNo":10000}', 'InvalidParameterFormat', 'journalBatchName', CorrectNextStep, '');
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
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.Worksheet.ShowCard", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, GlobalLanguage(), MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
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
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        if Initialized then
            exit;
        TemplateName := 'SUBCRDTST';
        ReqWkshTemplate.Init();
        ReqWkshTemplate.Name := TemplateName;
        ReqWkshTemplate.Type := ReqWkshTemplate.Type::Subcontracting;
        ReqWkshTemplate."Page ID" := Page::"Req. Worksheet";
        if not ReqWkshTemplate.Insert() then
            ReqWkshTemplate.Modify();
        if not RequisitionWkshName.Get(TemplateName, TemplateName) then
            LibraryPlanning.CreateRequisitionWkshName(RequisitionWkshName, ReqWkshTemplate.Name);
        BatchName := RequisitionWkshName.Name;
        Initialized := true;
    end;

    local procedure CreateCalculatedLine(var RequisitionLine: Record "Requisition Line"; var Vendor: Record Vendor)
    var
        Item: Record Item;
        WorkCenter: Record "Work Center";
        RoutingHeader: Record "Routing Header";
        ProductionOrder: Record "Production Order";
        Response: JsonObject;
    begin
        LibraryPurchase.CreateVendor(Vendor);
        LibraryManufacturing.CreateWorkCenterWithCalendar(WorkCenter);
        WorkCenter."Subcontractor No." := Vendor."No.";
        WorkCenter.Modify();
        LibraryInventory.CreateItem(Item);
        Item.Validate("Replenishment System", Item."Replenishment System"::"Prod. Order");
        Item.Modify();
        LibraryManufacturing.CreateRoutingforWorkCenter(RoutingHeader, Item, WorkCenter."No.");
        LibraryManufacturing.CreateAndRefreshProductionOrder(
            ProductionOrder, Enum::"Production Order Status"::Released, Enum::"Prod. Order Source Type"::Item, Item."No.", 4);
        Response := RunTypeJson(Enum::"Message Type ori"::"Subcontracting.Worksheet.Calculate",
            StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","workCenterNo":"%3"}', TemplateName, BatchName, WorkCenter."No."));
        Assert.AreEqual('Success', TextAt(Response, 'status'), 'Worksheet.Calculate seeds the line: ' + Format(Response));
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        RequisitionLine.FindFirst();
    end;

    local procedure InsertLine(var RequisitionLine: Record "Requisition Line"; LineTemplateName: Code[10]; LineBatchName: Code[10]; ItemNo: Code[20])
    var
        LastLine: Record "Requisition Line";
    begin
        LastLine.SetRange("Worksheet Template Name", LineTemplateName);
        LastLine.SetRange("Journal Batch Name", LineBatchName);
        if LastLine.FindLast() then;
        RequisitionLine.Init();
        RequisitionLine."Worksheet Template Name" := LineTemplateName;
        RequisitionLine."Journal Batch Name" := LineBatchName;
        RequisitionLine."Line No." := LastLine."Line No." + 10000;
        RequisitionLine.Type := RequisitionLine.Type::Item;
        RequisitionLine."No." := ItemNo;
        RequisitionLine.Quantity := 1;
        RequisitionLine.Insert();
    end;

    local procedure RunJson(RequestText: Text): JsonObject
    begin
        exit(RunTypeJson(Enum::"Message Type ori"::"Subcontracting.Worksheet.ShowCard", RequestText));
    end;

    local procedure RunTypeJson(MessageType: Enum "Message Type ori"; RequestText: Text) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        ResponseText: Text;
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, ResponseContent.Length());
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
    end;

    local procedure TextAt(Response: JsonObject; Path: Text): Text
    var
        Token: JsonToken;
    begin
        if not Response.SelectToken(Path, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;
}
