namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;

/// <summary>Own-data fixture creation and cleanup shared by native and MCP tests.</summary>
codeunit 97361 "Sub WIP Test Data ori"
{
    /// <summary>Seeds one owned finished order, its line and optional WIP entries.</summary>
    procedure Seed(OrderNo: Code[20]; WithWIP: Boolean)
    var
        Order: Record "Production Order";
        Line: Record "Prod. Order Line";
        Item: Record Item;
        Adjustment: Record "Inventory Adjmt. Entry (Order)";
        Entry: Record "Subcontractor WIP Ledger Entry";
        NextEntryNo: Integer;
        Index: Integer;
    begin
        Cleanup(OrderNo);
        Item."No." := OrderNo;
        Item.Description := 'X Issue 16 test item';
        Item.Insert();
        Order.Status := Order.Status::Finished;
        Order."No." := OrderNo;
        Order.Description := 'X Issue 16 finished order';
        Order.Insert();
        Line.Status := Order.Status;
        Line."Prod. Order No." := OrderNo;
        Line."Line No." := 10000;
        Line."Item No." := Item."No.";
        Line.Quantity := 1;
        Line."Finished Quantity" := 1;
        Line.Insert();
        Adjustment."Order Type" := Adjustment."Order Type"::Production;
        Adjustment."Order No." := OrderNo;
        Adjustment."Order Line No." := 10000;
        Adjustment."Is Finished" := true;
        Adjustment.Insert();
        if not WithWIP then
            exit;
        Entry.LockTable();
        if Entry.FindLast() then
            NextEntryNo := Entry."Entry No.";
        for Index := 1 to 2 do begin
            Entry.Init();
            Entry."Entry No." := NextEntryNo + Index;
            Entry."Prod. Order No." := OrderNo;
            Entry."Prod. Order Status" := Order.Status;
            Entry."Prod. Order Line No." := Line."Line No.";
            Entry."Item No." := Item."No.";
            Entry."Quantity (Base)" := 2.5;
            Entry.Insert();
        end;
    end;

    /// <summary>Removes only records belonging to the supplied test order.</summary>
    procedure Cleanup(OrderNo: Code[20])
    var
        Order: Record "Production Order";
        Line: Record "Prod. Order Line";
        Item: Record Item;
        Adjustment: Record "Inventory Adjmt. Entry (Order)";
        Entry: Record "Subcontractor WIP Ledger Entry";
    begin
        Entry.SetRange("Prod. Order No.", OrderNo);
        Entry.DeleteAll();
        Line.SetRange("Prod. Order No.", OrderNo);
        Line.DeleteAll();
        Order.SetRange("No.", OrderNo);
        Order.DeleteAll();
        Adjustment.SetRange("Order Type", Adjustment."Order Type"::Production);
        Adjustment.SetRange("Order No.", OrderNo);
        Adjustment.DeleteAll();
        if Item.Get(OrderNo) then
            Item.Delete();
    end;

}
