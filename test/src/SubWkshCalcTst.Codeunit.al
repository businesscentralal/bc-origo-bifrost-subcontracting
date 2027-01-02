namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Routing;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using Origo.Bifrost.Subcontracting;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.Worksheet.Calculate through the Foundation dispatcher on self-created data.
/// </summary>
codeunit 97310 "Sub Wksh Calc Tst ori"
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
        ScenarioProductionOrderNo: Code[20];
        ScenarioWorkCenterNo: Code[20];

    /// <summary>Proposed requisition lines are created for a released subcontracted operation.</summary>
    [Test]
    procedure Calculate_HappyPath_CreatesWorksheetLines()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
        ResponseText: Text;
    begin
        // Story #62, AC01 | Time: WorkDate via manufacturing library | Risk: Other suites leave released orders.
        // [GIVEN] A released production order at an external work center and an empty subcontracting batch.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 7);
        // [WHEN] The worksheet is calculated for that batch.
        ResponseText := RunText(BatchRequest());
        // [THEN] The standard report leaves a requisition line for the production order.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), 'The request should succeed: ' + ResponseText);
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        Assert.IsTrue(RequisitionLine.FindFirst(), 'A proposed requisition line should exist.');
        Assert.AreEqual(Vendor."No.", RequisitionLine."Vendor No.", 'The line should name the subcontractor.');
    end;

    /// <summary>An incomplete work center left by another suite does not enter the fixture calculation.</summary>
    [Test]
    procedure Calculate_AC01_UnrelatedIncompleteOrder_Isolated()
    var
        ProductionOrder: Record "Production Order";
        UnrelatedOrder: Record "Production Order";
        Vendor: Record Vendor;
        WorkCenter: Record "Work Center";
        RoutingLine: Record "Prod. Order Routing Line";
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
        ResponseText: Text;
    begin
        // Story #62, AC01 | Time: WorkDate via manufacturing library | Risk: Other suites leave incomplete work centers.
        // [GIVEN] An unrelated released order whose work center has no posting group.
        Initialize();
        CreateScenario(UnrelatedOrder, Vendor, 3);
        RoutingLine.SetRange(Status, RoutingLine.Status::Released);
        RoutingLine.SetRange("Prod. Order No.", UnrelatedOrder."No.");
        RoutingLine.SetRange(Type, RoutingLine.Type::"Work Center");
        RoutingLine.FindFirst();
        WorkCenter.Get(RoutingLine."No.");
        WorkCenter."Gen. Prod. Posting Group" := '';
        WorkCenter.Modify();
        CreateScenario(ProductionOrder, Vendor, 7);
        // [WHEN] The fixture calculates only its own production order.
        ResponseText := RunText(BatchRequest());
        // [THEN] The valid order succeeds without touching the unrelated order.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), ResponseText);
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        Assert.IsTrue(RequisitionLine.FindFirst(), 'The fixture order should have a worksheet line.');
        RequisitionLine.SetRange("Prod. Order No.", UnrelatedOrder."No.");
        Assert.IsTrue(RequisitionLine.IsEmpty(), 'The unrelated order must not enter the fixture batch.');
        WorkCenter.Get(WorkCenter."No.");
        Assert.AreEqual('', WorkCenter."Gen. Prod. Posting Group", 'The fixture must not repair unrelated data.');
    end;

    /// <summary>A missing batch key is refused and the worksheet is unchanged.</summary>
    [Test]
    procedure Calculate_MissingBatch_Refused()
    var
        RequisitionLine: Record "Requisition Line";
        ResponseText: Text;
        LinesBefore: Integer;
    begin
        // [GIVEN] A subcontracting batch.
        Initialize();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        // [WHEN] The batch key is omitted.
        ResponseText := RunText(StrSubstNo('{"worksheetTemplateName":"%1"}', TemplateName));
        // [THEN] The call is a missing-parameter refusal and the batch is unchanged.
        Assert.IsTrue(ResponseText.Contains('MissingParameter'), 'The refusal should be a MissingParameter code: ' + ResponseText);
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'A missing key must not change the batch.');
    end;

    /// <summary>An unknown key is refused and the worksheet is unchanged.</summary>
    [Test]
    procedure Calculate_UnknownKey_Refused()
    var
        RequisitionLine: Record "Requisition Line";
        ResponseText: Text;
        LinesBefore: Integer;
    begin
        // [GIVEN] A subcontracting batch.
        Initialize();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        // [WHEN] The request contains a key this type does not accept.
        ResponseText := RunText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","skip":10}', TemplateName, BatchName));
        // [THEN] The unknown key is refused and the batch is unchanged.
        Assert.IsTrue(ResponseText.Contains('UnknownParameter'), 'The refusal should be an UnknownParameter code: ' + ResponseText);
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'An unknown key must not change the batch.');
    end;

    /// <summary>Business Central's blocked-item error is a refusal and leaves the batch unchanged.</summary>
    [Test]
    procedure Calculate_BlockedItem_BusinessCentralRefusal()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        Item: Record Item;
        RequisitionLine: Record "Requisition Line";
        Runner: Codeunit "Sub Wksh Calc Run ori";
        LinesBefore: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A released subcontracted order whose item is blocked.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 2);
        Item.Get(ProductionOrder."Source No.");
        Item.Blocked := true;
        Item.Modify();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        Runner.SetRequest(BatchRequest());
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        // [WHEN] The standard report is asked to calculate that order on the committing dispatch path.
        Assert.IsTrue(Runner.Run(), 'A Business Central error must come back as a refusal.');
        GlobalLanguage(PreviousLanguage);
        // Issue #87: the refusal says what to do next.
        Assert.IsTrue(Runner.GetResponse().Contains('"nextStep":"Correct the standard Business Central error before retrying."'), 'Expected a next step: ' + Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('"status":"Error"'), 'Expected an error response: ' + Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('BusinessCentralError'), 'The refusal code should be BusinessCentralError: ' + Runner.GetResponse());
        // [THEN] The refusal leaves the batch as it was.
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'A Business Central refusal must not leave partial worksheet lines.');
        // [CLEANUP] The scenario was committed for the committing dispatch path: unblock the item so later tests calculate cleanly.
        Item.Get(ProductionOrder."Source No.");
        Item.Blocked := false;
        Item.Modify();
        Commit();
    end;

    /// <summary>The catalogue effect matches report Subc. Calculate Subcontracts, including no Commit.</summary>
    [Test]
    procedure Calculate_Contract_MatchesReport()
    var
        CalcImpl: Codeunit "Sub Wksh Calc Impl ori";
        Effect: JsonObject;
        Preconditions: JsonArray;
        Token: JsonToken;
        Changes: Text;
    begin
        // [WHEN] The message contract is read.
        Assert.IsTrue(CalcImpl.GetEffect(Effect), 'The effect chapter should be declared.');
        // [THEN] Effect, changes, idempotency, permission set and preconditions match the report.
        Assert.IsTrue(Effect.Get('effect', Token), 'effect is required.');
        Assert.AreEqual('write', Token.AsValue().AsText(), 'Worksheet calculation writes requisition lines.');
        Assert.IsTrue(Effect.Get('changes', Token), 'changes is required.');
        Changes := Token.AsValue().AsText();
        Assert.IsTrue(StrPos(Changes, 'no Commit()') > 0, 'The report contains no Commit(): ' + Changes);
        Assert.IsTrue(StrPos(Changes, 'Subc. Calculate Subcontracts') > 0, 'changes should name the standard report.');
        Assert.IsTrue(Effect.Get('idempotent', Token), 'idempotent is required.');
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The same filters rebuild the batch instead of stacking lines.');
        Assert.IsTrue(Effect.Get('permissionSet', Token), 'permissionSet is required.');
        Assert.AreEqual('BIFROST Subc ori', Token.AsValue().AsText(), 'Execution is granted by BIFROST Subc ori.');
        Assert.IsTrue(Effect.Get('preconditions', Token), 'preconditions is required.');
        Assert.IsTrue(Token.IsArray(), 'preconditions must be a list.');
        Preconditions := Token.AsArray();
        Assert.IsTrue(Preconditions.Count() >= 3, 'The contract should list the template, batch and permission preconditions.');
    end;

    /// <summary>A user who cannot write requisition lines is refused with PermissionDenied.</summary>
    [Test]
    procedure Calculate_NoRequisitionWrite_PermissionDenied()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Runner: Codeunit "Sub Wksh Calc Run ori";
        LinesBefore: Integer;
        Ran: Boolean;
    begin
        // [GIVEN] Business permissions without the Subcontracting permission set.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 5);
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        Runner.SetRequest(BatchRequest());
        LibraryLowerPermissions.SetO365BusFull();
        // [WHEN] The user calculates the worksheet.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The call is refused with PermissionDenied and the batch is unchanged.
        Assert.IsTrue(Ran, 'The permission refusal must come back as a response: ' + GetLastErrorText());
        Assert.IsTrue(Runner.GetResponse().Contains('"status":"Error"'), 'Expected an error response: ' + Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('PermissionDenied'), 'The refusal code should be PermissionDenied: ' + Runner.GetResponse());
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'A permission refusal must not change the batch.');
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in English.</summary>
    [Test]
    procedure Calculate_WrongJsonType_Refused_English()
    begin
        CheckCalculateJsonTypes(1033);
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Calculate_WrongJsonType_Refused_Icelandic()
    begin
        CheckCalculateJsonTypes(1039);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in English.</summary>
    [Test]
    procedure Calculate_NullKey_Refused_English()
    begin
        CheckCalculateNullKeys(1033);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Calculate_NullKey_Refused_Icelandic()
    begin
        CheckCalculateNullKeys(1039);
    end;

    /// <summary>Issue #82: an empty optional filter still means no filter.</summary>
    [Test]
    procedure Calculate_EmptySubcontractor_MeansNoFilter()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        Request: JsonObject;
        RequestText: Text;
    begin
        // [GIVEN] One released production order and an empty subcontractor filter.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 6);
        Request.ReadFrom(BatchRequest());
        Request.Add('subcontractorNo', '');
        Request.WriteTo(RequestText);
        // [WHEN] The worksheet is calculated. [THEN] The line of the order is proposed.
        Assert.AreEqual('Success', TextOf(RunInLanguage(RequestText, 1033), 'status'), 'An empty filter is accepted.');
        Assert.IsTrue(BatchSnapshot().Contains(ProductionOrder."No."), 'The line of the order should be proposed.');
    end;

    local procedure BatchRequest(): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","prodOrderNo":"%3","workCenterNo":"%4"}', TemplateName, BatchName, ScenarioProductionOrderNo, ScenarioWorkCenterNo));
    end;

    local procedure Initialize()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        Clear(ScenarioProductionOrderNo);
        Clear(ScenarioWorkCenterNo);
        if Initialized then
            exit;
        TemplateName := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(TemplateName));
        ReqWkshTemplate.Init();
        ReqWkshTemplate.Name := TemplateName;
        ReqWkshTemplate.Type := ReqWkshTemplate.Type::Subcontracting;
        ReqWkshTemplate."Page ID" := Page::"Req. Worksheet";
        if not ReqWkshTemplate.Insert() then
            ReqWkshTemplate.Modify();
        if not RequisitionWkshName.Get(TemplateName, TemplateName) then
            LibraryPlanning.CreateRequisitionWkshName(RequisitionWkshName, ReqWkshTemplate.Name);
        BatchName := RequisitionWkshName.Name;
        ManufacturingSetup.Get();
        ManufacturingSetup."Subcontracting Template Name" := ReqWkshTemplate.Name;
        ManufacturingSetup."Subcontracting Batch Name" := RequisitionWkshName.Name;
        ManufacturingSetup.Modify();
        Initialized := true;
    end;

    local procedure CreateScenario(var ProductionOrder: Record "Production Order"; var Vendor: Record Vendor; Quantity: Decimal)
    var
        Item: Record Item;
        WorkCenter: Record "Work Center";
        RoutingHeader: Record "Routing Header";
        GenProductPostingGroup: Record "Gen. Product Posting Group";
    begin
        LibraryPurchase.CreateVendor(Vendor);
        LibraryManufacturing.CreateWorkCenterWithCalendar(WorkCenter);
        WorkCenter."Subcontractor No." := Vendor."No.";
        LibraryInventory.CreateItem(Item);
        // Seed the report prerequisite instead of selecting a posting group from tenant data.
        GenProductPostingGroup.Init();
        GenProductPostingGroup.Code := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(GenProductPostingGroup.Code));
        GenProductPostingGroup.Insert(true);
        WorkCenter.Validate("Gen. Prod. Posting Group", GenProductPostingGroup.Code);
        WorkCenter.Modify();
        Item.Validate("Replenishment System", Item."Replenishment System"::"Prod. Order");
        Item.Modify();
        LibraryManufacturing.CreateRoutingforWorkCenter(RoutingHeader, Item, WorkCenter."No.");
        LibraryManufacturing.CreateAndRefreshProductionOrder(
            ProductionOrder, Enum::"Production Order Status"::Released, Enum::"Prod. Order Source Type"::Item, Item."No.", Quantity);
        ScenarioProductionOrderNo := ProductionOrder."No.";
        ScenarioWorkCenterNo := WorkCenter."No.";
    end;

    local procedure RunText(RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.Worksheet.Calculate", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
    end;

    local procedure StatusOf(Response: JsonObject): Text
    var
        Token: JsonToken;
    begin
        if Response.Get('status', Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure CheckCalculateJsonTypes(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        OptionalKey: Text;
    begin
        // [GIVEN] A batch that holds the proposed line of one released production order.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 6);
        Assert.AreEqual('Success', TextOf(RunInLanguage(BatchRequest(), LanguageId), 'status'), 'The fixture batch should be calculated.');
        Assert.AreNotEqual('', BatchSnapshot(), 'The fixture batch should hold a line.');
        // [WHEN] The template name is an object or an array. [THEN] The value is refused as malformed.
        AssertNotText(StrSubstNo('{"worksheetTemplateName":{"invalidShape":true},"journalBatchName":"%1"}', BatchName), 'worksheetTemplateName', LanguageId);
        AssertNotText(StrSubstNo('{"worksheetTemplateName":["%1"],"journalBatchName":"%1"}', BatchName), 'worksheetTemplateName', LanguageId);
        AssertNotText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":{}}', TemplateName), 'journalBatchName', LanguageId);
        // [WHEN] An optional text key is an object or an array. [THEN] That key is refused instead of ignored.
        foreach OptionalKey in 'workCenterNo,subcontractorNo,prodOrderNo'.Split(',') do begin
            AssertNotText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","%3":{}}', TemplateName, BatchName, OptionalKey), OptionalKey, LanguageId);
            AssertNotText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","%3":[]}', TemplateName, BatchName, OptionalKey), OptionalKey, LanguageId);
        end;
        // [WHEN] The template name is absent or empty. [THEN] It is still a missing key.
        AssertCalculateRefused(StrSubstNo('{"journalBatchName":"%1"}', BatchName), 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId), LanguageId);
        AssertCalculateRefused(StrSubstNo('{"worksheetTemplateName":"","journalBatchName":"%1"}', BatchName), 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId), LanguageId);
        // [WHEN] A value is too long. [THEN] The next step asks for a correction.
        AssertCalculateRefused(StrSubstNo('{"worksheetTemplateName":"12345678901","journalBatchName":"%1"}', BatchName), 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep(LanguageId), LanguageId);
        // [WHEN] The template name is a number. [THEN] It is read as text, as before.
        Assert.AreEqual('RecordNotFound', TextOf(RunInLanguage(StrSubstNo('{"worksheetTemplateName":987654321,"journalBatchName":"%1"}', BatchName), LanguageId), 'code'), 'A number is read as its text.');
    end;

    local procedure AssertNotText(RequestText: Text; KeyName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
    begin
        Response := AssertCalculateRefused(RequestText, 'InvalidParameterFormat', KeyName, CorrectNextStep(LanguageId), LanguageId);
        Assert.AreEqual(NotTextMessage(KeyName, LanguageId), TextOf(Response, 'error'), 'The message names the wrong type.');
        Assert.AreEqual(ExpectedString(LanguageId), TextOf(Response, 'expected'), 'The refusal says what is expected.');
    end;

    local procedure CheckCalculateNullKeys(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        BatchBefore: Text;
        KeyName: Text;
    begin
        // [GIVEN] A batch that holds the proposed line of one released production order.
        Initialize();
        CreateScenario(ProductionOrder, Vendor, 6);
        Assert.AreEqual('Success', TextOf(RunInLanguage(BatchRequest(), LanguageId), 'status'), 'The fixture batch should be calculated.');
        BatchBefore := BatchSnapshot();
        Assert.AreNotEqual('', BatchBefore, 'The fixture batch should hold a line.');
        // [WHEN] One key is null in an otherwise valid request. [THEN] It is refused, never read as no filter.
        foreach KeyName in 'worksheetTemplateName,journalBatchName,workCenterNo,subcontractorNo,prodOrderNo'.Split(',') do begin
            AssertNullTexts(RunInLanguage(NullRequest(BatchRequest(), KeyName), LanguageId), KeyName, NotTextMessage(KeyName, LanguageId), ExpectedString(LanguageId), CorrectNextStep(LanguageId));
            Assert.AreEqual(BatchBefore, BatchSnapshot(), 'A refusal must not change the batch.');
        end;
        AssertNullTexts(RunInLanguage(NullRequest(BatchRequest(), 'startingDate'), LanguageId), 'startingDate', DateMessage('startingDate', LanguageId), 'yyyy-mm-dd', DateNextStep(LanguageId));
        Assert.AreEqual(BatchBefore, BatchSnapshot(), 'A refusal must not change the batch.');
    end;

    local procedure NullRequest(RequestText: Text; KeyName: Text) NullText: Text
    var
        RequestJson: JsonObject;
        NullValue: JsonValue;
    begin
        // An otherwise valid request with one key set to null.
        RequestJson.ReadFrom(RequestText);
        NullValue.SetValueToNull();
        if RequestJson.Contains(KeyName) then
            RequestJson.Replace(KeyName, NullValue)
        else
            RequestJson.Add(KeyName, NullValue);
        RequestJson.WriteTo(NullText);
    end;

    local procedure AssertNullTexts(Response: JsonObject; KeyName: Text; ExpectedMessage: Text; ExpectedValue: Text; ExpectedNextStep: Text)
    begin
        AssertRefusal(Response, 'InvalidParameterFormat', KeyName, ExpectedNextStep);
        Assert.AreEqual(ExpectedMessage, TextOf(Response, 'error'), 'The message names the key and what it must be.');
        Assert.AreEqual(ExpectedValue, TextOf(Response, 'expected'), 'The refusal says what is expected.');
        Assert.AreEqual('', TextOf(Response, 'received'), 'Null has no received value.');
    end;

    local procedure DateMessage(KeyName: Text; LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit(KeyName + ' verður að vera dagsetning á forminu yyyy-mm-dd.');
        exit(KeyName + ' must be a date in yyyy-mm-dd form.');
    end;

    local procedure DateNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Sendu dagsetninguna sem yyyy-mm-dd.');
        exit('Send the date as yyyy-mm-dd.');
    end;

    local procedure AssertCalculateRefused(RequestText: Text; ExpectedCode: Text; KeyName: Text; ExpectedNextStep: Text; LanguageId: Integer) Response: JsonObject
    var
        BatchBefore: Text;
    begin
        BatchBefore := BatchSnapshot();
        Response := RunInLanguage(RequestText, LanguageId);
        AssertRefusal(Response, ExpectedCode, KeyName, ExpectedNextStep);
        Assert.AreEqual(BatchBefore, BatchSnapshot(), 'A refusal must not change the batch.');
    end;

    local procedure BatchSnapshot() Snapshot: Text
    var
        RequisitionLine: Record "Requisition Line";
    begin
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        if RequisitionLine.FindSet() then
            repeat
                Snapshot += StrSubstNo('%1|%2|%3|%4|%5|%6;', RequisitionLine."Line No.", RequisitionLine."Prod. Order No.", RequisitionLine."No.",
                    RequisitionLine."Vendor No.", RequisitionLine."Work Center No.", RequisitionLine.Quantity);
            until RequisitionLine.Next() = 0;
    end;

    local procedure CorrectNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Leiðréttu gildi þessa lykils og kallaðu aftur.');
        exit('Correct the value of this key and call again.');
    end;

    local procedure MissingNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Sendu lykilinn í data og kallaðu aftur.');
        exit('Send the key in data and call again.');
    end;

    local procedure NotTextMessage(KeyName: Text; LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit(KeyName + ' verður að vera textagildi.');
        exit(KeyName + ' must be a text value.');
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNextStep: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), Format(Response));
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), Format(Response));
        Assert.AreEqual(ExpectedParameter, TextOf(Response, 'parameter'), Format(Response));
        Assert.AreEqual(ExpectedNextStep, TextOf(Response, 'nextStep'), Format(Response));
    end;

    local procedure ExpectedString(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Strengur');
        exit('A string');
    end;

    local procedure TextOf(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure RunInLanguage(RequestText: Text; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        ResponseText: Text;
        ResponseContentType: Text[100];
        ResponseTime: Duration;
        PreviousLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
    begin
        // The handler runs in Codeunit.Run, so the fixture must be committed first.
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.Worksheet.Calculate", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher returns JSON: ' + ResponseText);
    end;
}
