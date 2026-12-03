namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;

/// <summary>Bounded issue-5 demo fixture with symmetric MCP seed and cleanup triggers.</summary>
table 97344 "Sub Show Card Fixture ori"
{
    DataClassification = SystemMetadata;
    Caption = 'ShowCard MCP fixture', Locked = true;
    fields
    {
        field(1; Code; Code[10])
        {
            Caption = 'Code', Locked = true;
        }
        field(2; "Line SystemId"; Guid)
        {
            Caption = 'Line SystemId', Locked = true;
            Editable = false;
        }
    }
    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    trigger OnInsert()
    var
        Line: Record "Requisition Line";
        Item: Record Item;
        WorkCenter: Record "Work Center";
        WorksheetTemplate: Record "Req. Wksh. Template";
        Batch: Record "Requisition Wksh. Name";
        ProductionOrder: Record "Production Order";
        OrderLine: Record "Prod. Order Line";
        Routing: Record "Prod. Order Routing Line";
    begin
        CheckCode();
        WorksheetTemplate.Name := Code;
        WorksheetTemplate.Type := WorksheetTemplate.Type::Subcontracting;
        WorksheetTemplate.Insert();
        Batch."Worksheet Template Name" := Code;
        Batch.Name := Code;
        Batch.Insert();
        Item."No." := Code;
        Item.Description := 'X ShowCard demo item';
        Item."Base Unit of Measure" := 'PCS';
        Item."Replenishment System" := Item."Replenishment System"::"Prod. Order";
        Item."Routing No." := Code;
        Item.Insert();
        WorkCenter."No." := Code;
        WorkCenter.Name := 'X ShowCard subcontractor center';
        WorkCenter."Subcontractor No." := Code;
        WorkCenter."Direct Unit Cost" := 14.25;
        WorkCenter."Unit Cost" := 17.5;
        WorkCenter.Insert();
        ProductionOrder.Status := ProductionOrder.Status::Released;
        ProductionOrder."No." := Code;
        ProductionOrder.Description := 'X ShowCard demo production order';
        ProductionOrder.Insert();
        OrderLine.Status := ProductionOrder.Status;
        OrderLine."Prod. Order No." := Code;
        OrderLine."Line No." := 10000;
        OrderLine."Item No." := Code;
        OrderLine.Quantity := 3;
        OrderLine.Insert();
        Routing.Status := ProductionOrder.Status;
        Routing."Prod. Order No." := Code;
        Routing."Routing Reference No." := 10000;
        Routing."Routing No." := Code;
        Routing."Operation No." := '10';
        Routing.Type := Routing.Type::"Work Center";
        Routing."No." := Code;
        Routing.Description := 'X ShowCard demo operation';
        Routing."Setup Time" := 2.5;
        Routing."Run Time" := 8;
        Routing."Starting Date" := DMY2Date(3, 12, 2026);
        Routing."Ending Date" := DMY2Date(4, 12, 2026);
        Routing.Insert();
        Line."Worksheet Template Name" := Code;
        Line."Journal Batch Name" := Code;
        Line."Line No." := 10000;
        Line.Type := Line.Type::Item;
        Line."No." := Code;
        Line.Description := Item.Description;
        Line.Quantity := 3;
        Line."Unit of Measure Code" := 'PCS';
        Line."Due Date" := Routing."Ending Date";
        Line."Prod. Order No." := Code;
        Line."Prod. Order Line No." := 10000;
        Line."Routing Reference No." := 10000;
        Line."Routing No." := Code;
        Line."Operation No." := '10';
        Line."Work Center No." := Code;
        Line."Vendor No." := Code;
        Line."Direct Unit Cost" := 14.25;
        Line.Insert();
        "Line SystemId" := Line.SystemId;
    end;

    trigger OnDelete()
    var
        Line: Record "Requisition Line";
        Item: Record Item;
        WorkCenter: Record "Work Center";
        WorksheetTemplate: Record "Req. Wksh. Template";
        Batch: Record "Requisition Wksh. Name";
        ProductionOrder: Record "Production Order";
        OrderLine: Record "Prod. Order Line";
        Routing: Record "Prod. Order Routing Line";
    begin
        CheckCode();
        Line.SetRange("Worksheet Template Name", Code);
        Line.DeleteAll();
        Routing.SetRange("Prod. Order No.", Code);
        Routing.DeleteAll();
        OrderLine.SetRange("Prod. Order No.", Code);
        OrderLine.DeleteAll();
        ProductionOrder.SetRange("No.", Code);
        ProductionOrder.DeleteAll();
        if Item.Get(Code) then
            Item.Delete();
        if WorkCenter.Get(Code) then
            WorkCenter.Delete();
        if Batch.Get(Code, Code) then
            Batch.Delete();
        if WorksheetTemplate.Get(Code) then
            WorksheetTemplate.Delete();
    end;

    trigger OnRename()
    begin
        Error('ShowCard test fixtures cannot be renamed.');
    end;

    local procedure CheckCode()
    begin
        if not (Code in ['XSC5-MCPEN', 'XSC5-MCPIS']) then
            Error('Only the two issue-5 demo fixture codes are allowed.');
    end;
}
