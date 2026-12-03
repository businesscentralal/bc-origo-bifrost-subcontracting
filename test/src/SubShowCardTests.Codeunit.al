namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Routing;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Issue 5 acceptance tests through the public Foundation Dispatcher.</summary>
codeunit 97340 "Sub Show Card Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryPurchase: Codeunit "Library - Purchase";
        TemplateName: Code[10];
        BatchName: Code[10];

    /// <summary>Both selectors return matching cards for a line created through Calculate, without a Modify event.</summary>
    [Test]
    procedure AC1_CalculatedLine_BothSelectors()
    var
        Line: Record "Requisition Line";
        Item: Record Item;
        WorkCenter: Record "Work Center";
        Routing: Record "Prod. Order Routing Line";
        Observer: Codeunit "Sub Show Card Observe ori";
        Response: JsonObject;
        OtherResponse: JsonObject;
        BeforeModifiedAt: DateTime;
    begin
        Initialize();
        CalculateLine(Line);
        BeforeModifiedAt := Line.SystemModifiedAt;
        Item.Get(Line."No.");
        Item.CalcFields(Inventory);
        WorkCenter.Get(Line."Work Center No.");
        Routing.Get(Routing.Status::Released, Line."Prod. Order No.", Line."Routing Reference No.", Line."Routing No.", Line."Operation No.");
        BindSubscription(Observer);
        Response.ReadFrom(RunText(SystemIdRequest(Line)));
        OtherResponse.ReadFrom(RunText(CompositeRequest(Line)));
        UnbindSubscription(Observer);
        Assert.AreEqual(0, Observer.ModifyCount(), 'ShowCard must not Modify a business record.');
        Assert.AreEqual('Success', TextAt(Response, 'status'), 'systemId selector');
        Assert.AreEqual(ResponseToken(Response, 'line'), ResponseToken(OtherResponse, 'line'), 'Selectors must read identical line data.');
        Assert.AreEqual(ResponseToken(Response, 'item'), ResponseToken(OtherResponse, 'item'), 'Selectors must read identical item data.');
        Assert.AreEqual(ResponseToken(Response, 'workCenter'), ResponseToken(OtherResponse, 'workCenter'), 'Selectors must read identical center data.');
        Assert.AreEqual(ResponseToken(Response, 'routingLine'), ResponseToken(OtherResponse, 'routingLine'), 'Selectors must read identical routing data.');
        Assert.AreEqual(Format(Line.SystemId, 0, 4), TextAt(Response, 'line.systemId'), 'system id');
        Assert.AreEqual(Line."Worksheet Template Name", TextAt(Response, 'line.worksheetTemplateName'), 'template');
        Assert.AreEqual(Line."Journal Batch Name", TextAt(Response, 'line.journalBatchName'), 'batch');
        Assert.AreEqual(Format(Line."Line No.", 0, 9), TextAt(Response, 'line.lineNo'), 'line number');
        Assert.AreEqual('Item', TextAt(Response, 'line.type'), 'line type');
        Assert.AreEqual(Line."No.", TextAt(Response, 'line.no'), 'line item');
        Assert.AreEqual(Line.Description, TextAt(Response, 'line.description'), 'line description');
        Assert.AreEqual(Line."Unit of Measure Code", TextAt(Response, 'line.unitOfMeasureCode'), 'line UOM');
        Assert.AreEqual(Line."Prod. Order No.", TextAt(Response, 'line.prodOrderNo'), 'production order');
        Assert.AreEqual(Format(Line."Prod. Order Line No.", 0, 9), TextAt(Response, 'line.prodOrderLineNo'), 'production line');
        Assert.AreEqual(Line."Operation No.", TextAt(Response, 'line.operationNo'), 'line operation');
        Assert.AreEqual(Line."Work Center No.", TextAt(Response, 'line.workCenterNo'), 'line work center');
        Assert.AreEqual(Line."Vendor No.", TextAt(Response, 'line.vendorNo'), 'vendor');
        Assert.AreEqual(Line."Direct Unit Cost", DecimalAt(Response, 'line.directUnitCost'), 'line cost');
        Assert.AreEqual('Prod. Order', TextAt(Response, 'item.replenishmentSystem'), 'replenishment system');
        Assert.AreEqual(Format(Item.Blocked, 0, 9), TextAt(Response, 'item.blocked'), 'blocked item');
        Assert.AreEqual(WorkCenter.Name, TextAt(Response, 'workCenter.name'), 'center name');
        Assert.AreEqual(WorkCenter."Unit Cost", DecimalAt(Response, 'workCenter.unitCost'), 'center cost');
        Assert.AreEqual(WorkCenter."Direct Unit Cost", DecimalAt(Response, 'workCenter.directUnitCost'), 'center direct cost');
        Assert.AreEqual('Time', TextAt(Response, 'workCenter.unitCostCalculation'), 'center cost calculation');
        Assert.AreEqual(WorkCenter."Unit of Measure Code", TextAt(Response, 'workCenter.capacityUnitOfMeasure'), 'capacity UOM');
        Assert.AreEqual(WorkCenter."Work Center Group Code", TextAt(Response, 'workCenter.workCenterGroupCode'), 'center group');
        Assert.AreEqual(Format(WorkCenter.Blocked, 0, 9), TextAt(Response, 'workCenter.blocked'), 'blocked center');
        Assert.AreEqual('Work Center', TextAt(Response, 'routingLine.type'), 'routing type');
        Assert.AreEqual(Routing."No.", TextAt(Response, 'routingLine.no'), 'routing center');
        Assert.AreEqual(Routing."Setup Time", DecimalAt(Response, 'routingLine.setupTime'), 'setup time');
        Assert.AreEqual(Format(Routing."Starting Date", 0, 9), TextAt(Response, 'routingLine.startingDate'), 'starting date');
        Assert.AreEqual(Format(Routing."Ending Date", 0, 9), TextAt(Response, 'routingLine.endingDate'), 'ending date');
        Assert.AreEqual(Item."No.", TextAt(Response, 'item.no'), 'item no');
        Assert.AreEqual(Item.Description, TextAt(Response, 'item.description'), 'item description');
        Assert.AreEqual(Item."Base Unit of Measure", TextAt(Response, 'item.baseUnitOfMeasure'), 'base UOM');
        Assert.AreEqual(Item."Routing No.", TextAt(Response, 'item.routingNo'), 'routing number');
        Assert.AreEqual(Item."Production BOM No.", TextAt(Response, 'item.productionBomNo'), 'BOM');
        Assert.AreEqual(Item.Inventory, DecimalAt(Response, 'item.inventory'), 'inventory');
        Assert.AreEqual(WorkCenter."No.", TextAt(Response, 'workCenter.no'), 'work center');
        Assert.AreEqual(WorkCenter."Subcontractor No.", TextAt(Response, 'workCenter.subcontractorNo'), 'subcontractor');
        Assert.AreEqual(Routing."Operation No.", TextAt(Response, 'routingLine.operationNo'), 'operation');
        Assert.AreEqual(Routing.Description, TextAt(Response, 'routingLine.description'), 'operation description');
        Assert.AreEqual(Routing."Run Time", DecimalAt(Response, 'routingLine.runTime'), 'run time');
        Assert.AreEqual(Line.Quantity, DecimalAt(Response, 'line.quantity'), 'quantity');
        Assert.AreEqual(Format(Line."Due Date", 0, 9), TextAt(Response, 'line.dueDate'), 'due date');
        Line.GetBySystemId(Line.SystemId);
        Assert.AreEqual(BeforeModifiedAt, Line.SystemModifiedAt, 'Line timestamp must not change.');
    end;

    /// <summary>include omits unrequested sections; no production order gives a null routingLine.</summary>
    [Test]
    procedure AC2_IncludeAndMissingRouting()
    var
        Line: Record "Requisition Line";
        Request: JsonObject;
        Response: JsonObject;
        Include: JsonArray;
        Token: JsonToken;
    begin
        Initialize();
        SeedSimpleLine(Line);
        Include.Add('routingLine');
        Request.Add('systemId', Format(Line.SystemId, 0, 4));
        Request.Add('include', Include);
        Response.ReadFrom(RunText(JsonText(Request)));
        Assert.AreEqual('Success', TextAt(Response, 'status'), 'include');
        Assert.IsFalse(Response.Contains('item'), 'Omitted item must be absent.');
        Assert.IsFalse(Response.Contains('workCenter'), 'Omitted work center must be absent.');
        Response.Get('routingLine', Token);
        Assert.IsTrue(Token.AsValue().IsNull(), 'No production order means routingLine null.');
        Clear(Include);
        Request.Replace('include', Include);
        Response.ReadFrom(RunText(JsonText(Request)));
        Assert.IsFalse(Response.Contains('routingLine'), 'Empty include returns only line.');
        Include.Add('item');
        Include.Add('item');
        Request.Replace('include', Include);
        Response.ReadFrom(RunText(JsonText(Request)));
        Assert.AreEqual('Success', TextAt(Response, 'status'), 'Duplicate include is deduplicated.');
    end;

    /// <summary>Missing, conflicting and unknown selectors have stable codes and nextStep.</summary>
    [Test]
    procedure AC3_SelectorRefusals()
    begin
        Initialize();
        AssertRefusal('{}', 'MissingParameter');
        AssertRefusal('{"worksheetTemplateName":"XSC5"}', 'MissingParameter');
        AssertRefusal('{"systemId":"00000000-0000-0000-0000-000000000005","lineNo":10000}', 'InvalidParameter');
        AssertRefusal('{"systemId":"00000000-0000-0000-0000-000000000005"}', 'RecordNotFound');
    end;

    /// <summary>A normal requisition worksheet is refused.</summary>
    [Test]
    procedure AC3_NonSubcontractingTemplate()
    var
        Line: Record "Requisition Line";
        WorksheetTemplate: Record "Req. Wksh. Template";
    begin
        Initialize();
        SeedSimpleLine(Line);
        WorksheetTemplate.Get(TemplateName);
        WorksheetTemplate.Type := WorksheetTemplate.Type::"Req.";
        WorksheetTemplate.Modify();
        AssertRefusal(SystemIdRequest(Line), 'InvalidParameter');
    end;

    /// <summary>Malformed selectors and include values cannot throw or truncate silently.</summary>
    [Test]
    procedure AC3_InvalidValuesAndBoundaries()
    begin
        Initialize();
        AssertRefusal('{"systemId":null}', 'InvalidParameter');
        AssertRefusal('{"systemId":42}', 'InvalidParameter');
        AssertRefusal('{"systemId":"bad-guid"}', 'InvalidParameter');
        AssertRefusal('{"systemId":"00000000-0000-0000-0000-000000000000"}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"12345678901","journalBatchName":"X","lineNo":1}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"12345678901","lineNo":1}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"1234567890","journalBatchName":"1234567890","lineNo":2147483647}', 'RecordNotFound');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":2147483648}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":1.5}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":"10000"}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":0,"include":null}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":0,"include":[null]}', 'InvalidParameter');
        AssertRefusal('{"worksheetTemplateName":"X","journalBatchName":"X","lineNo":0,"include":["vendor"]}', 'InvalidParameter');
    end;

    /// <summary>No Item read nulls only the item; the remaining data is returned with a warning.</summary>
    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure AC4_NoItemRead_PartialSuccess()
    begin
        AssertRestricted('Sub Show No Item ori', 'item', false);
    end;

    /// <summary>No line read is a structured refusal.</summary>
    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure AC4_NoLineRead_PermissionDenied()
    begin
        AssertRestricted('Sub Show No Line ori', '', true);
    end;

    /// <summary>No Work Center read nulls only that section.</summary>
    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure AC4_NoCenterRead_PartialSuccess()
    begin
        AssertRestricted('Sub Show No Ctr ori', 'workCenter', false);
    end;

    /// <summary>Inventory source read refusal omits the field, not an invented zero.</summary>
    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure AC4_NoInventoryRead_OmitsField()
    begin
        AssertRestricted('Sub Show No Inv ori', 'item.inventory', false);
    end;

    /// <summary>Canonical help and localized discovery are available in both languages.</summary>
    [Test]
    procedure AC5_BilingualHelpAndDiscovery()
    var
        SavedLanguage: Integer;
        English: Text;
        Icelandic: Text;
        Description: Text;
        Result: JsonObject;
    begin
        Initialize();
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        English := Dispatch("Message Type ori"::"Help.Implementation.Get", '{"type":"Subcontracting.Worksheet.ShowCard"}');
        Description := DiscoveryDescription();
        GlobalLanguage(1039);
        Icelandic := Dispatch("Message Type ori"::"Help.Implementation.Get", '{"type":"Subcontracting.Worksheet.ShowCard"}');
        Assert.AreNotEqual(Description, DiscoveryDescription(), 'Description must be localized.');
        GlobalLanguage(SavedLanguage);
        Result.ReadFrom(English);
        Assert.AreEqual('Success', TextAt(Result, 'status'), English);
        Assert.IsTrue(English.Contains('routingLine'), 'English contract response fields');
        Assert.IsTrue(Icelandic.Contains('routingLine'), 'Icelandic help retains canonical contract');
    end;

    local procedure AssertRestricted(Role: Code[20]; Parameter: Text; Refused: Boolean)
    var
        Line: Record "Requisition Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Runner: Codeunit "Sub Show Card Run ori";
        Response: JsonObject;
        Token: JsonToken;
    begin
        Initialize();
        SeedSimpleLine(Line);
        Runner.SetRequest(SystemIdRequest(Line));
        LowerPermissions.SetExactPermissionSet(Role);
        Runner.ExecuteRequest();
        LowerPermissions.SetOutsideO365Scope();
        Response.ReadFrom(Runner.GetResponse());
        if Refused then begin
            Assert.AreEqual('PermissionDenied', TextAt(Response, 'code'), Runner.GetResponse());
            exit;
        end;
        Assert.AreEqual('Success', TextAt(Response, 'status'), Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('FieldReadRestricted'), 'Restricted read warning: ' + Runner.GetResponse());
        if Parameter = 'item.inventory' then
            Assert.IsFalse(Response.SelectToken('item.inventory', Token), 'Restricted inventory must be absent.')
        else begin
            Response.Get(Parameter, Token);
            Assert.IsTrue(Token.AsValue().IsNull(), 'Restricted section must be null.');
        end;
        Assert.IsTrue(Response.Contains('line'), 'Line must still be present.');
    end;

    local procedure DiscoveryDescription(): Text
    var
        MessageType: Enum "Message Type ori";
        Discovery: Interface "Msg Interface ori";
    begin
        MessageType := "Message Type ori"::"Subcontracting.Worksheet.ShowCard";
        Discovery := MessageType;
        exit(Discovery.GetDescription());
    end;

    local procedure Initialize()
    var
        WorksheetTemplate: Record "Req. Wksh. Template";
        Batch: Record "Requisition Wksh. Name";
        OldLine: Record "Requisition Line";
        OldItem: Record Item;
        OldCenter: Record "Work Center";
    begin
        OldLine.SetRange("Worksheet Template Name", 'XSC5');
        OldLine.DeleteAll();
        if OldItem.Get('XSC5-ITEM') then
            OldItem.Delete();
        if OldCenter.Get('XSC5-WC') then
            OldCenter.Delete();
        TemplateName := 'XSC5';
        WorksheetTemplate.Init();
        WorksheetTemplate.Name := TemplateName;
        WorksheetTemplate.Type := WorksheetTemplate.Type::Subcontracting;
        if not WorksheetTemplate.Insert() then
            WorksheetTemplate.Modify();
        if not Batch.Get(TemplateName, 'XSC5') then begin
            Batch."Worksheet Template Name" := TemplateName;
            Batch.Name := 'XSC5';
            Batch.Insert();
        end;
        BatchName := 'XSC5';
    end;

    local procedure SeedSimpleLine(var Line: Record "Requisition Line")
    var
        Item: Record Item;
        WorkCenter: Record "Work Center";
    begin
        Item."No." := 'XSC5-ITEM';
        Item.Description := 'X ShowCard item';
        Item.Insert();
        WorkCenter."No." := 'XSC5-WC';
        WorkCenter.Name := 'X ShowCard center';
        WorkCenter.Insert();
        Line."Worksheet Template Name" := TemplateName;
        Line."Journal Batch Name" := BatchName;
        Line."Line No." := 10000;
        Line.Type := Line.Type::Item;
        Line."No." := Item."No.";
        Line.Description := Item.Description;
        Line."Work Center No." := WorkCenter."No.";
        Line.Quantity := 3;
        Line.Insert();
    end;

    local procedure CalculateLine(var Line: Record "Requisition Line")
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        Routing: Record "Prod. Order Routing Line";
        Response: Text;
        Request: JsonObject;
    begin
        CreateScenario(ProductionOrder, Vendor, 7);
        Routing.SetRange(Status, ProductionOrder.Status);
        Routing.SetRange("Prod. Order No.", ProductionOrder."No.");
        Routing.FindFirst();
        Request.Add('worksheetTemplateName', TemplateName);
        Request.Add('journalBatchName', BatchName);
        Request.Add('workCenterNo', Routing."Work Center No.");
        Response := Dispatch("Message Type ori"::"Subcontracting.Worksheet.Calculate", JsonText(Request));
        Assert.IsTrue(Response.Contains('"status":"Success"'), Response);
        Line.SetRange("Worksheet Template Name", TemplateName);
        Line.SetRange("Journal Batch Name", BatchName);
        Line.SetRange("Prod. Order No.", ProductionOrder."No.");
        Assert.IsTrue(Line.FindFirst(), 'Calculate must create the fixture line.');
    end;

    local procedure CreateScenario(var ProductionOrder: Record "Production Order"; var Vendor: Record Vendor; Quantity: Decimal)
    var
        Item: Record Item;
        WorkCenter: Record "Work Center";
        RoutingHeader: Record "Routing Header";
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
            ProductionOrder, Enum::"Production Order Status"::Released, Enum::"Prod. Order Source Type"::Item, Item."No.", Quantity);
    end;


    local procedure SystemIdRequest(Line: Record "Requisition Line"): Text
    begin
        exit(StrSubstNo('{"systemId":"%1"}', Format(Line.SystemId, 0, 4)));
    end;

    local procedure CompositeRequest(Line: Record "Requisition Line"): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":%3}', Line."Worksheet Template Name", Line."Journal Batch Name", Line."Line No."));
    end;

    local procedure AssertRefusal(Request: Text; ExpectedCode: Text)
    var
        Response: JsonObject;
        Result: Text;
    begin
        Result := RunText(Request);
        Response.ReadFrom(Result);
        Assert.AreEqual('Error', TextAt(Response, 'status'), Result);
        Assert.AreEqual(ExpectedCode, TextAt(Response, 'code'), Result);
        Assert.AreNotEqual('', TextAt(Response, 'nextStep'), 'Every refusal needs a nextStep.');
    end;

    local procedure RunText(RequestText: Text): Text
    begin
        exit(Dispatch("Message Type ori"::"Subcontracting.Worksheet.ShowCard", RequestText));
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        Subject: Text[250];
    begin
        if MessageType = "Message Type ori"::"Help.Implementation.Get" then
            Subject := 'Subcontracting.Worksheet.ShowCard';
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(MessageType, "Message Version ori"::"1.0", Subject, 'test', 'text/json', RequestContent, ResponseContent, ContentType, true);
        ResponseContent.GetSubText(ResponseText, 1);
    end;

    local procedure JsonText(Value: JsonObject) Result: Text
    begin
        Value.WriteTo(Result);
    end;

    local procedure DecimalAt(Response: JsonObject; Path: Text): Decimal
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.SelectToken(Path, Token), 'Missing ' + Path);
        exit(Token.AsValue().AsDecimal());
    end;

    local procedure TextAt(Response: JsonObject; Path: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.SelectToken(Path, Token), 'Missing ' + Path);
        exit(Token.AsValue().AsText());
    end;

    local procedure ResponseToken(Response: JsonObject; Path: Text) Result: Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.SelectToken(Path, Token), 'Missing ' + Path);
        Token.WriteTo(Result);
    end;
}
