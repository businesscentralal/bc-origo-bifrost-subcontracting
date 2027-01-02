namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;

/// <summary>
/// Sets a new WIP quantity for one released production order operation and creates the adjustment
/// Subcontractor WIP Ledger Entry. The logic mirrors CreateAdjustmentEntries of page Subc. WIP Adjustment (20561),
/// which is local to that page and cannot be called.
/// </summary>
codeunit 10036900 "Sub WIP Adj Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MissingKeyErr: Label 'Provide %1.', Comment = '%1 = request key||is-IS=Tilgreindu %1.';
        TooLongErr: Label '%1 is longer than the %2 characters Business Central allows.', Comment = '%1 = request key, %2 = max length||is-IS=%1 er lengra en þeir %2 stafir sem Business Central leyfir.';
        NotTextErr: Label '%1 must be a text value.', Comment = '%1 = request key||is-IS=%1 verður að vera textagildi.';
        UnknownKeyErr: Label 'Unknown request key %1.', Comment = '%1 = request key||is-IS=Óþekktur beiðnilykill %1.';
        InvalidDateErr: Label '%1 must be a date in yyyy-mm-dd form.', Comment = '%1 = request key||is-IS=%1 verður að vera dagsetning á forminu yyyy-mm-dd.';
        InvalidNumberErr: Label '%1 must be a number.', Comment = '%1 = request key||is-IS=%1 verður að vera tala.';
        InvalidBooleanErr: Label '%1 must be true or false.', Comment = '%1 = request key||is-IS=%1 verður að vera true eða false.';
        ProdOrderMissingErr: Label 'Released production order %1 was not found.', Comment = '%1 = production order number||is-IS=Útgefin framleiðslupöntun %1 fannst ekki.';
        NothingToAdjustErr: Label 'There are no WIP quantities to adjust, because there are no existing ledger entries for the specified source.', Comment = 'is-IS=Engar WIP-magntölur eru til að leiðrétta, því engar færslur eru til fyrir tilgreindan uppruna.';
        AmbiguousErr: Label 'The request matches more than one WIP quantity. Narrow it with prodOrderLineNo, operationNo, locationCode or inTransit.', Comment = 'is-IS=Beiðnin passar við fleiri en eina WIP-magntölu. Þrengdu hana með prodOrderLineNo, operationNo, locationCode eða inTransit.';
        NegativeErr: Label 'New Quantity (Base) must not be negative.', Comment = 'is-IS=Nýtt magn (grunneining) má ekki vera neikvætt.';
        ExceedsErr: Label 'New Quantity (Base) must not exceed the production order line quantity of %1.', Comment = '%1 = production order line quantity (base)||is-IS=Nýtt magn (grunneining) má ekki vera meira en magn framleiðslupöntunarlínu, %1.';
        NoPermissionErr: Label 'User %1 does not have permission to read production orders and lines and to read and insert Subcontractor WIP Ledger Entries, so the WIP quantity cannot be adjusted.', Comment = '%1 = User ID||is-IS=Notandinn %1 hefur ekki heimild til að lesa framleiðslupantanir og línur og lesa og bæta við WIP-færslum undirverktaka, því er ekki hægt að leiðrétta WIP-magnið.';
        NextStepPermissionTxt: Label 'Ask an administrator to assign a permission set that reads production orders and inserts Subcontractor WIP Ledger Entries (for example Subcontract. - Edit) in addition to BIFROST Subc ori.', Comment = 'is-IS=Biddu stjórnanda um að úthluta heimildasamstæðu sem les framleiðslupantanir og bætir við WIP-færslum undirverktaka (til dæmis Subcontract. - Edit) til viðbótar við BIFROST Subc ori.';
        PermissionExpectedTxt: Label 'read permission on production orders and lines and read and insert permission on Subcontractor WIP Ledger Entries', Comment = 'is-IS=lesheimild á framleiðslupantanir og línur og les- og innsetningarheimild á WIP-færslur undirverktaka';
        AtMostTxt: Label 'At most %1 characters', Comment = '%1 = max length||is-IS=Mest %1 stafir';
        NextStepProvideTxt: Label 'Send the key in data and call again.', Comment = 'is-IS=Sendu lykilinn í data og kallaðu aftur.';
        NextStepCorrectTxt: Label 'Correct the value of this key and call again.', Comment = 'is-IS=Leiðréttu gildi þessa lykils og kallaðu aftur.';
        NextStepProdOrderTxt: Label 'Send the number of a released production order that has WIP ledger entries.', Comment = 'is-IS=Sendu númer útgefinnar framleiðslupöntunar sem hefur WIP-færslur.';
        NextStepDateTxt: Label 'Send the date as yyyy-mm-dd.', Comment = 'is-IS=Sendu dagsetninguna sem yyyy-mm-dd.';
        NextStepNumberTxt: Label 'Send a number, for example 3 or 2.5.', Comment = 'is-IS=Sendu tölu, til dæmis 3 eða 2.5.';
        NextStepBooleanTxt: Label 'Send true or false.', Comment = 'is-IS=Sendu true eða false.';
        NextStepNarrowTxt: Label 'Add prodOrderLineNo, operationNo, locationCode or inTransit so that exactly one WIP quantity matches.', Comment = 'is-IS=Bættu við prodOrderLineNo, operationNo, locationCode eða inTransit þannig að nákvæmlega ein WIP-magntala passi.';
        NextStepQuantityTxt: Label 'Send a quantity between 0 and the production order line quantity.', Comment = 'is-IS=Sendu magn á bilinu 0 til magns framleiðslupöntunarlínunnar.';
        ExpectedStringTxt: Label 'A string', Comment = 'is-IS=Strengur';
        DescriptionLbl: Label 'Sets a new WIP quantity for a released production order or one routing operation and creates the adjustment WIP ledger entry.', MaxLength = 250, Comment = 'is-IS=Setur nýtt WIP-magn fyrir útgefna framleiðslupöntun eða eina leiðaraðgerð og býr til leiðréttingarfærslu í WIP-bókinni.';

    /// <summary>Reports that WIP adjustment is available.</summary>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns the WIP ledger entry table this operation writes.</summary>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Subcontractor WIP Ledger Entry");
    end;

    /// <summary>Describes WIP adjustment.</summary>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns search terms for WIP adjustment.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, WIP, work in progress, adjustment, ledger entry, production order, operation', Comment = 'is-IS=undirverktaka, WIP, vinna í gangi, leiðrétting, færsla, framleiðslupöntun, aðgerð';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains the operation when a caller selects it.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Sets the WIP quantity of one production order operation to a target quantity. One adjustment entry is inserted when the target differs from the current quantity.', Comment = 'is-IS=Setur WIP-magn einnar aðgerðar framleiðslupöntunar á markmagn. Ein leiðréttingarfærsla er búin til þegar markmagnið er annað en núverandi magn.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Describes the request envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('description', 'The subject is not used.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Describes the WIP quantity this operation targets.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.prodOrderNo', 'production order number', 'Released production order whose WIP quantity is adjusted.'));
        Target.Add(ContractMgt.TargetEntry('data.prodOrderLineNo', 'production order line number', 'Optional. Narrows the WIP quantity to one production order line.'));
        Target.Add(ContractMgt.TargetEntry('data.operationNo', 'operation number', 'Optional. Narrows the WIP quantity to one routing operation.'));
        Target.Add(ContractMgt.TargetEntry('data.locationCode', 'location code', 'Optional. Narrows the WIP quantity to one location.'));
        Target.Add(ContractMgt.TargetEntry('data.inTransit', 'in transit', 'Optional. Narrows the WIP quantity to in-transit or not in-transit entries.'));
        exit(true);
    end;

    /// <summary>Describes the WIP adjustment parameters.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('prodOrderNo', 'string', true, 'Released production order number.'));
        Parameters.Add(ContractMgt.Parameter('newQuantityBase', 'number', true, 'Target WIP quantity in the base unit of measure. Not negative and not above the production order line quantity (base).'));
        Parameters.Add(ContractMgt.Parameter('prodOrderLineNo', 'integer', false, 'Production order line number filter.'));
        Parameters.Add(ContractMgt.Parameter('operationNo', 'string', false, 'Routing operation number filter.'));
        Parameters.Add(ContractMgt.Parameter('locationCode', 'string', false, 'Location code filter.'));
        Parameters.Add(ContractMgt.Parameter('inTransit', 'boolean', false, 'Filter on in-transit entries.'));
        Parameters.Add(ContractMgt.Parameter('postingDate', 'string', false, 'Posting date of the adjustment entry, yyyy-mm-dd. Defaults to the work date.'));
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', false, 'Document number of the adjustment entry. Defaults to the production order number.'));
        exit(true);
    end;

    /// <summary>Describes the successful response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
    begin
        Fields.Add(NewResponseField('status', 'string', 'Success when the request was processed.'));
        Fields.Add(NewResponseField('prodOrderNo', 'string', 'Production order that was adjusted.'));
        Fields.Add(NewResponseField('previousQuantityBase', 'number', 'WIP quantity (base) before the call.'));
        Fields.Add(NewResponseField('newQuantityBase', 'number', 'Target WIP quantity (base).'));
        Fields.Add(NewResponseField('entriesCreated', 'integer', '1 when an adjustment entry was inserted, 0 when the quantity already matched.'));
        Fields.Add(NewResponseField('entryNo', 'integer', 'Entry number of the adjustment entry. Present only when entriesCreated is 1.'));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Describes refusals for WIP adjustment.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'prodOrderNo or newQuantityBase is missing.', 'Send both keys.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, 'The request contains a key this type does not accept.', 'Remove the key.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key is null or too long, a text key is an object or an array, a number, boolean or date is malformed, or newQuantityBase is negative.', 'Send valid values.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The released production order does not exist.', 'Check the production order number.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'There are no WIP ledger entries for the source, the request matches more than one WIP quantity, or newQuantityBase exceeds the production order line quantity (base).', 'Narrow the request or send a quantity within the line quantity.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read production orders and lines or cannot read and insert Subcontractor WIP Ledger Entries.', 'Ask an administrator for a permission set that grants them, for example Subcontract. - Edit, in addition to BIFROST Subc ori.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central refused the insert.', 'Fix the condition Business Central named. Nothing is changed.'));
        exit(true);
    end;

    /// <summary>Describes the WIP adjustment effect.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('changes', 'Mirrors CreateAdjustmentEntries of page Subc. WIP Adjustment (20561). Inserts at most one Subcontractor WIP Ledger Entry (table 20560) with Insert(true): document type Adjustment (Manual), entry type Positive Adjustment or Negative Adjustment, quantity = target minus current WIP quantity. Contains no Commit().');
        Effect.Add('idempotent', true);
        Effect.Add('idempotentNote', 'Sending the same target again finds the current quantity equal to the target and inserts nothing (entriesCreated 0).');
        Effect.Add('permissionSet', 'BIFROST Subc ori');
        exit(true);
    end;

    /// <summary>Declares no additional metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Declares no related message types.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        exit(false);
    end;

    /// <summary>Describes WIP adjustment in the subcontracting workflow.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Steps: JsonArray;
        WorkflowStep: JsonObject;
    begin
        WorkflowStep.Add('messageType', 'Subcontracting.WIPLedger.Adjust');
        WorkflowStep.Add('purpose', 'Correct the WIP quantity of a subcontracted operation.');
        Steps.Add(WorkflowStep);
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Provides a representative WIP adjustment request and response.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        RequestData: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Example: JsonObject;
    begin
        RequestData.Add('prodOrderNo', '1001');
        RequestData.Add('operationNo', '10');
        RequestData.Add('newQuantityBase', 4);
        Request.Add('type', 'Subcontracting.WIPLedger.Adjust');
        Request.Add('data', RequestData);
        Response.Add('status', 'Success');
        Response.Add('prodOrderNo', '1001');
        Response.Add('previousQuantityBase', 6);
        Response.Add('newQuantityBase', 4);
        Response.Add('entriesCreated', 1);
        Response.Add('entryNo', 25);
        Example.Add('title', 'Reduce the WIP quantity of operation 10 to 4');
        Example.Add('request', Request);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Explains when to adjust WIP.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Sets the WIP quantity of a released production order operation at a subcontractor to a target quantity by inserting one adjustment ledger entry.';
        exit(true);
    end;

    /// <summary>Documents the effect and idempotency of WIP adjustment.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The type mirrors page Subc. WIP Adjustment: it refuses when no WIP ledger entries exist, when the new quantity is negative and when it exceeds the production order line quantity (base). It inserts one Subcontractor WIP Ledger Entry of document type Adjustment (Manual) with quantity target minus current, and contains no Commit(). Sending the same target again inserts nothing, so the call is idempotent. The request must match exactly one WIP quantity; otherwise it is refused and nothing is changed.';
        exit(true);
    end;

    /// <summary>Returns the inbound message direction.</summary>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformAdjust(Rec);
    end;

    /// <summary>Executes this message type through Bifrost Foundation.</summary>
    /// <param name="Argument">The message argument and response record.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        BusinessCentralNextStepTxt: Label 'Correct the standard Business Central error before retrying.', Comment = 'is-IS=Leiðréttu stöðluðu Business Central villuna áður en þú reynir aftur.';
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        Argument.SetErrorContext('', '', BusinessCentralNextStepTxt);
        if Argument."Omit Commit" then
            PerformAdjust(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub WIP Adj Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    local procedure PerformAdjust(var Argument: Record "Message Argument ori")
    var
        ProductionOrder: Record "Production Order";
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
        TempGroup: Record "Subcontractor WIP Ledger Entry" temporary;
        ProdOrderLine: Record "Prod. Order Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        ProdOrderNo: Code[20];
        OperationNo: Code[10];
        LocationCode: Code[10];
        DocumentNo: Code[20];
        LineNo: Integer;
        NewQuantity: Decimal;
        LineValue: Decimal;
        PostingDate: Date;
        InTransit: Boolean;
        HasLine: Boolean;
        HasOperation: Boolean;
        HasLocation: Boolean;
        HasInTransit: Boolean;
        ValueText: Text;
        EntriesCreated: Integer;
        EntryNo: Integer;
        CurrentQuantity: Decimal;
    begin
        RequestJson := Argument.GetRequestJson();
        if not RejectUnknownKeys(Argument, RequestJson) then
            exit;
        if not ReadText(RequestJson, 'prodOrderNo', Argument, MaxStrLen(ProdOrderNo), true, ValueText) then
            exit;
        ProdOrderNo := CopyStr(ValueText, 1, MaxStrLen(ProdOrderNo));
        if not ReadNumber(RequestJson, 'newQuantityBase', Argument, true, NewQuantity) then
            exit;
        HasLine := RequestJson.Contains('prodOrderLineNo');
        if HasLine then begin
            if not ReadNumber(RequestJson, 'prodOrderLineNo', Argument, true, LineValue) then
                exit;
            LineNo := Round(LineValue, 1);
        end;
        HasOperation := RequestJson.Contains('operationNo');
        if HasOperation then begin
            if not ReadText(RequestJson, 'operationNo', Argument, MaxStrLen(OperationNo), false, ValueText) then
                exit;
            OperationNo := CopyStr(ValueText, 1, MaxStrLen(OperationNo));
        end;
        HasLocation := RequestJson.Contains('locationCode');
        if HasLocation then begin
            if not ReadText(RequestJson, 'locationCode', Argument, MaxStrLen(LocationCode), false, ValueText) then
                exit;
            LocationCode := CopyStr(ValueText, 1, MaxStrLen(LocationCode));
        end;
        HasInTransit := RequestJson.Contains('inTransit');
        if HasInTransit then
            if not ReadBoolean(RequestJson, 'inTransit', Argument, InTransit) then
                exit;
        PostingDate := WorkDate();
        if RequestJson.Contains('postingDate') then
            if not ReadDate(RequestJson, 'postingDate', Argument, PostingDate) then
                exit;
        DocumentNo := ProdOrderNo;
        if RequestJson.Contains('documentNo') then begin
            if not ReadText(RequestJson, 'documentNo', Argument, MaxStrLen(DocumentNo), true, ValueText) then
                exit;
            DocumentNo := CopyStr(ValueText, 1, MaxStrLen(DocumentNo));
        end;

        if not (ProductionOrder.ReadPermission() and ProdOrderLine.ReadPermission() and WIPLedgerEntry.ReadPermission() and WIPLedgerEntry.WritePermission()) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(NoPermissionErr, UserId()), '', '', PermissionExpectedTxt, NextStepPermissionTxt);
            exit;
        end;

        ProductionOrder.SetLoadFields(Status, "No.");
        if not ProductionOrder.Get(Enum::"Production Order Status"::Released, ProdOrderNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(ProdOrderMissingErr, ProdOrderNo), 'prodOrderNo', ProdOrderNo, 'A released production order', NextStepProdOrderTxt);
            exit;
        end;

        WIPLedgerEntry.SetRange("Prod. Order Status", Enum::"Production Order Status"::Released);
        WIPLedgerEntry.SetRange("Prod. Order No.", ProdOrderNo);
        if HasLine then
            WIPLedgerEntry.SetRange("Prod. Order Line No.", LineNo);
        if HasOperation then
            WIPLedgerEntry.SetRange("Operation No.", OperationNo);
        if HasLocation then
            WIPLedgerEntry.SetRange("Location Code", LocationCode);
        if HasInTransit then
            WIPLedgerEntry.SetRange("In Transit", InTransit);
        if not BuildGroups(WIPLedgerEntry, TempGroup) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NothingToAdjustErr, 'prodOrderNo', ProdOrderNo, 'A production order with WIP ledger entries', NextStepProdOrderTxt);
            exit;
        end;
        if TempGroup.Count() > 1 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, AmbiguousErr, 'prodOrderNo', ProdOrderNo, 'A request that matches exactly one WIP quantity', NextStepNarrowTxt);
            exit;
        end;
        TempGroup.FindFirst();
        CurrentQuantity := TempGroup."Quantity (Base)";

        if NewQuantity < 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, NegativeErr, 'newQuantityBase', Format(NewQuantity, 0, 9), 'A quantity of 0 or more', NextStepQuantityTxt);
            exit;
        end;
        ProdOrderLine.SetLoadFields("Quantity (Base)");
        ProdOrderLine.Get(TempGroup."Prod. Order Status", TempGroup."Prod. Order No.", TempGroup."Prod. Order Line No.");
        if NewQuantity > ProdOrderLine."Quantity (Base)" then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ExceedsErr, ProdOrderLine."Quantity (Base)"), 'newQuantityBase', Format(NewQuantity, 0, 9), 'At most the line quantity', NextStepQuantityTxt);
            exit;
        end;

        if NewQuantity <> CurrentQuantity then begin
            EntryNo := InsertAdjustment(TempGroup, NewQuantity, PostingDate, DocumentNo);
            EntriesCreated := 1;
        end;

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('prodOrderNo', ProdOrderNo);
        ResponseJson.Add('previousQuantityBase', CurrentQuantity);
        ResponseJson.Add('newQuantityBase', NewQuantity);
        ResponseJson.Add('entriesCreated', EntriesCreated);
        if EntriesCreated > 0 then
            ResponseJson.Add('entryNo', EntryNo);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    /// <summary>Aggregates the filtered entries per source like SetWIPLedgerEntry of page 20561.</summary>
    local procedure BuildGroups(var WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry"; var TempGroup: Record "Subcontractor WIP Ledger Entry" temporary): Boolean
    var
        Item: Record Item;
        EntrySeq: Integer;
    begin
        if not WIPLedgerEntry.FindSet() then
            exit(false);
        EntrySeq := 1;
        repeat
            TempGroup.SetRange("Prod. Order Line No.", WIPLedgerEntry."Prod. Order Line No.");
            TempGroup.SetRange("Routing Reference No.", WIPLedgerEntry."Routing Reference No.");
            TempGroup.SetRange("Routing No.", WIPLedgerEntry."Routing No.");
            TempGroup.SetRange("Operation No.", WIPLedgerEntry."Operation No.");
            TempGroup.SetRange("Location Code", WIPLedgerEntry."Location Code");
            TempGroup.SetRange("In Transit", WIPLedgerEntry."In Transit");
            TempGroup.SetRange("Item No.", WIPLedgerEntry."Item No.");
            TempGroup.SetRange("Variant Code", WIPLedgerEntry."Variant Code");
            if TempGroup.FindFirst() then begin
                TempGroup."Quantity (Base)" += WIPLedgerEntry."Quantity (Base)";
                TempGroup.Modify();
            end else begin
                TempGroup.Init();
                TempGroup.TransferFields(WIPLedgerEntry);
                TempGroup."Entry No." := EntrySeq;
                TempGroup."Document Line No." := 0;
                TempGroup."In Transit" := WIPLedgerEntry."In Transit";
                TempGroup."Quantity (Base)" := WIPLedgerEntry."Quantity (Base)";
                Item.SetLoadFields("Base Unit of Measure");
                if Item.Get(WIPLedgerEntry."Item No.") then
                    TempGroup."Base Unit of Measure" := Item."Base Unit of Measure";
                TempGroup.Insert();
                EntrySeq += 1;
            end;
        until WIPLedgerEntry.Next() = 0;
        TempGroup.Reset();
        exit(true);
    end;

    local procedure InsertAdjustment(var Group: Record "Subcontractor WIP Ledger Entry"; TargetQty: Decimal; PostingDate: Date; DocumentNo: Code[20]): Integer
    var
        WIPLedgerEntry: Record "Subcontractor WIP Ledger Entry";
        AdjEntryType: Enum "WIP Ledger Entry Type";
    begin
        WIPLedgerEntry.Init();
        WIPLedgerEntry.TransferFields(Group);
        WIPLedgerEntry."Entry No." := WIPLedgerEntry.GetNextEntryNo();
        WIPLedgerEntry."Posting Date" := PostingDate;
        WIPLedgerEntry."Document Type" := Enum::"WIP Document Type"::"Adjustment (Manual)";
        WIPLedgerEntry."Document No." := DocumentNo;
        WIPLedgerEntry."Quantity (Base)" := TargetQty - Group."Quantity (Base)";
        if WIPLedgerEntry."Quantity (Base)" >= 0 then
            WIPLedgerEntry."Entry Type" := AdjEntryType::"Positive Adjustment"
        else
            WIPLedgerEntry."Entry Type" := AdjEntryType::"Negative Adjustment";
        WIPLedgerEntry.Insert(true);
        exit(WIPLedgerEntry."Entry No.");
    end;

    local procedure NewResponseField(FieldName: Text; FieldType: Text; FieldDescription: Text) Result: JsonObject
    begin
        Result.Add('name', FieldName);
        Result.Add('type', FieldType);
        Result.Add('description', FieldDescription);
    end;

    local procedure RejectUnknownKeys(var Argument: Record "Message Argument ori"; RequestJson: JsonObject): Boolean
    var
        Keys: List of [Text];
        KeyName: Text;
    begin
        Keys := RequestJson.Keys();
        foreach KeyName in Keys do
            if not IsKnownKey(KeyName) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, StrSubstNo(UnknownKeyErr, KeyName), KeyName, '', 'One of the documented keys', NextStepProvideTxt);
                exit(false);
            end;
        exit(true);
    end;

    local procedure IsKnownKey(KeyName: Text): Boolean
    begin
        exit((KeyName = 'prodOrderNo') or (KeyName = 'newQuantityBase') or (KeyName = 'prodOrderLineNo') or (KeyName = 'operationNo') or
          (KeyName = 'locationCode') or (KeyName = 'inTransit') or (KeyName = 'postingDate') or (KeyName = 'documentNo'));
    end;

    local procedure ReadText(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; MaxLength: Integer; Required: Boolean; var Result: Text): Boolean
    var
        Token: JsonToken;
        Value: Text;
    begin
        if not RequestJson.Get(KeyName, Token) then begin
            if Required then
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', 'A non-empty string', NextStepProvideTxt);
            exit(not Required);
        end;
        if not Token.IsValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectedStringTxt, NextStepCorrectTxt);
            exit(false);
        end;
        if Token.AsValue().IsNull() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectedStringTxt, NextStepCorrectTxt);
            exit(false);
        end;
        Value := Token.AsValue().AsText();
        if (Value = '') and Required then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', 'A non-empty string', NextStepProvideTxt);
            exit(false);
        end;
        if StrLen(Value) > MaxLength then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TooLongErr, KeyName, MaxLength), KeyName, CopyStr(Value, 1, 80), StrSubstNo(AtMostTxt, MaxLength), NextStepCorrectTxt);
            exit(false);
        end;
        Result := Value;
        exit(true);
    end;

    local procedure ReadNumber(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; Required: Boolean; var Result: Decimal): Boolean
    var
        Token: JsonToken;
    begin
        if not RequestJson.Get(KeyName, Token) then begin
            if Required then
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', 'A number', NextStepProvideTxt);
            exit(not Required);
        end;
        if not Token.IsValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidNumberErr, KeyName), KeyName, '', 'A number', NextStepNumberTxt);
            exit(false);
        end;
        if Token.AsValue().IsNull() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidNumberErr, KeyName), KeyName, '', 'A number', NextStepNumberTxt);
            exit(false);
        end;
        if Evaluate(Result, Token.AsValue().AsText(), 9) then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidNumberErr, KeyName), KeyName, CopyStr(Token.AsValue().AsText(), 1, 80), 'A number', NextStepNumberTxt);
        exit(false);
    end;

    local procedure ReadBoolean(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; var Result: Boolean): Boolean
    var
        Token: JsonToken;
    begin
        if RequestJson.Get(KeyName, Token) and Token.IsValue() then
            if not Token.AsValue().IsNull() then
                if Evaluate(Result, Token.AsValue().AsText(), 9) then
                    exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidBooleanErr, KeyName), KeyName, '', 'true or false', NextStepBooleanTxt);
        exit(false);
    end;

    local procedure ReadDate(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; var Result: Date): Boolean
    var
        Token: JsonToken;
    begin
        if RequestJson.Get(KeyName, Token) and Token.IsValue() then
            if not Token.AsValue().IsNull() then
                if Evaluate(Result, Token.AsValue().AsText(), 9) then
                    exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidDateErr, KeyName), KeyName, '', 'yyyy-mm-dd', NextStepDateTxt);
        exit(false);
    end;
}
