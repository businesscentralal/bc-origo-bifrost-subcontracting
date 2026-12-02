namespace Origo.Bifrost.Subcontracting;

using Microsoft.CRM.Segment;
using Microsoft.CRM.Interaction;
using Microsoft.Purchases.Document;
using Microsoft.Utilities;

/// <summary>
/// Keeps report Subc. Dispatching List read-only while it renders for Subcontracting.DispatchList.Get.
/// Bound manually only around the render: it stops the printed counter, the archive copy, the interaction log and the commit.
/// </summary>
codeunit 10036907 "Sub Disp List Guard ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Purch.Header-Printed", OnBeforeOnRun, '', false, false)]
    local procedure SuppressPrintedCommit(var PurchaseHeader: Record "Purchase Header"; var SuppressCommit: Boolean)
    begin
        SuppressCommit := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Purch.Header-Printed", OnBeforeModify, '', false, false)]
    local procedure KeepPrintedCounter(var PurchaseHeader: Record "Purchase Header")
    begin
        PurchaseHeader."No. Printed" := PurchaseHeader."No. Printed" - 1;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::ArchiveManagement, OnBeforeStorePurchDocument, '', false, false)]
    local procedure SkipArchive(var PurchHeader: Record "Purchase Header"; var IsHandled: Boolean)
    begin
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::SegManagement, OnLogDocumentOnAfterFindInteractTmplCode, '', false, false)]
    local procedure SkipInteractionLog(var InteractTmplCode: Code[10]; var Attachment: Record Attachment; DocumentType: Integer)
    begin
        InteractTmplCode := '';
    end;
}
