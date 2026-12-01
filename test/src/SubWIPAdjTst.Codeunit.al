namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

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
}
