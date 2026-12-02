namespace Origo.Bifrost.Subcontracting;

using Microsoft.Manufacturing.Document;

/// <summary>Suppresses document display only while reopening the selected production order.</summary>
codeunit 10036962 "Sub WIP Reopen Events ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        OrderId: Guid;

    /// <summary>Binds document suppression to one finished order.</summary>
    internal procedure SetOrder(ProductionOrder: Record "Production Order")
    begin
        OrderId := ProductionOrder.SystemId;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Prod. Order Status Management", OnBeforeShowReleasedProdOrderDocument, '', false, false)]
    local procedure SkipDocument(var ProductionOrder: Record "Production Order"; var IsHandled: Boolean)
    begin
        if ProductionOrder.SystemId = OrderId then
            IsHandled := true;
    end;
}
