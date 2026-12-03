namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;

/// <summary>Observes Modify events only while the read acceptance test is bound.</summary>
codeunit 97342 "Sub Show Card Observe ori"
{
    EventSubscriberInstance = Manual;
    var
        Modifications: Integer;

    /// <summary>Returns the observed number of business record modifications.</summary>
    procedure ModifyCount(): Integer
    begin
        exit(Modifications);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Requisition Line", OnBeforeModifyEvent, '', false, false)]
    local procedure OnRequisitionLineModify(var Rec: Record "Requisition Line"; var xRec: Record "Requisition Line"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Modifications += 1;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item", OnBeforeModifyEvent, '', false, false)]
    local procedure OnItemModify(var Rec: Record "Item"; var xRec: Record "Item"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Modifications += 1;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Work Center", OnBeforeModifyEvent, '', false, false)]
    local procedure OnWorkCenterModify(var Rec: Record "Work Center"; var xRec: Record "Work Center"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Modifications += 1;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Prod. Order Routing Line", OnBeforeModifyEvent, '', false, false)]
    local procedure OnProdOrderRoutingLineModify(var Rec: Record "Prod. Order Routing Line"; var xRec: Record "Prod. Order Routing Line"; RunTrigger: Boolean)
    begin
        if not Rec.IsTemporary() then
            Modifications += 1;
    end;
}
