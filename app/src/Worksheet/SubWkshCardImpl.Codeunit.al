namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;
using Origo.Bifrost;

/// <summary>
/// Returns the item, work center and production routing line behind one subcontracting worksheet line in one read.
/// It wraps the data that codeunit Req. Wksh.-Show Card opens as pages; it never opens a page and changes nothing.
/// </summary>
codeunit 10036931 "Sub Wksh Card Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Warnings: JsonArray;
        MissingKeyErr: Label 'Provide %1.', Comment = '%1 = request key||is-IS=Tilgreindu %1.';
        SelectorMissingErr: Label 'Provide either systemId or worksheetTemplateName, journalBatchName and lineNo.', Comment = 'is-IS=Tilgreindu annaðhvort systemId eða worksheetTemplateName, journalBatchName og lineNo.';
        SelectorBothErr: Label 'Send either systemId or worksheetTemplateName, journalBatchName and lineNo, not both.', Comment = 'is-IS=Sendu annaðhvort systemId eða worksheetTemplateName, journalBatchName og lineNo, ekki hvort tveggja.';
        TooLongErr: Label '%1 is longer than the %2 characters Business Central allows.', Comment = '%1 = request key, %2 = max length||is-IS=%1 er lengra en þeir %2 stafir sem Business Central leyfir.';
        NotTextErr: Label '%1 must be a text value.', Comment = '%1 = request key||is-IS=%1 verður að vera textagildi.';
        NotGuidErr: Label 'systemId %1 is not a valid GUID.', Comment = '%1 = received value||is-IS=systemId %1 er ekki gilt GUID.';
        NotIntegerErr: Label 'lineNo must be a positive whole number.', Comment = 'is-IS=lineNo verður að vera jákvæð heiltala.';
        NotArrayErr: Label 'include must be a list of section names.', Comment = 'is-IS=include verður að vera listi af heitum hluta.';
        UnknownSectionErr: Label 'include contains the unknown section %1.', Comment = '%1 = section name||is-IS=include inniheldur óþekkta hlutann %1.';
        UnknownKeyErr: Label 'Unknown request key %1.', Comment = '%1 = request key||is-IS=Óþekktur beiðnilykill %1.';
        LineMissingErr: Label 'The worksheet line %1 was not found.', Comment = '%1 = line selector||is-IS=Vinnublaðslínan %1 fannst ekki.';
        NotSubcontractingErr: Label 'Worksheet template %1 is not a subcontracting worksheet template.', Comment = '%1 = template name||is-IS=Vinnublaðssniðmát %1 er ekki undirverktakasniðmát.';
        NoPermissionErr: Label 'User %1 does not have permission to read requisition worksheet lines.', Comment = '%1 = User ID||is-IS=Notandinn %1 hefur ekki heimild til að lesa línur beiðnivinnublaðs.';
        SectionRestrictedTxt: Label 'You cannot read %1, so the %2 section is null.', Comment = '%1 = table caption, %2 = section name||is-IS=Þú hefur ekki lesheimild á %1, svo hlutinn %2 er null.';
        InventoryRestrictedTxt: Label 'You cannot read item ledger entries, so item.inventory is left out.', Comment = 'is-IS=Þú hefur ekki lesheimild á birgðafærslur, svo item.inventory er sleppt.';
        NextStepPermissionTxt: Label 'Ask an administrator to assign a permission set that reads requisition worksheet lines in addition to BIFROST Subc ori.', Comment = 'is-IS=Biddu stjórnanda um að úthluta heimildasamstæðu sem les línur beiðnivinnublaðs til viðbótar við BIFROST Subc ori.';
        NextStepSectionTxt: Label 'Ask an administrator for read permission on that table, or leave the section out of include.', Comment = 'is-IS=Biddu stjórnanda um lesheimild á töflunni, eða slepptu hlutanum úr include.';
        NextStepUnknownTxt: Label 'Remove this key or consult Help.Implementation.Get for the declared parameters.', Comment = 'is-IS=Fjarlægðu þennan lykil eða skoðaðu Help.Implementation.Get til að sjá skilgreind viðföng.';
        NextStepCorrectTxt: Label 'Correct the value of this key and call again.', Comment = 'is-IS=Leiðréttu gildi þessa lykils og kallaðu aftur.';
        NextStepSelectorTxt: Label 'Send systemId alone, or worksheetTemplateName, journalBatchName and lineNo together.', Comment = 'is-IS=Sendu systemId eitt sér, eða worksheetTemplateName, journalBatchName og lineNo saman.';
        NextStepLineTxt: Label 'Read the subcontracting worksheet lines with Data.Records.Get on Requisition Line and send an existing line.', Comment = 'is-IS=Lestu línur undirverktakavinnublaðsins með Data.Records.Get á Requisition Line og sendu línu sem er til.';
        NextStepTemplateTxt: Label 'Send a line from a subcontracting worksheet. Subcontracting.Setup.Configure names the subcontracting template and batch.', Comment = 'is-IS=Sendu línu úr undirverktakavinnublaði. Subcontracting.Setup.Configure tilgreinir undirverktakasniðmát og hóp.';
        NextStepIncludeTxt: Label 'Send include as a list of item, workCenter and routingLine, or leave it out.', Comment = 'is-IS=Sendu include sem lista af item, workCenter og routingLine, eða slepptu því.';
        PermissionExpectedTxt: Label 'read permission on requisition worksheet lines', Comment = 'is-IS=lesheimild á línur beiðnivinnublaðs';
        AtMostTxt: Label 'At most %1 characters', Comment = '%1 = max length||is-IS=Mest %1 stafir';
        DescriptionLbl: Label 'Returns the item, work center and routing line card data behind one subcontracting worksheet line.', MaxLength = 250, Comment = 'is-IS=Skilar upplýsingum af spjaldi vöru, vinnustöðvar og leiðarlínu fyrir eina línu undirverktakavinnublaðs.';
        ExpectGuidTxt: Label 'A GUID', Comment = 'is-IS=GUID';
        ExpectIntegerTxt: Label 'A positive whole number', Comment = 'is-IS=Jákvæð heiltala';
        ExpectNonEmptyTxt: Label 'A non-empty string', Comment = 'is-IS=Strengur sem er ekki tómur';
        ExpectStringTxt: Label 'A string', Comment = 'is-IS=Strengur';
        ExpectSectionsTxt: Label 'A list of item, workCenter, routingLine', Comment = 'is-IS=Listi af item, workCenter, routingLine';
        ExpectSelectorTxt: Label 'One line selector', Comment = 'is-IS=Eitt línuval';
        ExpectLineTxt: Label 'An existing worksheet line', Comment = 'is-IS=Vinnublaðslína sem er til';
        ExpectSubcTemplateTxt: Label 'A line of a subcontracting worksheet template', Comment = 'is-IS=Lína í undirverktakasniðmáti';
        ExpectKnownKeysTxt: Label 'One of the keys systemId, worksheetTemplateName, journalBatchName, lineNo or include', Comment = 'is-IS=Einn af lyklunum systemId, worksheetTemplateName, journalBatchName, lineNo eða include';
        ItemSectionTok: Label 'item', Locked = true;
        WorkCenterSectionTok: Label 'workCenter', Locked = true;
        RoutingLineSectionTok: Label 'routingLine', Locked = true;

    /// <summary>Reports that the type is available.</summary>
    /// <returns>Always true.</returns>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns the requisition line table this operation reads.</summary>
    /// <returns>The table number of Requisition Line.</returns>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Requisition Line");
    end;

    /// <summary>Describes the worksheet card read.</summary>
    /// <returns>The translated description.</returns>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns search terms for the worksheet card read.</summary>
    /// <returns>Comma-separated keywords.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, worksheet, card, item, work center, routing line, show card', Comment = 'is-IS=undirverktaka, vinnublað, spjald, vara, vinnustöð, leiðarlína, sýna spjald';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains what the read returns.</summary>
    /// <returns>The selection description.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Selects one subcontracting worksheet line by systemId, or by template, batch and line number, and returns the line with its item, work center and production routing line.', Comment = 'is-IS=Velur eina línu undirverktakavinnublaðs eftir systemId, eða eftir sniðmáti, hópi og línunúmeri, og skilar línunni ásamt vöru, vinnustöð og framleiðsluleiðarlínu hennar.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Describes the request envelope.</summary>
    /// <param name="Envelope">Receives the envelope description.</param>
    /// <returns>True.</returns>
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

    /// <summary>Describes the worksheet line this operation reads.</summary>
    /// <param name="Target">Receives the target entries.</param>
    /// <returns>True.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.systemId', 'requisition line systemId', 'SystemId of one subcontracting worksheet line.'));
        Target.Add(ContractMgt.TargetEntry('data.worksheetTemplateName', 'worksheet template name', 'Subcontracting worksheet template of the line, with journalBatchName and lineNo.'));
        exit(true);
    end;

    /// <summary>Describes the request keys.</summary>
    /// <param name="Parameters">Receives the parameter list.</param>
    /// <returns>True.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('systemId', 'string', false, 'SystemId of the Requisition Line. Send it alone, or send worksheetTemplateName, journalBatchName and lineNo instead.'));
        Parameters.Add(ContractMgt.Parameter('worksheetTemplateName', 'string', false, 'Worksheet template of the line (a subcontracting template). At most 10 characters. Send with journalBatchName and lineNo.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', false, 'Worksheet batch of the line. At most 10 characters. Send with worksheetTemplateName and lineNo.'));
        Parameters.Add(ContractMgt.Parameter('lineNo', 'integer', false, 'Line No. of the line in that batch. Send with worksheetTemplateName and journalBatchName.'));
        Parameters.Add(ContractMgt.Parameter('include', 'array', false, 'Sections to return: item, workCenter, routingLine. Default: all three. A section left out is not in the response.'));
        exit(true);
    end;

    /// <summary>Describes the successful response.</summary>
    /// <param name="Response">Receives the response description.</param>
    /// <returns>True.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
    begin
        Fields.Add(ResponseField('status', 'string', 'Success.'));
        Fields.Add(ResponseField('line', 'object', 'systemId, worksheetTemplateName, journalBatchName, lineNo, type, no, description, quantity, unitOfMeasureCode, dueDate, prodOrderNo, prodOrderLineNo, operationNo, workCenterNo, vendorNo, directUnitCost.'));
        Fields.Add(ResponseField('item', 'object', 'no, description, baseUnitOfMeasure, replenishmentSystem, routingNo, productionBomNo, inventory, blocked. Null when the line has no item or the caller cannot read items (with a warning). inventory is left out with a FieldReadRestricted warning when item ledger entries cannot be read.'));
        Fields.Add(ResponseField('workCenter', 'object', 'no, name, subcontractorNo, unitCost, directUnitCost, unitCostCalculation, capacityUnitOfMeasure, workCenterGroupCode, blocked. Null when the line has no work center or the caller cannot read work centers (with a warning).'));
        Fields.Add(ResponseField('routingLine', 'object', 'operationNo, description, type, no, setupTime, runTime, startingDate, endingDate of the released Prod. Order Routing Line the line points to. Null when the line has no production order operation.'));
        Fields.Add(ResponseField('warnings', 'array', 'Present when a section or field was left out because the caller cannot read it.'));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Lists the refusals.</summary>
    /// <param name="Errors">Receives the error entries.</param>
    /// <returns>True.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'No line selector, or the template/batch/lineNo selector is incomplete.', 'Send systemId, or worksheetTemplateName, journalBatchName and lineNo.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Both selectors were sent, include names an unknown section, or the line is not in a subcontracting worksheet template.', 'Send one selector and a line of a subcontracting worksheet.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key has the wrong JSON type, is too long, or systemId is not a GUID.', 'Send valid values.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, 'The request contains a key this type does not accept.', 'Remove the key.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The worksheet line does not exist.', 'Read the worksheet lines and send an existing line.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read requisition worksheet lines.', 'Ask an administrator for a permission set that reads requisition lines.'));
        exit(true);
    end;

    /// <summary>Describes the read effect.</summary>
    /// <param name="Effect">Receives the effect description.</param>
    /// <returns>True.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('changes', 'Nothing. The type reads the worksheet line, its item, its work center and its production routing line. It never opens a page and never modifies a record.');
        Effect.Add('idempotent', true);
        Effect.Add('permissionSet', 'BIFROST Subc ori');
        exit(true);
    end;

    /// <summary>Declares no additional metering.</summary>
    /// <param name="Metering">Not used.</param>
    /// <returns>False.</returns>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Names the worksheet types this read sits between.</summary>
    /// <param name="Related">Receives the related types.</param>
    /// <returns>True.</returns>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        Related.Add(ContractMgt.RelatedEntry('Subcontracting.Worksheet.Calculate', 'Use it to fill the subcontracting worksheet before you read a line.'));
        Related.Add(ContractMgt.RelatedEntry('Subcontracting.Worksheet.CarryOut', 'Use it to create the subcontracting purchase orders from accepted lines.'));
        exit(true);
    end;

    /// <summary>Describes the read in the subcontracting worksheet workflow.</summary>
    /// <param name="Workflow">Receives the workflow steps.</param>
    /// <returns>True.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Steps: JsonArray;
    begin
        Steps.Add(WorkflowStep('Subcontracting.Worksheet.Calculate', 'Fill the subcontracting worksheet.'));
        Steps.Add(WorkflowStep('Subcontracting.Worksheet.ShowCard', 'Read the item, work center and routing line behind a line before carry out.'));
        Steps.Add(WorkflowStep('Subcontracting.Worksheet.CarryOut', 'Create the subcontracting purchase orders.'));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Provides a representative request and response.</summary>
    /// <param name="Examples">Receives the examples.</param>
    /// <returns>True.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        RequestData: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Line: JsonObject;
        Item: JsonObject;
        WorkCenter: JsonObject;
        Example: JsonObject;
        Include: JsonArray;
    begin
        RequestData.Add('worksheetTemplateName', 'SUBC');
        RequestData.Add('journalBatchName', 'DEFAULT');
        RequestData.Add('lineNo', 10000);
        Include.Add(ItemSectionTok);
        Include.Add(WorkCenterSectionTok);
        RequestData.Add('include', Include);
        Request.Add('type', 'Subcontracting.Worksheet.ShowCard');
        Request.Add('data', RequestData);
        Line.Add('worksheetTemplateName', 'SUBC');
        Line.Add('journalBatchName', 'DEFAULT');
        Line.Add('lineNo', 10000);
        Line.Add('type', 'Item');
        Line.Add('no', '1000');
        Line.Add('quantity', 10);
        Line.Add('prodOrderNo', '101001');
        Line.Add('operationNo', '30');
        Line.Add('workCenterNo', '400');
        Line.Add('vendorNo', '30000');
        Item.Add('no', '1000');
        Item.Add('description', 'Bicycle');
        Item.Add('replenishmentSystem', 'Prod. Order');
        Item.Add('inventory', 12);
        Item.Add('blocked', false);
        WorkCenter.Add('no', '400');
        WorkCenter.Add('name', 'Paint shop');
        WorkCenter.Add('subcontractorNo', '30000');
        WorkCenter.Add('blocked', false);
        Response.Add('status', 'Success');
        Response.Add('line', Line);
        Response.Add('item', Item);
        Response.Add('workCenter', WorkCenter);
        Example.Add('title', 'Read the item and work center behind a subcontracting worksheet line');
        Example.Add('request', Request);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Explains when to read the worksheet card data.</summary>
    /// <param name="Overview">Receives the overview text.</param>
    /// <returns>True.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Returns, in one read, what the Card action of the subcontracting worksheet would open: the item being produced, the subcontracting work center and the production order routing line of one worksheet line. Use it to judge a line before Subcontracting.Worksheet.CarryOut.';
        exit(true);
    end;

    /// <summary>Documents the effect and the permission behaviour.</summary>
    /// <param name="Notes">Receives the notes text.</param>
    /// <returns>True.</returns>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'Effect: read. Nothing is written and no page opens. Without read permission on Requisition Line the call is refused with PermissionDenied. Without read permission on Item, Work Center or Prod. Order Routing Line only that section is null and a warning is added; without read permission on Item Ledger Entry only item.inventory is left out with a FieldReadRestricted warning.';
        exit(true);
    end;

    /// <summary>Returns the inbound message direction.</summary>
    /// <returns>Inbound.</returns>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformShowCard(Rec);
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
            PerformShowCard(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub Wksh Card Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    local procedure PerformShowCard(var Argument: Record "Message Argument ori")
    var
        RequisitionLine: Record "Requisition Line";
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Sections: List of [Text];
        SystemIdValue: Guid;
        TemplateName: Code[10];
        BatchName: Code[10];
        LineNo: Integer;
        BySystemId: Boolean;
    begin
        Clear(Warnings);
        RequestJson := Argument.GetRequestJson();
        if not RejectUnknownKeys(Argument, RequestJson) then
            exit;
        if not ReadSelector(Argument, RequestJson, BySystemId, SystemIdValue, TemplateName, BatchName, LineNo) then
            exit;
        if not ReadInclude(Argument, RequestJson, Sections) then
            exit;

        if not (RequisitionLine.ReadPermission() and ReqWkshTemplate.ReadPermission()) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(NoPermissionErr, UserId()), '', '', PermissionExpectedTxt, NextStepPermissionTxt);
            exit;
        end;

        if not FindLine(RequisitionLine, BySystemId, SystemIdValue, TemplateName, BatchName, LineNo) then begin
            if BySystemId then
                Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(LineMissingErr, Format(SystemIdValue, 0, 4)), 'systemId', Format(SystemIdValue, 0, 4), ExpectLineTxt, NextStepLineTxt)
            else
                Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(LineMissingErr, StrSubstNo('%1/%2/%3', TemplateName, BatchName, LineNo)), 'lineNo', Format(LineNo, 0, 9), ExpectLineTxt, NextStepLineTxt);
            exit;
        end;

        ReqWkshTemplate.SetLoadFields(Name, Type);
        if not ReqWkshTemplate.Get(RequisitionLine."Worksheet Template Name") or (ReqWkshTemplate.Type <> ReqWkshTemplate.Type::Subcontracting) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(NotSubcontractingErr, RequisitionLine."Worksheet Template Name"), 'worksheetTemplateName', RequisitionLine."Worksheet Template Name", ExpectSubcTemplateTxt, NextStepTemplateTxt);
            exit;
        end;

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('line', LineJson(RequisitionLine));
        if Sections.Contains(ItemSectionTok) then
            AddItemSection(ResponseJson, RequisitionLine);
        if Sections.Contains(WorkCenterSectionTok) then
            AddWorkCenterSection(ResponseJson, RequisitionLine);
        if Sections.Contains(RoutingLineSectionTok) then
            AddRoutingLineSection(ResponseJson, RequisitionLine);
        if Warnings.Count() > 0 then
            ResponseJson.Add('warnings', Warnings);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure FindLine(var RequisitionLine: Record "Requisition Line"; BySystemId: Boolean; SystemIdValue: Guid; TemplateName: Code[10]; BatchName: Code[10]; LineNo: Integer): Boolean
    begin
        RequisitionLine.SetLoadFields(
            "Worksheet Template Name", "Journal Batch Name", "Line No.", Type, "No.", Description, Quantity, "Unit of Measure Code", "Due Date",
            "Prod. Order No.", "Prod. Order Line No.", "Operation No.", "Work Center No.", "Vendor No.", "Direct Unit Cost", "Routing No.", "Routing Reference No.");
        if BySystemId then
            exit(RequisitionLine.GetBySystemId(SystemIdValue));
        exit(RequisitionLine.Get(TemplateName, BatchName, LineNo));
    end;

    local procedure LineJson(RequisitionLine: Record "Requisition Line") Line: JsonObject
    begin
        Line.Add('systemId', Format(RequisitionLine.SystemId, 0, 4));
        Line.Add('worksheetTemplateName', RequisitionLine."Worksheet Template Name");
        Line.Add('journalBatchName', RequisitionLine."Journal Batch Name");
        Line.Add('lineNo', RequisitionLine."Line No.");
        Line.Add('type', RequisitionLine.Type.Names().Get(RequisitionLine.Type.Ordinals().IndexOf(RequisitionLine.Type.AsInteger())));
        Line.Add('no', RequisitionLine."No.");
        Line.Add('description', RequisitionLine.Description);
        Line.Add('quantity', RequisitionLine.Quantity);
        Line.Add('unitOfMeasureCode', RequisitionLine."Unit of Measure Code");
        Line.Add('dueDate', DateText(RequisitionLine."Due Date"));
        Line.Add('prodOrderNo', RequisitionLine."Prod. Order No.");
        Line.Add('prodOrderLineNo', RequisitionLine."Prod. Order Line No.");
        Line.Add('operationNo', RequisitionLine."Operation No.");
        Line.Add('workCenterNo', RequisitionLine."Work Center No.");
        Line.Add('vendorNo', RequisitionLine."Vendor No.");
        Line.Add('directUnitCost', RequisitionLine."Direct Unit Cost");
    end;

    local procedure AddItemSection(var ResponseJson: JsonObject; RequisitionLine: Record "Requisition Line")
    var
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
        ItemJson: JsonObject;
        Null: JsonValue;
    begin
        Null.SetValueToNull();
        if (RequisitionLine.Type <> RequisitionLine.Type::Item) or (RequisitionLine."No." = '') then begin
            ResponseJson.Add(ItemSectionTok, Null);
            exit;
        end;
        if not Item.ReadPermission() then begin
            ResponseJson.Add(ItemSectionTok, Null);
            AddWarning('PermissionDenied', StrSubstNo(SectionRestrictedTxt, Item.TableCaption(), ItemSectionTok), ItemSectionTok, NextStepSectionTxt);
            exit;
        end;
        Item.SetLoadFields("No.", Description, "Base Unit of Measure", "Replenishment System", "Routing No.", "Production BOM No.", Blocked);
        if not Item.Get(RequisitionLine."No.") then begin
            ResponseJson.Add(ItemSectionTok, Null);
            exit;
        end;
        ItemJson.Add('no', Item."No.");
        ItemJson.Add('description', Item.Description);
        ItemJson.Add('baseUnitOfMeasure', Item."Base Unit of Measure");
        ItemJson.Add('replenishmentSystem', Item."Replenishment System".Names().Get(Item."Replenishment System".Ordinals().IndexOf(Item."Replenishment System".AsInteger())));
        ItemJson.Add('routingNo', Item."Routing No.");
        ItemJson.Add('productionBomNo', Item."Production BOM No.");
        if ItemLedgerEntry.ReadPermission() then begin
            Item.CalcFields(Inventory);
            ItemJson.Add('inventory', Item.Inventory);
        end else
            AddWarning('FieldReadRestricted', InventoryRestrictedTxt, 'item.inventory', NextStepSectionTxt);
        ItemJson.Add('blocked', Item.Blocked);
        ResponseJson.Add(ItemSectionTok, ItemJson);
    end;

    local procedure AddWorkCenterSection(var ResponseJson: JsonObject; RequisitionLine: Record "Requisition Line")
    var
        WorkCenter: Record "Work Center";
        WorkCenterJson: JsonObject;
        Null: JsonValue;
    begin
        Null.SetValueToNull();
        if RequisitionLine."Work Center No." = '' then begin
            ResponseJson.Add(WorkCenterSectionTok, Null);
            exit;
        end;
        if not WorkCenter.ReadPermission() then begin
            ResponseJson.Add(WorkCenterSectionTok, Null);
            AddWarning('PermissionDenied', StrSubstNo(SectionRestrictedTxt, WorkCenter.TableCaption(), WorkCenterSectionTok), WorkCenterSectionTok, NextStepSectionTxt);
            exit;
        end;
        WorkCenter.SetLoadFields("No.", Name, "Subcontractor No.", "Unit Cost", "Direct Unit Cost", "Unit Cost Calculation", "Unit of Measure Code", "Work Center Group Code", Blocked);
        if not WorkCenter.Get(RequisitionLine."Work Center No.") then begin
            ResponseJson.Add(WorkCenterSectionTok, Null);
            exit;
        end;
        WorkCenterJson.Add('no', WorkCenter."No.");
        WorkCenterJson.Add('name', WorkCenter.Name);
        WorkCenterJson.Add('subcontractorNo', WorkCenter."Subcontractor No.");
        WorkCenterJson.Add('unitCost', WorkCenter."Unit Cost");
        WorkCenterJson.Add('directUnitCost', WorkCenter."Direct Unit Cost");
        WorkCenterJson.Add('unitCostCalculation', WorkCenter."Unit Cost Calculation".Names().Get(WorkCenter."Unit Cost Calculation".Ordinals().IndexOf(WorkCenter."Unit Cost Calculation".AsInteger())));
        WorkCenterJson.Add('capacityUnitOfMeasure', WorkCenter."Unit of Measure Code");
        WorkCenterJson.Add('workCenterGroupCode', WorkCenter."Work Center Group Code");
        WorkCenterJson.Add('blocked', WorkCenter.Blocked);
        ResponseJson.Add(WorkCenterSectionTok, WorkCenterJson);
    end;

    local procedure AddRoutingLineSection(var ResponseJson: JsonObject; RequisitionLine: Record "Requisition Line")
    var
        ProdOrderRoutingLine: Record "Prod. Order Routing Line";
        RoutingJson: JsonObject;
        Null: JsonValue;
    begin
        Null.SetValueToNull();
        if (RequisitionLine."Prod. Order No." = '') or (RequisitionLine."Operation No." = '') then begin
            ResponseJson.Add(RoutingLineSectionTok, Null);
            exit;
        end;
        if not ProdOrderRoutingLine.ReadPermission() then begin
            ResponseJson.Add(RoutingLineSectionTok, Null);
            AddWarning('PermissionDenied', StrSubstNo(SectionRestrictedTxt, ProdOrderRoutingLine.TableCaption(), RoutingLineSectionTok), RoutingLineSectionTok, NextStepSectionTxt);
            exit;
        end;
        ProdOrderRoutingLine.SetLoadFields("Operation No.", Description, Type, "No.", "Setup Time", "Run Time", "Starting Date", "Ending Date");
        ProdOrderRoutingLine.SetRange(Status, ProdOrderRoutingLine.Status::Released);
        ProdOrderRoutingLine.SetRange("Prod. Order No.", RequisitionLine."Prod. Order No.");
        ProdOrderRoutingLine.SetRange("Routing Reference No.", RequisitionLine."Routing Reference No.");
        ProdOrderRoutingLine.SetRange("Routing No.", RequisitionLine."Routing No.");
        ProdOrderRoutingLine.SetRange("Operation No.", RequisitionLine."Operation No.");
        if not ProdOrderRoutingLine.FindFirst() then begin
            ResponseJson.Add(RoutingLineSectionTok, Null);
            exit;
        end;
        RoutingJson.Add('operationNo', ProdOrderRoutingLine."Operation No.");
        RoutingJson.Add('description', ProdOrderRoutingLine.Description);
        RoutingJson.Add('type', ProdOrderRoutingLine.Type.Names().Get(ProdOrderRoutingLine.Type.Ordinals().IndexOf(ProdOrderRoutingLine.Type.AsInteger())));
        RoutingJson.Add('no', ProdOrderRoutingLine."No.");
        RoutingJson.Add('setupTime', ProdOrderRoutingLine."Setup Time");
        RoutingJson.Add('runTime', ProdOrderRoutingLine."Run Time");
        RoutingJson.Add('startingDate', DateText(ProdOrderRoutingLine."Starting Date"));
        RoutingJson.Add('endingDate', DateText(ProdOrderRoutingLine."Ending Date"));
        ResponseJson.Add(RoutingLineSectionTok, RoutingJson);
    end;

    local procedure AddWarning(WarningCode: Text; Message: Text; Parameter: Text; NextStep: Text)
    var
        Warning: JsonObject;
    begin
        Warning.Add('code', WarningCode);
        Warning.Add('severity', 'low');
        Warning.Add('message', Message);
        Warning.Add('parameter', Parameter);
        Warning.Add('nextStep', NextStep);
        Warnings.Add(Warning);
    end;

    local procedure DateText(Value: Date): Text
    begin
        if Value = 0D then
            exit('');
        exit(Format(Value, 0, 9));
    end;

    local procedure ReadSelector(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var BySystemId: Boolean; var SystemIdValue: Guid; var TemplateName: Code[10]; var BatchName: Code[10]; var LineNo: Integer): Boolean
    var
        Token: JsonToken;
        ValueText: Text;
        HasSystemId: Boolean;
        HasLineKeys: Boolean;
    begin
        HasSystemId := HasValue(RequestJson, 'systemId');
        HasLineKeys := HasValue(RequestJson, 'worksheetTemplateName') or HasValue(RequestJson, 'journalBatchName') or HasValue(RequestJson, 'lineNo');
        if HasSystemId and HasLineKeys then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, SelectorBothErr, 'systemId', '', ExpectSelectorTxt, NextStepSelectorTxt);
            exit(false);
        end;
        if not (HasSystemId or HasLineKeys) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, SelectorMissingErr, 'systemId', '', ExpectSelectorTxt, NextStepSelectorTxt);
            exit(false);
        end;
        BySystemId := HasSystemId;
        if BySystemId then begin
            if not ReadText(RequestJson, 'systemId', Argument, 38, ValueText) then
                exit(false);
            if not Evaluate(SystemIdValue, ValueText) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotGuidErr, CopyStr(ValueText, 1, 80)), 'systemId', CopyStr(ValueText, 1, 80), ExpectGuidTxt, NextStepSelectorTxt);
                exit(false);
            end;
            exit(true);
        end;
        if not ReadText(RequestJson, 'worksheetTemplateName', Argument, MaxStrLen(TemplateName), ValueText) then
            exit(false);
        TemplateName := CopyStr(ValueText, 1, MaxStrLen(TemplateName));
        if not ReadText(RequestJson, 'journalBatchName', Argument, MaxStrLen(BatchName), ValueText) then
            exit(false);
        BatchName := CopyStr(ValueText, 1, MaxStrLen(BatchName));
        if not HasValue(RequestJson, 'lineNo') then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, 'lineNo'), 'lineNo', '', ExpectIntegerTxt, NextStepSelectorTxt);
            exit(false);
        end;
        RequestJson.Get('lineNo', Token);
        if not Token.IsValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, NotIntegerErr, 'lineNo', '', ExpectIntegerTxt, NextStepSelectorTxt);
            exit(false);
        end;
        if not Evaluate(LineNo, Token.AsValue().AsText(), 9) or (LineNo <= 0) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, NotIntegerErr, 'lineNo', CopyStr(Token.AsValue().AsText(), 1, 80), ExpectIntegerTxt, NextStepSelectorTxt);
            exit(false);
        end;
        exit(true);
    end;

    local procedure ReadInclude(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var Sections: List of [Text]): Boolean
    var
        Token: JsonToken;
        Entry: JsonToken;
        SectionName: Text;
    begin
        if not HasValue(RequestJson, 'include') then begin
            Sections.Add(ItemSectionTok);
            Sections.Add(WorkCenterSectionTok);
            Sections.Add(RoutingLineSectionTok);
            exit(true);
        end;
        RequestJson.Get('include', Token);
        if not Token.IsArray() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, NotArrayErr, 'include', '', ExpectSectionsTxt, NextStepIncludeTxt);
            exit(false);
        end;
        foreach Entry in Token.AsArray() do begin
            if not Entry.IsValue() then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, NotArrayErr, 'include', '', ExpectSectionsTxt, NextStepIncludeTxt);
                exit(false);
            end;
            SectionName := Entry.AsValue().AsText();
            if not (SectionName in [ItemSectionTok, WorkCenterSectionTok, RoutingLineSectionTok]) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(UnknownSectionErr, CopyStr(SectionName, 1, 80)), 'include', CopyStr(SectionName, 1, 80), ExpectSectionsTxt, NextStepIncludeTxt);
                exit(false);
            end;
            if not Sections.Contains(SectionName) then
                Sections.Add(SectionName);
        end;
        exit(true);
    end;

    local procedure HasValue(RequestJson: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not RequestJson.Get(KeyName, Token) then
            exit(false);
        if Token.IsValue() then
            exit(not Token.AsValue().IsNull());
        exit(true);
    end;

    local procedure ReadText(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; MaxLength: Integer; var Result: Text): Boolean
    var
        Token: JsonToken;
        Value: Text;
    begin
        Result := '';
        if not RequestJson.Get(KeyName, Token) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', ExpectNonEmptyTxt, NextStepSelectorTxt);
            exit(false);
        end;
        if not Token.IsValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectStringTxt, NextStepCorrectTxt);
            exit(false);
        end;
        if Token.AsValue().IsNull() then
            Value := ''
        else
            Value := Token.AsValue().AsText();
        if Value = '' then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', ExpectNonEmptyTxt, NextStepSelectorTxt);
            exit(false);
        end;
        if StrLen(Value) > MaxLength then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TooLongErr, KeyName, MaxLength), KeyName, CopyStr(Value, 1, 80), StrSubstNo(AtMostTxt, MaxLength), NextStepCorrectTxt);
            exit(false);
        end;
        Result := Value;
        exit(true);
    end;

    local procedure RejectUnknownKeys(var Argument: Record "Message Argument ori"; RequestJson: JsonObject): Boolean
    var
        KeyName: Text;
    begin
        foreach KeyName in RequestJson.Keys() do
            if not (KeyName in ['systemId', 'worksheetTemplateName', 'journalBatchName', 'lineNo', 'include']) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, StrSubstNo(UnknownKeyErr, KeyName), KeyName, '', ExpectKnownKeysTxt, NextStepUnknownTxt);
                exit(false);
            end;
        exit(true);
    end;

    local procedure WorkflowStep(MessageType: Text; Purpose: Text) Step: JsonObject
    begin
        Step.Add('messageType', MessageType);
        Step.Add('purpose', Purpose);
    end;

    local procedure ResponseField(Name: Text; FieldType: Text; Description: Text) Field: JsonObject
    begin
        Field.Add('name', Name);
        Field.Add('type', FieldType);
        Field.Add('description', Description);
    end;
}
