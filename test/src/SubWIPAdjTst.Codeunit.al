namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.WIPLedger.Adjust through the Foundation dispatcher on self-created data,
/// and compares its result with page Subc. WIP Adjustment (20561) so drift in the Microsoft page is caught.
/// </summary>
codeunit 97316 "Sub WIP Adj Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        PageTargetQuantity: Decimal;
        PageSetsQuantity: Boolean;
        SharedItemNo: Code[20];

    /// <summary>A lower target inserts one negative adjustment of target minus current.</summary>
    [Test]
    procedure Adjust_LowerTarget_InsertsNegativeAdjustment()
    var
        ProductionOrder: Record "Production Order";
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A released production order of 10 with 6 in WIP at operation 10.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        // [WHEN] The target is 4.
        ResponseText := RunText(RequestFor(ProductionOrder, 4));
        // [THEN] One negative adjustment of -2 exists.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
        Assert.AreEqual(1, IntegerOf(Response, 'entriesCreated'), ResponseText);
        FindAdjustment(ProductionOrder, WIPLedgerEntry);
        Assert.AreEqual(-2, WIPLedgerEntry."Quantity (Base)", 'The adjustment should be target minus current.');
        Assert.AreEqual(WIPLedgerEntry."Entry Type"::"Negative Adjustment", WIPLedgerEntry."Entry Type", 'Entry type');
        Assert.AreEqual(WIPLedgerEntry."Document Type"::"Adjustment (Manual)", WIPLedgerEntry."Document Type", 'Document type');
        Assert.AreEqual(4, CurrentQuantity(ProductionOrder), 'WIP quantity after the call.');
    end;

    /// <summary>A higher target inserts one positive adjustment.</summary>
    [Test]
    procedure Adjust_HigherTarget_InsertsPositiveAdjustment()
    var
        ProductionOrder: Record "Production Order";
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
        ResponseText: Text;
    begin
        // [GIVEN] 4 in WIP of a production order of 10.
        CreateOrderWithWIP(ProductionOrder, 10, 4);
        // [WHEN] The target is 7.
        ResponseText := RunText(RequestFor(ProductionOrder, 7));
        // [THEN] One positive adjustment of 3 exists.
        Assert.IsTrue(ResponseText.Contains('"entriesCreated":1'), ResponseText);
        FindAdjustment(ProductionOrder, WIPLedgerEntry);
        Assert.AreEqual(3, WIPLedgerEntry."Quantity (Base)", 'The adjustment should be target minus current.');
        Assert.AreEqual(WIPLedgerEntry."Entry Type"::"Positive Adjustment", WIPLedgerEntry."Entry Type", 'Entry type');
    end;

    /// <summary>The same target again inserts nothing.</summary>
    [Test]
    procedure Adjust_SameTargetTwice_IsIdempotent()
    var
        ProductionOrder: Record "Production Order";
        EntriesAfterFirst: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A production order whose WIP was adjusted to 5.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        RunText(RequestFor(ProductionOrder, 5));
        EntriesAfterFirst := EntryCount(ProductionOrder);
        // [WHEN] The same target is sent again.
        ResponseText := RunText(RequestFor(ProductionOrder, 5));
        // [THEN] Nothing is inserted.
        Assert.IsTrue(ResponseText.Contains('"entriesCreated":0'), ResponseText);
        Assert.AreEqual(EntriesAfterFirst, EntryCount(ProductionOrder), 'A repeated target must not insert entries.');
    end;

    /// <summary>A missing target key is refused and changes nothing.</summary>
    [Test]
    procedure Adjust_MissingQuantity_Refused()
    var
        ProductionOrder: Record "Production Order";
        EntriesBefore: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A production order with WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        EntriesBefore := EntryCount(ProductionOrder);
        // [WHEN] newQuantityBase is omitted.
        ResponseText := RunText(StrSubstNo('{"prodOrderNo":"%1"}', ProductionOrder."No."));
        // [THEN] The refusal is MissingParameter and nothing changed.
        Assert.IsTrue(ResponseText.Contains('MissingParameter'), ResponseText);
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>An unknown key is refused and changes nothing.</summary>
    [Test]
    procedure Adjust_UnknownKey_Refused()
    var
        ProductionOrder: Record "Production Order";
        EntriesBefore: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A production order with WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        EntriesBefore := EntryCount(ProductionOrder);
        // [WHEN] The request has an undocumented key.
        ResponseText := RunText(StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":3,"skip":1}', ProductionOrder."No."));
        // [THEN] The refusal is UnknownParameter and nothing changed.
        Assert.IsTrue(ResponseText.Contains('UnknownParameter'), ResponseText);
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>A negative target is refused like the page does.</summary>
    [Test]
    procedure Adjust_NegativeTarget_Refused()
    var
        ProductionOrder: Record "Production Order";
        EntriesBefore: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A production order with WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        EntriesBefore := EntryCount(ProductionOrder);
        // [WHEN] The target is below zero.
        ResponseText := RunText(RequestFor(ProductionOrder, -1));
        // [THEN] The call is refused and nothing changed.
        Assert.IsTrue(ResponseText.Contains('"status":"Error"'), ResponseText);
        Assert.IsTrue(ResponseText.Contains('must not be negative'), ResponseText);
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>A target above the production order line quantity is refused like the page does.</summary>
    [Test]
    procedure Adjust_TargetAboveLineQuantity_Refused()
    var
        ProductionOrder: Record "Production Order";
        EntriesBefore: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A production order of 10 with WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        EntriesBefore := EntryCount(ProductionOrder);
        // [WHEN] The target is 11.
        ResponseText := RunText(RequestFor(ProductionOrder, 11));
        // [THEN] The call is refused with the line quantity and nothing changed.
        Assert.IsTrue(ResponseText.Contains('PreconditionFailed'), ResponseText);
        Assert.IsTrue(ResponseText.Contains('must not exceed'), ResponseText);
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>A production order without WIP ledger entries is refused like the page does.</summary>
    [Test]
    procedure Adjust_NoLedgerEntries_Refused()
    var
        ProductionOrder: Record "Production Order";
        ResponseText: Text;
    begin
        // [GIVEN] A released production order that has no WIP ledger entries.
        CreateOrder(ProductionOrder, 10);
        // [WHEN] An adjustment is requested.
        ResponseText := RunText(RequestFor(ProductionOrder, 3));
        // [THEN] The call is refused.
        Assert.IsTrue(ResponseText.Contains('PreconditionFailed'), ResponseText);
        Assert.IsTrue(ResponseText.Contains('no WIP quantities to adjust'), ResponseText);
        Assert.AreEqual(0, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>A request that matches two operations is refused instead of guessing.</summary>
    [Test]
    procedure Adjust_TwoOperations_AmbiguousRefused()
    var
        ProductionOrder: Record "Production Order";
        EntriesBefore: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] WIP at operations 10 and 20.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        InsertWIP(ProductionOrder, '20', 3);
        EntriesBefore := EntryCount(ProductionOrder);
        // [WHEN] The request names no operation.
        ResponseText := RunText(RequestFor(ProductionOrder, 2));
        // [THEN] The call is refused and nothing changed.
        Assert.IsTrue(ResponseText.Contains('more than one WIP quantity'), ResponseText);
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>The operation filter picks one of two operations.</summary>
    [Test]
    procedure Adjust_OperationFilter_AdjustsOnlyThatOperation()
    var
        ProductionOrder: Record "Production Order";
        ResponseText: Text;
    begin
        // [GIVEN] WIP of 6 at operation 10 and 3 at operation 20.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        InsertWIP(ProductionOrder, '20', 3);
        // [WHEN] Operation 20 is set to 1.
        ResponseText := RunText(StrSubstNo('{"prodOrderNo":"%1","operationNo":"20","newQuantityBase":1}', ProductionOrder."No."));
        // [THEN] Only operation 20 changed.
        Assert.IsTrue(ResponseText.Contains('"entriesCreated":1'), ResponseText);
        Assert.AreEqual(1, OperationQuantity(ProductionOrder, '20'), 'Operation 20');
        Assert.AreEqual(6, OperationQuantity(ProductionOrder, '10'), 'Operation 10 must be unchanged');
    end;

    /// <summary>A caller without the Bifrost permission set is refused.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Adjust_LowerPermissions_NoSubcontractingRights_Refused()
    var
        ProductionOrder: Record "Production Order";
        Runner: Codeunit "Sub WIP Adj Run ori";
        EntriesBefore: Integer;
        Ran: Boolean;
    begin
        // [GIVEN] Business permissions without any Subcontracting permission set.
        LibraryLowerPermissions.SetOutsideO365Scope();
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        EntriesBefore := EntryCount(ProductionOrder);
        Runner.SetRequest(RequestFor(ProductionOrder, 2));
        Commit();
        LibraryLowerPermissions.StartLoggingNAVPermissions();
        LibraryLowerPermissions.SetO365Basic();
        Assert.IsTrue(LibraryLowerPermissions.HasChangedPermissions(), 'The permission mock must replace SUPER before the refusal check.');
        // [WHEN] The user adjusts the WIP quantity.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        LibraryLowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The dispatcher answers PermissionDenied and nothing is inserted.
        Assert.IsTrue(Ran, 'A missing permission must be a refusal, not a platform error.');
        Assert.IsTrue(Runner.GetResponse().Contains('PermissionDenied'), Runner.GetResponse());
        Assert.AreEqual(EntriesBefore, EntryCount(ProductionOrder), 'A refusal must not insert entries.');
    end;

    /// <summary>Message type and page 20561 produce the same entry for a positive adjustment.</summary>
    [Test]
    [HandlerFunctions('AdjustmentPageHandler')]
    procedure PageParity_Positive()
    begin
        CompareWithPage(4, 7);
    end;

    /// <summary>Message type and page 20561 produce the same entry for a negative adjustment.</summary>
    [Test]
    [HandlerFunctions('AdjustmentPageHandler')]
    procedure PageParity_Negative()
    begin
        CompareWithPage(6, 2);
    end;

    /// <summary>Message type and page 20561 both insert nothing for a no-op.</summary>
    [Test]
    [HandlerFunctions('AdjustmentPageHandler')]
    procedure PageParity_NoOp()
    begin
        CompareWithPage(5, 5);
    end;

    [ModalPageHandler]
    procedure AdjustmentPageHandler(var WIPAdjustment: TestPage "Subc. WIP Adjustment")
    begin
        if PageSetsQuantity then
            WIPAdjustment."New Quantity (Base)".SetValue(PageTargetQuantity);
        WIPAdjustment.OK().Invoke();
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in English.</summary>
    [Test]
    procedure Adjust_WrongJsonType_Refused_English()
    begin
        CheckAdjustJsonTypes(1033);
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Adjust_WrongJsonType_Refused_Icelandic()
    begin
        CheckAdjustJsonTypes(1039);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in English.</summary>
    [Test]
    procedure Adjust_NullKey_Refused_English()
    begin
        CheckAdjustNullKeys(1033);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Adjust_NullKey_Refused_Icelandic()
    begin
        CheckAdjustNullKeys(1039);
    end;

    /// <summary>Issue #82: an empty document number stays a missing value, and an empty operation still selects a blank operation.</summary>
    [Test]
    procedure Adjust_EmptyOptionalText_BehavesAsBefore()
    var
        ProductionOrder: Record "Production Order";
        Response: JsonObject;
    begin
        // [GIVEN] A released production order of 10 with 6 in WIP on operation 10.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        // [WHEN] The document number is empty. [THEN] It is refused as missing.
        AssertAdjustRefused(ProductionOrder, StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":4,"documentNo":""}', ProductionOrder."No."), 'MissingParameter', 'documentNo', MissingNextStep(1033), 1033);
        // [WHEN] The operation is empty. [THEN] No WIP entry has a blank operation, so nothing is adjusted.
        Response := RunInLanguage(StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":4,"operationNo":""}', ProductionOrder."No."), 1033);
        Assert.AreEqual('PreconditionFailed', TextOf(Response, 'code'), Format(Response));
        Assert.AreEqual(6, CurrentQuantity(ProductionOrder), 'The WIP quantity should not change.');
    end;

    local procedure CompareWithPage(CurrentQty: Decimal; TargetQty: Decimal)
    var
        PageOrder: Record "Production Order";
        MessageOrder: Record "Production Order";
        PageEntry: Record "Subcontractor WIP Ledger Entry";
        MessageEntry: Record "Subcontractor WIP Ledger Entry";
        WIPAdjustment: Page "Subc. WIP Adjustment";
        ResponseText: Text;
    begin
        // [GIVEN] Two production orders with identical WIP.
        CreateOrderWithWIP(PageOrder, 10, CurrentQty);
        CreateOrderWithWIP(MessageOrder, 10, CurrentQty);
        // [WHEN] One is adjusted through the Microsoft page and the other through the message type.
        PageEntry.SetRange("Prod. Order Status", PageOrder.Status);
        PageEntry.SetRange("Prod. Order No.", PageOrder."No.");
        WIPAdjustment.SetWIPLedgerEntry(PageEntry);
        WIPAdjustment.SetDocumentNo('PARITY');
        PageTargetQuantity := TargetQty;
        PageSetsQuantity := TargetQty <> CurrentQty;
        WIPAdjustment.RunModal();
        ResponseText := RunText(StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":%2,"documentNo":"PARITY"}', MessageOrder."No.", Format(TargetQty, 0, 9)));
        // [THEN] Both produced the same adjustment entries.
        Assert.IsTrue(ResponseText.Contains('"status":"Success"'), ResponseText);
        Assert.AreEqual(AdjustmentCount(PageOrder), AdjustmentCount(MessageOrder), 'Number of adjustment entries');
        Assert.AreEqual(TargetQty, CurrentQuantity(PageOrder), 'Page result');
        Assert.AreEqual(CurrentQuantity(PageOrder), CurrentQuantity(MessageOrder), 'Resulting WIP quantity');
        if TargetQty = CurrentQty then
            exit;
        FindAdjustment(PageOrder, PageEntry);
        FindAdjustment(MessageOrder, MessageEntry);
        Assert.AreEqual(PageEntry."Quantity (Base)", MessageEntry."Quantity (Base)", 'Quantity (Base)');
        Assert.AreEqual(PageEntry."Entry Type", MessageEntry."Entry Type", 'Entry Type');
        Assert.AreEqual(PageEntry."Document Type", MessageEntry."Document Type", 'Document Type');
        Assert.AreEqual(PageEntry."Document No.", MessageEntry."Document No.", 'Document No.');
        Assert.AreEqual(PageEntry."Document Line No.", MessageEntry."Document Line No.", 'Document Line No.');
        Assert.AreEqual(PageEntry."Posting Date", MessageEntry."Posting Date", 'Posting Date');
        Assert.AreEqual(PageEntry."Item No.", MessageEntry."Item No.", 'Item No.');
        Assert.AreEqual(PageEntry."Variant Code", MessageEntry."Variant Code", 'Variant Code');
        Assert.AreEqual(PageEntry."Location Code", MessageEntry."Location Code", 'Location Code');
        Assert.AreEqual(PageEntry."Base Unit of Measure", MessageEntry."Base Unit of Measure", 'Base Unit of Measure');
        Assert.AreEqual(PageEntry."Prod. Order Line No.", MessageEntry."Prod. Order Line No.", 'Prod. Order Line No.');
        Assert.AreEqual(PageEntry."Routing No.", MessageEntry."Routing No.", 'Routing No.');
        Assert.AreEqual(PageEntry."Routing Reference No.", MessageEntry."Routing Reference No.", 'Routing Reference No.');
        Assert.AreEqual(PageEntry."Operation No.", MessageEntry."Operation No.", 'Operation No.');
        Assert.AreEqual(PageEntry."Work Center No.", MessageEntry."Work Center No.", 'Work Center No.');
        Assert.AreEqual(PageEntry.Description, MessageEntry.Description, 'Description');
        Assert.AreEqual(PageEntry."In Transit", MessageEntry."In Transit", 'In Transit');
    end;

    local procedure CreateOrder(var ProductionOrder: Record "Production Order"; Quantity: Decimal)
    var
        Item: Record Item;
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        if SharedItemNo = '' then begin
            LibraryInventory.CreateItem(Item);
            SharedItemNo := Item."No.";
        end;
        Item.Get(SharedItemNo);
        LibraryManufacturing.CreateAndRefreshProductionOrder(
            ProductionOrder, Enum::"Production Order Status"::Released, Enum::"Prod. Order Source Type"::Item, Item."No.", Quantity);
    end;

    local procedure CreateOrderWithWIP(var ProductionOrder: Record "Production Order"; Quantity: Decimal; WIPQuantity: Decimal)
    begin
        CreateOrder(ProductionOrder, Quantity);
        InsertWIP(ProductionOrder, '10', WIPQuantity);
    end;

    local procedure InsertWIP(ProductionOrder: Record "Production Order"; OperationNo: Code[10]; Quantity: Decimal)
    var
        ProdOrderLine: Record "Prod. Order Line";
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
    begin
        ProdOrderLine.SetRange(Status, ProductionOrder.Status);
        ProdOrderLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        ProdOrderLine.FindFirst();
        WIPLedgerEntry.Init();
        WIPLedgerEntry."Entry No." := WIPLedgerEntry.GetNextEntryNo();
        WIPLedgerEntry."Item No." := ProdOrderLine."Item No.";
        WIPLedgerEntry."Posting Date" := WorkDate();
        WIPLedgerEntry."Entry Type" := WIPLedgerEntry."Entry Type"::"Positive Adjustment";
        WIPLedgerEntry."Document Type" := WIPLedgerEntry."Document Type"::"Adjustment (Manual)";
        WIPLedgerEntry."Document No." := ProductionOrder."No.";
        WIPLedgerEntry."Quantity (Base)" := Quantity;
        WIPLedgerEntry."Base Unit of Measure" := ProdOrderLine."Unit of Measure Code";
        WIPLedgerEntry."Prod. Order Status" := ProductionOrder.Status;
        WIPLedgerEntry."Prod. Order No." := ProductionOrder."No.";
        WIPLedgerEntry."Prod. Order Line No." := ProdOrderLine."Line No.";
        WIPLedgerEntry."Operation No." := OperationNo;
        WIPLedgerEntry.Insert();
    end;

    local procedure RequestFor(ProductionOrder: Record "Production Order"; Target: Decimal): Text
    begin
        exit(StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":%2}', ProductionOrder."No.", Format(Target, 0, 9)));
    end;

    local procedure WIPFilter(ProductionOrder: Record "Production Order"; var WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry")
    begin
        WIPLedgerEntry.SetRange("Prod. Order Status", ProductionOrder.Status);
        WIPLedgerEntry.SetRange("Prod. Order No.", ProductionOrder."No.");
    end;

    local procedure EntryCount(ProductionOrder: Record "Production Order"): Integer
    var
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
    begin
        WIPFilter(ProductionOrder, WIPLedgerEntry);
        exit(WIPLedgerEntry.Count());
    end;

    local procedure AdjustmentCount(ProductionOrder: Record "Production Order"): Integer
    var
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
    begin
        WIPFilter(ProductionOrder, WIPLedgerEntry);
        WIPLedgerEntry.SetRange("Document No.", 'PARITY');
        exit(WIPLedgerEntry.Count());
    end;

    local procedure CurrentQuantity(ProductionOrder: Record "Production Order"): Decimal
    var
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
    begin
        WIPFilter(ProductionOrder, WIPLedgerEntry);
        WIPLedgerEntry.SetRange("Operation No.", '10');
        WIPLedgerEntry.CalcSums("Quantity (Base)");
        exit(WIPLedgerEntry."Quantity (Base)");
    end;

    local procedure OperationQuantity(ProductionOrder: Record "Production Order"; OperationNo: Code[10]): Decimal
    var
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
    begin
        WIPFilter(ProductionOrder, WIPLedgerEntry);
        WIPLedgerEntry.SetRange("Operation No.", OperationNo);
        WIPLedgerEntry.CalcSums("Quantity (Base)");
        exit(WIPLedgerEntry."Quantity (Base)");
    end;

    local procedure FindAdjustment(ProductionOrder: Record "Production Order"; var WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry")
    begin
        WIPLedgerEntry.Reset();
        WIPFilter(ProductionOrder, WIPLedgerEntry);
        WIPLedgerEntry.FindLast();
    end;

    local procedure RunText(RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.WIPLedger.Adjust", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
    end;

    local procedure TextOf(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure IntegerOf(Response: JsonObject; KeyName: Text): Integer
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsInteger());
    end;

    local procedure CheckAdjustJsonTypes(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        OptionalKey: Text;
        InvalidRequest: Text;
    begin
        // [GIVEN] A released production order of 10 with 6 in WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        // [WHEN] The production order number is an object or an array. [THEN] The value is refused as malformed.
        AssertNotText(ProductionOrder, '{"prodOrderNo":{"invalidShape":true},"operationNo":"10","newQuantityBase":4}', 'prodOrderNo', LanguageId);
        AssertNotText(ProductionOrder, StrSubstNo('{"prodOrderNo":["%1"],"operationNo":"10","newQuantityBase":4}', ProductionOrder."No."), 'prodOrderNo', LanguageId);
        // [WHEN] An optional text key is an object or an array. [THEN] That key is refused instead of ignored.
        foreach OptionalKey in 'operationNo,locationCode,documentNo'.Split(',') do begin
            InvalidRequest := StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":4,"%2":', ProductionOrder."No.", OptionalKey);
            AssertNotText(ProductionOrder, InvalidRequest + '{}}', OptionalKey, LanguageId);
            AssertNotText(ProductionOrder, InvalidRequest + '[]}', OptionalKey, LanguageId);
        end;
        // [WHEN] A number key is an object or an array. [THEN] It is refused with the number guidance.
        AssertNotNumber(ProductionOrder, StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":{}}', ProductionOrder."No."), 'newQuantityBase', LanguageId);
        AssertNotNumber(ProductionOrder, StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":[4]}', ProductionOrder."No."), 'newQuantityBase', LanguageId);
        AssertNotNumber(ProductionOrder, StrSubstNo('{"prodOrderNo":"%1","newQuantityBase":4,"prodOrderLineNo":{}}', ProductionOrder."No."), 'prodOrderLineNo', LanguageId);
        // [WHEN] A required key is absent or empty. [THEN] It is still a missing key.
        AssertAdjustRefused(ProductionOrder, '{"operationNo":"10","newQuantityBase":4}', 'MissingParameter', 'prodOrderNo', MissingNextStep(LanguageId), LanguageId);
        AssertAdjustRefused(ProductionOrder, '{"prodOrderNo":"","newQuantityBase":4}', 'MissingParameter', 'prodOrderNo', MissingNextStep(LanguageId), LanguageId);
        AssertAdjustRefused(ProductionOrder, StrSubstNo('{"prodOrderNo":"%1"}', ProductionOrder."No."), 'MissingParameter', 'newQuantityBase', MissingNextStep(LanguageId), LanguageId);
        // [WHEN] A value is too long. [THEN] The next step asks for a correction.
        AssertAdjustRefused(ProductionOrder, '{"prodOrderNo":"123456789012345678901","newQuantityBase":4}', 'InvalidParameterFormat', 'prodOrderNo', CorrectNextStep(LanguageId), LanguageId);
        // [WHEN] The production order number is a number. [THEN] It is read as text, as before.
        Assert.AreEqual('RecordNotFound', TextOf(RunInLanguage('{"prodOrderNo":987654321,"newQuantityBase":4}', LanguageId), 'code'), 'A number is read as its text.');
    end;

    local procedure AssertNotText(ProductionOrder: Record "Production Order"; RequestText: Text; KeyName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
    begin
        Response := AssertAdjustRefused(ProductionOrder, RequestText, 'InvalidParameterFormat', KeyName, CorrectNextStep(LanguageId), LanguageId);
        Assert.AreEqual(NotTextMessage(KeyName, LanguageId), TextOf(Response, 'error'), 'The message names the wrong type.');
        Assert.AreEqual(ExpectedString(LanguageId), TextOf(Response, 'expected'), 'The refusal says what is expected.');
    end;

    local procedure AssertNotNumber(ProductionOrder: Record "Production Order"; RequestText: Text; KeyName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
        ExpectedMessage: Text;
        ExpectedNextStep: Text;
    begin
        ExpectedMessage := KeyName + ' must be a number.';
        ExpectedNextStep := 'Send a number, for example 3 or 2.5.';
        if LanguageId = 1039 then begin
            ExpectedMessage := KeyName + ' verður að vera tala.';
            ExpectedNextStep := 'Sendu tölu, til dæmis 3 eða 2.5.';
        end;
        Response := AssertAdjustRefused(ProductionOrder, RequestText, 'InvalidParameterFormat', KeyName, ExpectedNextStep, LanguageId);
        Assert.AreEqual(ExpectedMessage, TextOf(Response, 'error'), 'The message names the wrong type.');
    end;

    local procedure CheckAdjustNullKeys(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        KeyName: Text;
    begin
        // [GIVEN] A released production order of 10 with 6 in WIP.
        CreateOrderWithWIP(ProductionOrder, 10, 6);
        // [WHEN] One key is null in an otherwise valid request. [THEN] It is refused with the guidance of its type.
        foreach KeyName in 'prodOrderNo,operationNo,locationCode,documentNo'.Split(',') do
            AssertNullRefused(ProductionOrder, KeyName, NotTextMessage(KeyName, LanguageId), ExpectedString(LanguageId), CorrectNextStep(LanguageId), LanguageId);
        foreach KeyName in 'newQuantityBase,prodOrderLineNo'.Split(',') do
            if LanguageId = 1039 then
                AssertNullRefused(ProductionOrder, KeyName, KeyName + ' verður að vera tala.', 'A number', 'Sendu tölu, til dæmis 3 eða 2.5.', LanguageId)
            else
                AssertNullRefused(ProductionOrder, KeyName, KeyName + ' must be a number.', 'A number', 'Send a number, for example 3 or 2.5.', LanguageId);
        if LanguageId = 1039 then
            AssertNullRefused(ProductionOrder, 'inTransit', 'inTransit verður að vera true eða false.', 'true or false', 'Sendu true eða false.', LanguageId)
        else
            AssertNullRefused(ProductionOrder, 'inTransit', 'inTransit must be true or false.', 'true or false', 'Send true or false.', LanguageId);
        AssertNullRefused(ProductionOrder, 'postingDate', DateMessage('postingDate', LanguageId), 'yyyy-mm-dd', DateNextStep(LanguageId), LanguageId);
    end;

    local procedure AssertNullRefused(ProductionOrder: Record "Production Order"; KeyName: Text; ExpectedMessage: Text; ExpectedValue: Text; ExpectedNextStep: Text; LanguageId: Integer)
    begin
        AssertNullTexts(RunInLanguage(NullRequest(RequestFor(ProductionOrder, 4), KeyName), LanguageId), KeyName, ExpectedMessage, ExpectedValue, ExpectedNextStep);
        Assert.AreEqual(1, EntryCount(ProductionOrder), 'A refusal must not insert WIP entries.');
        Assert.AreEqual(6, CurrentQuantity(ProductionOrder), 'A refusal must not change the WIP quantity.');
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

    local procedure AssertAdjustRefused(ProductionOrder: Record "Production Order"; RequestText: Text; ExpectedCode: Text; KeyName: Text; ExpectedNextStep: Text; LanguageId: Integer) Response: JsonObject
    begin
        Response := RunInLanguage(RequestText, LanguageId);
        AssertRefusal(Response, ExpectedCode, KeyName, ExpectedNextStep);
        Assert.AreEqual(1, EntryCount(ProductionOrder), 'A refusal must not insert WIP entries.');
        Assert.AreEqual(6, CurrentQuantity(ProductionOrder), 'A refusal must not change the WIP quantity.');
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
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.WIPLedger.Adjust", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher returns JSON: ' + ResponseText);
    end;
}
