namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Finance.Currency;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Issue #9 acceptance tests through the public Foundation dispatcher, using self-created records.</summary>
codeunit 97330 "Sub Price Apply Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Order: Record "Production Order";
        ProdLine: Record "Prod. Order Line";
        Routing: Record "Prod. Order Routing Line";
        WorkCenter: Record "Work Center";
        Vendor: Record Vendor;
        Item: Record Item;
        Assert: Codeunit "Library Assert";
        CodeValue: Code[20];
        McpFixture: Boolean;

    /// <summary>Verifies Scenario AC03 PriceApplied.</summary>
    [Test]
    procedure Scenario_AC03_PriceApplied()
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        AssertSuccess(Call(Request()));
        Routing.Get(Routing.Status, Routing."Prod. Order No.", Routing."Routing Reference No.", Routing."Routing No.", Routing."Operation No.");
        Assert.AreEqual(12, Routing."Direct Unit Cost", 'Microsoft direct cost.');
        Assert.AreEqual(12, Routing."Unit Cost per", 'Microsoft unit cost.');
    end;

    /// <summary>Verifies Scenario AC03 NoPricePreservesCosts.</summary>
    [Test]
    procedure Scenario_AC03_NoPricePreservesCosts()
    var
        Response: Text;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Response := Call(Request());
        AssertSuccess(Response);
        Assert.IsTrue(Response.Contains('"priceFound":false'), Response);
        Routing.Get(Routing.Status, Routing."Prod. Order No.", Routing."Routing Reference No.", Routing."Routing No.", Routing."Operation No.");
        Assert.AreEqual(83, Routing."Direct Unit Cost", 'No price preserves original direct cost, not work-center defaults.');
        Assert.AreEqual(91, Routing."Unit Cost per", 'No price preserves original unit cost.');
    end;

    /// <summary>Verifies Scenario AC03 QuantityBreak.</summary>
    [Test]
    procedure Scenario_AC03_QuantityBreak()
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        AddPrice(5, 9);
        AddPrice(20, 7);
        AssertSuccess(Call(Request()));
        Reload();
        Assert.AreEqual(9, Routing."Direct Unit Cost", 'Ten units choose the five-unit break.');
    end;

    /// <summary>Verifies Scenario AC03 RepeatIsIdempotent.</summary>
    [Test]
    procedure Scenario_AC03_RepeatIsIdempotent()
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        AssertSuccess(Call(Request()));
        AssertSuccess(Call(Request()));
        Reload();
        Assert.AreEqual(12, Routing."Direct Unit Cost", 'Repeated application has the same cost.');
    end;

    /// <summary>Verifies Scenario AC05 NarrowOperation.</summary>
    [Test]
    procedure Scenario_AC05_NarrowOperation()
    var
        Second: Record "Prod. Order Routing Line";
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        Second := Routing;
        Second."Operation No." := '20';
        Second.Insert();
        Data := Request();
        Data.Add('operationNo', '10');
        AssertSuccess(Call(Data));
        Second.Get(Second.Status, Second."Prod. Order No.", Second."Routing Reference No.", Second."Routing No.", Second."Operation No.");
        Assert.AreEqual(83, Second."Direct Unit Cost", 'Other operation remains unchanged.');
    end;

    /// <summary>Verifies Scenario AC05 CountMismatch.</summary>
    [Test]
    procedure Scenario_AC05_CountMismatch()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        Data := Request();
        Data.Replace('expectedCount', 2);
        Assert.IsTrue(Call(Data).Contains('PreconditionFailed'), 'Count mismatch refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC04 FinishedRefused.</summary>
    [Test]
    procedure Scenario_AC04_FinishedRefused()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Data := Request();
        Data.Replace('prodOrderStatus', 'finished');
        Assert.IsTrue(Call(Data).Contains('PreconditionFailed'), 'Finished refused before writes.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC04 UnknownOrderRefused.</summary>
    [Test]
    procedure Scenario_AC04_UnknownOrderRefused()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Data := Request();
        Data.Replace('prodOrderNo', 'X-DOES-NOT-EXIST');
        Assert.IsTrue(Call(Data).Contains('NotFound'), 'Missing order refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC04 NoSubcontractingRefused.</summary>
    [Test]
    procedure Scenario_AC04_NoSubcontractingRefused()
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        WorkCenter."Subcontractor No." := '';
        WorkCenter.Modify();
        Assert.IsTrue(Call(Request()).Contains('PreconditionFailed'), 'Internal operations only refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC02 MissingKey.</summary>
    [Test]
    procedure Scenario_AC02_MissingKey()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Data := Request();
        Data.Remove('expectedCount');
        Assert.IsTrue(Call(Data).Contains('MissingParameter'), 'Missing required count refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC02 UnknownKey.</summary>
    [Test]
    procedure Scenario_AC02_UnknownKey()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Data := Request();
        Data.Add('typo', true);
        Assert.IsTrue(Call(Data).Contains('UnknownParameter'), 'Unknown key refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC02 MalformedInputs.</summary>
    [Test]
    procedure Scenario_AC02_MalformedInputs()
    var
        Data: JsonObject;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Data := Request();
        Data.Replace('expectedCount', '1');
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'String count refused.');
        Data.Replace('expectedCount', -1);
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'Negative count refused.');
        Data.Replace('expectedCount', 1.5);
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'Fractional count refused.');
        Data := Request();
        Data.Replace('prodOrderNo', 100);
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'Number order key refused.');
        Data := Request();
        Data.Add('routingNo', true);
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'Boolean optional key refused.');
        Data := Request();
        Data.Replace('prodOrderStatus', 'simulated');
        Assert.IsTrue(Call(Data).Contains('InvalidParameterFormat'), 'Invalid status refused.');
        AssertOriginal();
    end;

    /// <summary>Verifies Scenario AC05 SkippedInternalLine.</summary>
    [Test]
    procedure Scenario_AC05_SkippedInternalLine()
    var
        Second: Record "Prod. Order Routing Line";
        Response: Text;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        AddPrice(0, 12);
        Second := Routing;
        Second."Operation No." := '20';
        Second.Type := Second.Type::"Machine Center";
        Second.Insert();
        Response := Call(Request());
        AssertSuccess(Response);
        Assert.IsTrue(Response.Contains('"skipped":true'), Response);
    end;

    /// <summary>Verifies Scenario AC09 OrdinalPinned.</summary>
    [Test]
    procedure Scenario_AC09_OrdinalPinned()
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Assert.AreEqual(10036911, Enum::"Message Type ori"::"Subcontracting.SubcontractorPrice.Apply".AsInteger(), 'Published ordinal stays stable.');
    end;

    /// <summary>Verifies Scenario AC03 UnitOfMeasure.</summary>
    [Test]
    procedure Scenario_AC03_UnitOfMeasure()
    var
        UOM: Record "Unit of Measure";
        ItemUOM: Record "Item Unit of Measure";
        StandardLine: Record "Prod. Order Routing Line";
        Pricing: Codeunit "Subc. Price Management";
        Converted: Decimal;
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        UOM.Code := CopyStr(CodeValue, 1, 9) + 'P';
        UOM.Description := 'X pack';
        UOM.Insert();
        ItemUOM."Item No." := Item."No.";
        ItemUOM.Code := UOM.Code;
        ItemUOM."Qty. per Unit of Measure" := 2;
        ItemUOM.Insert();
        ProdLine."Unit of Measure Code" := UOM.Code;
        ProdLine."Qty. per Unit of Measure" := 2;
        ProdLine."Quantity (Base)" := 20;
        ProdLine.Modify();
        AddPrice(0, 12);
        ProdLine.Get(ProdLine.Status, ProdLine."Prod. Order No.", ProdLine."Line No.");
        Assert.AreEqual(2, ProdLine."Qty. per Unit of Measure", 'Pack quantity persisted before pricing.');
        Assert.AreEqual(UOM.Code, ProdLine."Unit of Measure Code", 'Pack UOM persisted before pricing.');
        StandardLine := Routing;
        Pricing.GetSubcPriceList(StandardLine);
        // Verify the conversion primitive, then use the installed Microsoft routine as the wrapper oracle.
        // GetSubcPriceList's treatment of blank price UOMs is Microsoft's contract, not a copied calculation.
        Assert.IsTrue(UOM.Code <> Item."Base Unit of Measure", StrSubstNo('Pack %1 differs from base %2.', UOM.Code, Item."Base Unit of Measure"));
        Pricing.ConvertPriceToUOM(UOM.Code, 2, Item."Base Unit of Measure", 1, 12, Converted);
        Assert.AreEqual(24, Converted, 'Microsoft conversion from a base unit to a pack of two.');
        AssertSuccess(Call(Request()));
        Reload();
        Assert.AreEqual(StandardLine."Direct Unit Cost", Routing."Direct Unit Cost", 'The wrapper must preserve Microsoft UOM pricing exactly.');
        Assert.AreEqual(24, Routing."Direct Unit Cost", 'Microsoft converts the price to a pack of two.');
    end;

    /// <summary>Verifies Scenario AC03 CurrencyConversion.</summary>
    [Test]
    procedure Scenario_AC03_CurrencyConversion()
    var
        Currency: Record Currency;
        Exchange: Record "Currency Exchange Rate";
        Price: Record "Subcontractor Price";
    begin
        // Issue #9 | Self-created X records, WorkDate-relative prices, no external calls.
        Seed();
        Currency.Code := CopyStr(CodeValue, 1, 10);
        Currency."Amount Rounding Precision" := 0.01;
        Currency."Unit-Amount Rounding Precision" := 0.00001;
        Currency.Insert();
        Exchange."Currency Code" := Currency.Code;
        Exchange."Starting Date" := WorkDate();
        Exchange."Exchange Rate Amount" := 1;
        Exchange."Relational Exch. Rate Amount" := 2;
        Exchange."Adjustment Exch. Rate Amount" := 1;
        Exchange."Relational Adjmt Exch Rate Amt" := 2;
        Exchange.Insert();
        Vendor."Currency Code" := Currency.Code;
        Vendor.Modify();
        AddPrice(0, 12);
        Price.Get(Vendor."No.", Item."No.", WorkCenter."No.", '', '', WorkDate(), '', 0, '');
        Price.Rename(Vendor."No.", Item."No.", WorkCenter."No.", '', '', WorkDate(), '', 0, Currency.Code);
        AssertSuccess(Call(Request()));
        Reload();
        Assert.AreEqual(24, Routing."Direct Unit Cost", 'Microsoft converts vendor currency to local currency.');
    end;

    /// <summary>Read-only Foundation role cannot execute this write type.</summary>
    [Test]
    [TestPermissions(TestPermissions::NonRestrictive)]
    procedure Scenario_AC06_ReadOnlyRefused()
    var
        Lower: Codeunit "Library - Lower Permissions";
        Response: Text;
    begin
        // Issue #9 AC06 | No credentials or external calls; X fixture only.
        Seed();
        Lower.SetOutsideO365Scope();
        Lower.SetExactPermissionSet('BIFROST Read ori');
        Response := Call(Request());
        Assert.IsTrue(Response.Contains('Error'), 'Read-only role must be refused: ' + Response);
        Lower.SetOutsideO365Scope();
        AssertOriginal();
    end;

    /// <summary>A failure on the second line rolls back the first line as well.</summary>
    [Test]
    procedure Scenario_AC04_AllLinesRollback()
    var
        Second: Record "Prod. Order Routing Line";
        Runner: Codeunit "Sub Price Apply Run ori";
        Data: JsonObject;
    begin
        // Issue #9 AC04 | The second operation deliberately has no production line; all fixtures are test-isolated.
        Seed();
        AddPrice(0, 12);
        Second := Routing;
        Second."Routing Reference No." := 20000;
        Second.Insert();
        Data := Request();
        Data.Replace('expectedCount', 2);
        Runner.SetRequest(Data);
        Commit();
        Runner.Run();
        Assert.IsTrue(Runner.GetResponse().Contains('Error'), Runner.GetResponse());
        AssertOriginal();
    end;

    /// <summary>Selection by production line and routing is exact.</summary>
    [Test]
    procedure Scenario_AC05_LineAndRoutingFilters()
    var
        Data: JsonObject;
    begin
        // Issue #9 AC05 | Exact keys contain no filter expansion.
        Seed();
        AddPrice(0, 12);
        Data := Request();
        Data.Add('lineNo', 10000);
        Data.Add('routingNo', ProdLine."Routing No.");
        AssertSuccess(Call(Data));
        Reload();
        Assert.AreEqual(12, Routing."Direct Unit Cost", 'Selected production line is repriced.');
    end;

    /// <summary>Creates the bounded CRONUS fixture used by MCP and screenshot checks.</summary>
    [Test]
    procedure SeedMcpFixture()
    begin
        // Issue #9 MCP setup | Native test tool owns XREGINNPRICE9; explicit cleanup follows screenshots.
        McpFixture := true;
        Seed();
        AddPrice(0, 12);
        McpFixture := false;
        Commit();
        AssertOriginal();
    end;

    /// <summary>Removes only records created by SeedMcpFixture.</summary>
    [Test]
    procedure CleanupMcpFixture()
    var
        Price: Record "Subcontractor Price";
        ItemUOM: Record "Item Unit of Measure";
        UOM: Record "Unit of Measure";
    begin
        // Exact worker-owned fixture keys only, never a broad table cleanup.
        Routing.SetRange("Prod. Order No.", 'XREGINNPRICE9');
        Routing.DeleteAll(false);
        ProdLine.SetRange("Prod. Order No.", 'XREGINNPRICE9');
        ProdLine.DeleteAll(false);
        if Order.Get(Order.Status::Released, 'XREGINNPRICE9') then
            Order.Delete(false);
        Price.SetRange("Vendor No.", 'XREGINNPRICE9');
        Price.SetRange("Item No.", 'XREGINNPRICE9');
        Price.DeleteAll(false);
        if WorkCenter.Get('XREGINNPRICE9') then
            WorkCenter.Delete(false);
        if Vendor.Get('XREGINNPRICE9') then
            Vendor.Delete(false);
        ItemUOM.SetRange("Item No.", 'XREGINNPRICE9');
        ItemUOM.DeleteAll(false);
        if Item.Get('XREGINNPRICE9') then
            Item.Delete(false);
        if UOM.Get(CopyStr('XREGINNPRICE9', 1, 10)) then
            UOM.Delete(false);
        if UOM.Get(CopyStr('XREGINNPRICE9', 1, 9) + 'P') then
            UOM.Delete(false);
        Commit();
        Assert.IsFalse(Order.Get(Order.Status::Released, 'XREGINNPRICE9'), 'MCP fixture order is gone.');
    end;

    /// <summary>Every key of a real answer is declared in the help at the same level, and the example carries the same keys.</summary>
    [Test]
    procedure Help_ResponseFields_MatchRealAnswer()
    var
        Answer: JsonObject;
        Help: JsonObject;
        Line: JsonToken;
        Fields: JsonToken;
        Field: JsonToken;
        Children: JsonToken;
        Lines: JsonToken;
        AnswerText: Text;
        HelpText: Text;
    begin
        // Issue #72
        Seed();
        AddPrice(0, 12);
        AnswerText := Call(Request());
        AssertSuccess(AnswerText);
        Answer.ReadFrom(AnswerText);
        Help := ImplementationHelp(HelpText);
        Assert.IsTrue(Help.SelectToken('$..response.fields', Fields), HelpText);
        AssertKeysDeclared(Fields.AsArray(), Answer);
        Answer.Get('lines', Lines);
        Lines.AsArray().Get(0, Line);
        foreach Field in Fields.AsArray() do
            if Field.AsObject().Get('children', Children) then
                AssertKeysDeclared(Children.AsArray(), Line.AsObject());
        Assert.IsTrue(Help.SelectToken('$..response.updatedCount', Field), 'The example has a success answer: ' + HelpText);
    end;

    /// <summary>The help example has a title and a request with the message type and the data (issue #86).</summary>
    [Test]
    procedure Help_Example_HasTitleAndRequest()
    var
        Help: JsonObject;
        Token: JsonToken;
        HelpText: Text;
    begin
        Help := ImplementationHelp(HelpText);
        Assert.IsTrue(Help.SelectToken('$..request.type', Token), HelpText);
        Assert.AreEqual('Subcontracting.SubcontractorPrice.Apply', Token.AsValue().AsText(), HelpText);
        Assert.IsTrue(Help.SelectToken('$..request.data.prodOrderNo', Token), HelpText);
        Assert.IsTrue(HelpText.Contains('Apply subcontractor prices to a released production order'), HelpText);
    end;

    local procedure ImplementationHelp(var HelpText: Text) Help: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
    begin
        RequestContent.AddText('{"detail":"full"}');
        Dispatcher.Execute(Enum::"Message Type ori"::"Help.Implementation.Get", Enum::"Message Version ori"::"1.0", 'Subcontracting.SubcontractorPrice.Apply', 'test', 'text/json', RequestContent, ResponseContent, ContentType, true);
        ResponseContent.GetSubText(HelpText, 1);
        Assert.IsTrue(Help.ReadFrom(HelpText), HelpText);
    end;

    local procedure AssertKeysDeclared(Fields: JsonArray; Answer: JsonObject)
    var
        Field: JsonToken;
        Name: JsonToken;
        Declared: List of [Text];
        AnswerKey: Text;
    begin
        foreach Field in Fields do begin
            Field.AsObject().Get('name', Name);
            Declared.Add(Name.AsValue().AsText());
        end;
        foreach AnswerKey in Answer.Keys() do
            Assert.IsTrue(Declared.Contains(AnswerKey), 'The help does not declare ' + AnswerKey);
    end;

    local procedure Seed()
    var
        BaseUOM: Record "Unit of Measure";
        ItemUOM: Record "Item Unit of Measure";
    begin
        if McpFixture then
            CodeValue := 'XREGINNPRICE9'
        else
            CodeValue := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20);
        BaseUOM.Code := CopyStr(CodeValue, 1, 10);
        BaseUOM.Insert();
        Item.Init();
        Item."No." := CodeValue;
        Item."Base Unit of Measure" := BaseUOM.Code;
        Item.Insert();
        ItemUOM."Item No." := Item."No.";
        ItemUOM.Code := BaseUOM.Code;
        ItemUOM."Qty. per Unit of Measure" := 1;
        ItemUOM.Insert();
        Vendor.Init();
        Vendor."No." := CodeValue;
        Vendor.Insert();
        WorkCenter.Init();
        WorkCenter."No." := CodeValue;
        WorkCenter."Subcontractor No." := Vendor."No.";
        WorkCenter."Direct Unit Cost" := 17;
        WorkCenter."Unit Cost" := 23;
        WorkCenter.Insert();
        Order.Init();
        Order.Status := Order.Status::Released;
        Order."No." := CodeValue;
        Order.Insert();
        ProdLine.Init();
        ProdLine.Status := Order.Status;
        ProdLine."Prod. Order No." := Order."No.";
        ProdLine."Line No." := 10000;
        ProdLine."Routing Reference No." := 10000;
        ProdLine."Routing No." := CodeValue;
        ProdLine."Item No." := Item."No.";
        ProdLine."Unit of Measure Code" := BaseUOM.Code;
        ProdLine."Qty. per Unit of Measure" := 1;
        ProdLine.Quantity := 10;
        ProdLine."Quantity (Base)" := 10;
        ProdLine.Insert();
        Routing.Init();
        Routing.Status := Order.Status;
        Routing."Prod. Order No." := Order."No.";
        Routing."Routing Reference No." := 10000;
        Routing."Routing No." := CodeValue;
        Routing."Operation No." := '10';
        Routing.Type := Routing.Type::"Work Center";
        Routing."No." := WorkCenter."No.";
        Routing."Work Center No." := WorkCenter."No.";
        Routing."Direct Unit Cost" := 83;
        Routing."Unit Cost per" := 91;
        Routing.Insert();
    end;

    local procedure AddPrice(MinQty: Decimal; Cost: Decimal)
    var
        Price: Record "Subcontractor Price";
    begin
        Price."Vendor No." := Vendor."No.";
        Price."Item No." := Item."No.";
        Price."Work Center No." := WorkCenter."No.";
        Price."Unit of Measure Code" := '';
        if McpFixture then
            Price."Starting Date" := 0D
        else
            Price."Starting Date" := WorkDate();
        Price."Minimum Quantity" := MinQty;
        Price."Direct Unit Cost" := Cost;
        Price.Insert();
    end;

    local procedure Request() Data: JsonObject
    begin
        Data.Add('prodOrderStatus', 'released');
        Data.Add('prodOrderNo', Order."No.");
        Data.Add('expectedCount', 1);
    end;

    local procedure Call(Data: JsonObject) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        RequestText: Text;
    begin
        Data.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.SubcontractorPrice.Apply", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ContentType, true);
        ResponseContent.GetSubText(ResponseText, 1, 32768);
    end;

    local procedure AssertSuccess(Response: Text)
    begin
        Assert.IsTrue(Response.Contains('"status":"Success"'), Response);
    end;

    local procedure Reload()
    begin
        Routing.Get(Routing.Status, Routing."Prod. Order No.", Routing."Routing Reference No.", Routing."Routing No.", Routing."Operation No.");
    end;

    local procedure AssertOriginal()
    begin
        Reload();
        Assert.AreEqual(83, Routing."Direct Unit Cost", 'Refusal changes no direct cost.');
        Assert.AreEqual(91, Routing."Unit Cost per", 'Refusal changes no unit cost.');
    end;
}
