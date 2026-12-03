namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.WorkCenter;
using Origo.Bifrost;

/// <summary>Reads the cards and production operation behind one subcontracting worksheet line.</summary>
codeunit 10036926 "Sub Show Card Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        DescriptionLbl: Label 'Returns the item, work center and production operation behind a subcontracting worksheet line without changing business data.', MaxLength = 250, Comment = 'is-IS=Skilar vöru, vinnustöð og framleiðsluaðgerð undirverktakalínu án þess að breyta viðskiptagögnum.';
        InvalidErr: Label 'The worksheet card request is invalid: %1.', Comment = '%1 = parameter||is-IS=Beiðni um undirverktakaspjald er ógild: %1.';
        MissingErr: Label 'Provide exactly one worksheet line selector.', Comment = 'is-IS=Tilgreindu nákvæmlega eina leið til að velja undirverktakalínu.';
        MissingLineErr: Label 'The worksheet line was not found.', Comment = 'is-IS=Undirverktakalínan fannst ekki.';
        PermissionErr: Label 'Read permission on requisition lines and worksheet templates is required.', Comment = 'is-IS=Lesheimild á beiðnilínur og vinnublaðssniðmát er nauðsynleg.';
        SelectorNextTxt: Label 'Send systemId, or worksheetTemplateName, journalBatchName and an integer lineNo. Use only one selector.', Comment = 'is-IS=Sendu systemId, eða worksheetTemplateName, journalBatchName og heiltöluna lineNo. Notaðu aðeins eina valleið.';
        TemplateNextTxt: Label 'Select a line in a worksheet template of type Subcontracting.', Comment = 'is-IS=Veldu línu í vinnublaðssniðmáti af gerðinni Undirverktaka.';
        IncludeNextTxt: Label 'Send include as an array containing only item, workCenter or routingLine.', Comment = 'is-IS=Sendu include sem fylki með aðeins item, workCenter eða routingLine.';
        PermissionNextTxt: Label 'Ask an administrator for the required read permission, then call again.', Comment = 'is-IS=Biddu stjórnanda um nauðsynlega lesheimild og kallaðu aftur.';
        RestrictedTxt: Label 'The related section or field %1 could not be read with your permissions.', Comment = '%1 = section or field||is-IS=Ekki var hægt að lesa tengda hlutann eða reitinn %1 með þínum heimildum.';

        ExpectPermissionTxt: Label 'Read permission', Comment = 'is-IS=Lesheimild';

        ExpectVisibleLineTxt: Label 'Visible worksheet line', Comment = 'is-IS=Sýnileg undirverktakalína';

        ExpectSelectorTxt: Label 'One complete selector', Comment = 'is-IS=Ein fullgerð valleið';

        ExpectCompositeTxt: Label 'Complete composite selector', Comment = 'is-IS=Fullgerð samsett valleið';

        ExpectValidTxt: Label 'Valid request', Comment = 'is-IS=Gild beiðni';

    /// <summary>Enables this read operation.</summary>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Identifies the selected business table.</summary>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Requisition Line");
    end;

    /// <summary>Returns the localized catalogue description.</summary>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized search keywords.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, worksheet, card, item, work center, routing, production order', Comment = 'is-IS=undirverktaka, vinnublað, spjald, vara, vinnustöð, leið, framleiðslupöntun';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains the line selection.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Select one subcontracting worksheet line by systemId or template, batch and line number. Returns related card data without opening a page.', Comment = 'is-IS=Veldu eina undirverktakalínu eftir systemId eða sniðmáti, keyrslu og línunúmeri. Skilar tengdum spjaldsgögnum án þess að opna síðu.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Defines the Foundation envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('description', 'Put the line selector in data.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Describes both exclusive line selectors.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.systemId', 'Requisition Line SystemId', 'Use this GUID alone, or the complete template/batch/lineNo selector.'));
        Target.Add(ContractMgt.TargetEntry('data.worksheetTemplateName', 'worksheet template', 'Subcontracting template; required with journalBatchName and lineNo when systemId is absent.'));
        exit(true);
    end;

    /// <summary>Defines every accepted data key.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('systemId', 'string', false, 'Requisition Line GUID; mutually exclusive with the composite selector.'));
        Parameters.Add(ContractMgt.Parameter('worksheetTemplateName', 'string', false, 'Subcontracting worksheet template, at most 10 characters. Required with journalBatchName and lineNo.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', false, 'Worksheet batch, at most 10 characters. Required with worksheetTemplateName and lineNo.'));
        Parameters.Add(ContractMgt.Parameter('lineNo', 'integer', false, 'Requisition Line number. Required with worksheetTemplateName and journalBatchName.'));
        Parameters.Add(ContractMgt.Parameter('include', 'array', false, 'Optional sections: item, workCenter, routingLine. Default all three; empty array returns only line. Omitted sections are absent, unavailable sections are null.'));
        exit(true);
    end;

    /// <summary>Lists the complete response fields.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
    begin
        Fields.Add(ResponseField('status', 'string', 'Success.'));
        Fields.Add(ResponseField('line', 'object', 'systemId, worksheetTemplateName, journalBatchName, lineNo, type, no, description, quantity, unitOfMeasureCode, dueDate, prodOrderNo, prodOrderLineNo, operationNo, workCenterNo, vendorNo, directUnitCost.'));
        Fields.Add(ResponseField('item', 'object|null', 'no, description, baseUnitOfMeasure, replenishmentSystem, routingNo, productionBomNo, inventory, blocked. Inventory is omitted with FieldReadRestricted when its FlowField cannot be calculated.'));
        Fields.Add(ResponseField('workCenter', 'object|null', 'no, name, subcontractorNo, unitCost, directUnitCost, unitCostCalculation, capacityUnitOfMeasure, workCenterGroupCode, blocked.'));
        Fields.Add(ResponseField('routingLine', 'object|null', 'operationNo, description, type, no, setupTime, runTime, startingDate, endingDate from the released Prod. Order Routing Line.'));
        Fields.Add(ResponseField('warnings', 'array', 'Present only for restricted related sections or inventory: code, severity, message, parameter, nextStep.'));
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Lists stable refusal codes and remediation.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'Neither selector, or an incomplete composite selector.', 'Send exactly one complete selector.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Both selectors, invalid values or include, or a non-subcontracting template.', 'Send valid keys and select a subcontracting worksheet line.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No visible worksheet line matches.', 'Check the selector.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Cannot read requisition lines or worksheet templates.', 'Ask an administrator for read permission.'));
        exit(true);
    end;

    /// <summary>Declares a read with no business data writes.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'read');
        Effect.Add('changes', 'None. No Insert, Modify, Delete, page opening or Commit on business records. Foundation request logging and metering remain standard.');
        Effect.Add('idempotent', true);
        Effect.Add('permissionSet', 'BIFROST SC Read ori');
        exit(true);
    end;

    /// <summary>Uses standard Foundation metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Relates calculation and carry-out.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        Related.Add(ContractMgt.RelatedEntry('Subcontracting.Worksheet.Calculate', 'Create proposed worksheet lines.'));
        Related.Add(ContractMgt.RelatedEntry('Subcontracting.Worksheet.CarryOut', 'Carry out accepted worksheet lines.'));
        exit(true);
    end;

    /// <summary>Explains the planning workflow.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        Workflow.Add('description', 'Calculate the worksheet, inspect each proposed line with ShowCard, then carry out accepted lines.');
        exit(true);
    end;

    /// <summary>Shows a composite-selector example.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Example: JsonObject;
        Request: JsonObject;
        Data: JsonObject;
        Response: JsonObject;
    begin
        Data.Add('worksheetTemplateName', 'SUBCON');
        Data.Add('journalBatchName', 'DEFAULT');
        Data.Add('lineNo', 10000);
        Request.Add('type', 'Subcontracting.Worksheet.ShowCard');
        Request.Add('data', Data);
        Response.Add('status', 'Success');
        Example.Add('title', 'Read the card information behind a subcontracting worksheet line');
        Example.Add('request', Request);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Summarizes the canonical English contract.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Reads the item, subcontracting work center and released production operation behind one Requisition Line. Both selectors return the same card data. No page is opened and no business record is changed.';
        exit(true);
    end;

    /// <summary>Documents null sections, permissions and invariant values.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'include defaults to item, workCenter and routingLine. An empty include returns only line. Requested sections without a related record are null. Missing Item, Work Center or production routing read permission nulls only that section with a warning. Inventory is a FlowField: a calculation refusal omits inventory with FieldReadRestricted. Enum values use canonical names; dates use ISO yyyy-mm-dd (empty for a zero date). Routing uses Released status plus the line routing reference, routing number and operation, as Microsoft does. The worksheet must have a Subcontracting template. The handler never changes business records. Contract chapters are canonical English; discovery and runtime messages are localized in 1033 and 1039.';
        exit(true);
    end;

    /// <summary>Declares inbound direction.</summary>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformRead(Rec);
    end;

    /// <summary>Executes through Foundation and translates platform errors.</summary>
    /// <param name="Argument">Request and response.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        if Argument."Omit Commit" then begin
            PerformRead(Argument);
            exit;
        end;
        if not Codeunit.Run(Codeunit::"Sub Show Card Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    local procedure PerformRead(var Argument: Record "Message Argument ori")
    var
        Line: Record "Requisition Line";
        WorksheetTemplate: Record "Req. Wksh. Template";
        Request: JsonObject;
        Response: JsonObject;
        LineJson: JsonObject;
        Include: JsonArray;
        Warnings: JsonArray;
        Token: JsonToken;
        SystemId: Guid;
        TemplateName: Text;
        BatchName: Text;
        LineNo: Integer;
        UseSystemId: Boolean;
        Found: Boolean;
    begin
        Request := Argument.GetRequestJson();
        if not ValidateRequest(Argument, Request, UseSystemId, SystemId, TemplateName, BatchName, LineNo, Include) then
            exit;
        if not (Line.ReadPermission() and WorksheetTemplate.ReadPermission()) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionErr, '', '', ExpectPermissionTxt, PermissionNextTxt);
            exit;
        end;
        Line.SetLoadFields("Worksheet Template Name", "Journal Batch Name", "Line No.", Type, "No.", Description, Quantity, "Unit of Measure Code", "Due Date", "Prod. Order No.", "Prod. Order Line No.", "Operation No.", "Work Center No.", "Vendor No.", "Direct Unit Cost", "Routing Reference No.", "Routing No.");
        if UseSystemId then
            Found := Line.GetBySystemId(SystemId)
        else
            Found := Line.Get(TemplateName, BatchName, LineNo);
        if not Found then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, MissingLineErr, 'systemId', '', ExpectVisibleLineTxt, SelectorNextTxt);
            exit;
        end;
        WorksheetTemplate.SetLoadFields(Type);
        if not WorksheetTemplate.Get(Line."Worksheet Template Name") then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidErr, 'worksheetTemplateName'), 'worksheetTemplateName', Line."Worksheet Template Name", 'Subcontracting', TemplateNextTxt);
            exit;
        end;
        if WorksheetTemplate.Type <> WorksheetTemplate.Type::Subcontracting then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidErr, 'worksheetTemplateName'), 'worksheetTemplateName', Line."Worksheet Template Name", 'Subcontracting', TemplateNextTxt);
            exit;
        end;
        LineJson.Add('systemId', Format(Line.SystemId, 0, 4));
        LineJson.Add('worksheetTemplateName', Line."Worksheet Template Name");
        LineJson.Add('journalBatchName', Line."Journal Batch Name");
        LineJson.Add('lineNo', Line."Line No.");
        LineJson.Add('type', Line.Type.Names().Get(Line.Type.Ordinals().IndexOf(Line.Type.AsInteger())));
        LineJson.Add('no', Line."No.");
        LineJson.Add('description', Line.Description);
        LineJson.Add('quantity', Line.Quantity);
        LineJson.Add('unitOfMeasureCode', Line."Unit of Measure Code");
        LineJson.Add('dueDate', Format(Line."Due Date", 0, 9));
        LineJson.Add('prodOrderNo', Line."Prod. Order No.");
        LineJson.Add('prodOrderLineNo', Line."Prod. Order Line No.");
        LineJson.Add('operationNo', Line."Operation No.");
        LineJson.Add('workCenterNo', Line."Work Center No.");
        LineJson.Add('vendorNo', Line."Vendor No.");
        LineJson.Add('directUnitCost', Line."Direct Unit Cost");
        Response.Add('status', 'Success');
        Response.Add('line', LineJson);
        foreach Token in Include do
            case Token.AsValue().AsText() of
                'item':
                    Response.Add('item', ItemSection(Line, Warnings));
                'workCenter':
                    Response.Add('workCenter', WorkCenterSection(Line, Warnings));
                'routingLine':
                    Response.Add('routingLine', RoutingSection(Line, Warnings));
            end;
        if Warnings.Count() > 0 then
            Response.Add('warnings', Warnings);
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure ValidateRequest(var Argument: Record "Message Argument ori"; Request: JsonObject; var UseSystemId: Boolean; var SystemId: Guid; var TemplateName: Text; var BatchName: Text; var LineNo: Integer; var Include: JsonArray): Boolean
    var
        RequestKey: Text;
        Token: JsonToken;
        Entry: JsonToken;
        Included: List of [Text];
        Name: Text;
        Composite: Boolean;
    begin
        foreach RequestKey in Request.Keys() do
            if not (RequestKey in ['systemId', 'worksheetTemplateName', 'journalBatchName', 'lineNo', 'include']) then
                exit(Invalid(Argument, RequestKey, SelectorNextTxt));
        UseSystemId := Request.Contains('systemId');
        Composite := Request.Contains('worksheetTemplateName') or Request.Contains('journalBatchName') or Request.Contains('lineNo');
        if UseSystemId and Composite then
            exit(Invalid(Argument, 'systemId', SelectorNextTxt));
        if not (UseSystemId or Composite) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingErr, 'systemId', '', ExpectSelectorTxt, SelectorNextTxt);
            exit(false);
        end;
        if UseSystemId then begin
            Request.Get('systemId', Token);
            if not ReadText(Token, Name) then
                exit(Invalid(Argument, 'systemId', SelectorNextTxt));
            if not Evaluate(SystemId, Name) then
                exit(Invalid(Argument, 'systemId', SelectorNextTxt));
            if IsNullGuid(SystemId) then
                exit(Invalid(Argument, 'systemId', SelectorNextTxt));
        end else begin
            if not (Request.Contains('worksheetTemplateName') and Request.Contains('journalBatchName') and Request.Contains('lineNo')) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingErr, 'worksheetTemplateName', '', ExpectCompositeTxt, SelectorNextTxt);
                exit(false);
            end;
            Request.Get('worksheetTemplateName', Token);
            if not ReadText(Token, TemplateName) then
                exit(Invalid(Argument, 'worksheetTemplateName', SelectorNextTxt));
            if (StrLen(TemplateName) = 0) or (StrLen(TemplateName) > 10) then
                exit(Invalid(Argument, 'worksheetTemplateName', SelectorNextTxt));
            Request.Get('journalBatchName', Token);
            if not ReadText(Token, BatchName) then
                exit(Invalid(Argument, 'journalBatchName', SelectorNextTxt));
            if (StrLen(BatchName) = 0) or (StrLen(BatchName) > 10) then
                exit(Invalid(Argument, 'journalBatchName', SelectorNextTxt));
            Request.Get('lineNo', Token);
            if not ReadInteger(Token, LineNo) then
                exit(Invalid(Argument, 'lineNo', SelectorNextTxt));
        end;
        if not Request.Get('include', Token) then begin
            Include.Add('item');
            Include.Add('workCenter');
            Include.Add('routingLine');
            exit(true);
        end;
        if not Token.IsArray() then
            exit(Invalid(Argument, 'include', IncludeNextTxt));
        foreach Entry in Token.AsArray() do begin
            if not ReadText(Entry, Name) then
                exit(Invalid(Argument, 'include', IncludeNextTxt));
            if not (Name in ['item', 'workCenter', 'routingLine']) then
                exit(Invalid(Argument, 'include', IncludeNextTxt));
            if not Included.Contains(Name) then begin
                Included.Add(Name);
                Include.Add(Name);
            end;
        end;
        exit(true);
    end;

    local procedure Invalid(var Argument: Record "Message Argument ori"; Parameter: Text; NextStep: Text): Boolean
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidErr, Parameter), Parameter, '', ExpectValidTxt, NextStep);
        exit(false);
    end;

    local procedure ReadText(Token: JsonToken; var Value: Text): Boolean
    var
        Raw: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        if Token.AsValue().IsNull() then
            exit(false);
        Token.WriteTo(Raw);
        if not Raw.StartsWith('"') then
            exit(false);
        Value := Token.AsValue().AsText();
        exit(true);
    end;

    local procedure ReadInteger(Token: JsonToken; var Value: Integer): Boolean
    var
        Raw: Text;
    begin
        if not Token.IsValue() then
            exit(false);
        Token.WriteTo(Raw);
        if Raw.Contains('.') or Raw.Contains('e') or Raw.Contains('E') or Raw.StartsWith('"') then
            exit(false);
        exit(Evaluate(Value, Raw, 9));
    end;

    local procedure ItemSection(Line: Record "Requisition Line"; var Warnings: JsonArray) Result: JsonToken
    var
        Item: Record Item;
        Section: JsonObject;
    begin
        Result.ReadFrom('null');
        if (Line.Type <> Line.Type::Item) or (Line."No." = '') then
            exit;
        if not Item.ReadPermission() then begin
            AddWarning(Warnings, 'item');
            exit;
        end;
        Item.SetLoadFields("No.", Description, "Base Unit of Measure", "Replenishment System", "Routing No.", "Production BOM No.", Blocked);
        if not Item.Get(Line."No.") then
            exit;
        Section.Add('no', Item."No.");
        Section.Add('description', Item.Description);
        Section.Add('baseUnitOfMeasure', Item."Base Unit of Measure");
        Section.Add('replenishmentSystem', Item."Replenishment System".Names().Get(Item."Replenishment System".Ordinals().IndexOf(Item."Replenishment System".AsInteger())));
        Section.Add('routingNo', Item."Routing No.");
        Section.Add('productionBomNo', Item."Production BOM No.");
        Section.Add('blocked', Item.Blocked);
        ClearLastError();
        if TryInventory(Item) then
            Section.Add('inventory', Item.Inventory)
        else begin
            ClearLastError();
            AddWarning(Warnings, 'item.inventory');
        end;
        Result := Section.AsToken();
    end;

    [TryFunction]
    local procedure TryInventory(var Item: Record Item)
    begin
        Item.CalcFields(Inventory);
    end;

    local procedure WorkCenterSection(Line: Record "Requisition Line"; var Warnings: JsonArray) Result: JsonToken
    var
        WorkCenter: Record "Work Center";
        Section: JsonObject;
    begin
        Result.ReadFrom('null');
        if Line."Work Center No." = '' then
            exit;
        if not WorkCenter.ReadPermission() then begin
            AddWarning(Warnings, 'workCenter');
            exit;
        end;
        WorkCenter.SetLoadFields("No.", Name, "Subcontractor No.", "Unit Cost", "Direct Unit Cost", "Unit Cost Calculation", "Unit of Measure Code", "Work Center Group Code", Blocked);
        if not WorkCenter.Get(Line."Work Center No.") then
            exit;
        Section.Add('no', WorkCenter."No.");
        Section.Add('name', WorkCenter.Name);
        Section.Add('subcontractorNo', WorkCenter."Subcontractor No.");
        Section.Add('unitCost', WorkCenter."Unit Cost");
        Section.Add('directUnitCost', WorkCenter."Direct Unit Cost");
        Section.Add('unitCostCalculation', WorkCenter."Unit Cost Calculation".Names().Get(WorkCenter."Unit Cost Calculation".Ordinals().IndexOf(WorkCenter."Unit Cost Calculation".AsInteger())));
        Section.Add('capacityUnitOfMeasure', WorkCenter."Unit of Measure Code");
        Section.Add('workCenterGroupCode', WorkCenter."Work Center Group Code");
        Section.Add('blocked', WorkCenter.Blocked);
        Result := Section.AsToken();
    end;

    local procedure RoutingSection(Line: Record "Requisition Line"; var Warnings: JsonArray) Result: JsonToken
    var
        Routing: Record "Prod. Order Routing Line";
        Section: JsonObject;
    begin
        Result.ReadFrom('null');
        if (Line."Prod. Order No." = '') or (Line."Operation No." = '') then
            exit;
        if not Routing.ReadPermission() then begin
            AddWarning(Warnings, 'routingLine');
            exit;
        end;
        Routing.SetLoadFields("Operation No.", Description, Type, "No.", "Setup Time", "Run Time", "Starting Date", "Ending Date");
        if not Routing.Get(Routing.Status::Released, Line."Prod. Order No.", Line."Routing Reference No.", Line."Routing No.", Line."Operation No.") then
            exit;
        Section.Add('operationNo', Routing."Operation No.");
        Section.Add('description', Routing.Description);
        Section.Add('type', Routing.Type.Names().Get(Routing.Type.Ordinals().IndexOf(Routing.Type.AsInteger())));
        Section.Add('no', Routing."No.");
        Section.Add('setupTime', Routing."Setup Time");
        Section.Add('runTime', Routing."Run Time");
        Section.Add('startingDate', Format(Routing."Starting Date", 0, 9));
        Section.Add('endingDate', Format(Routing."Ending Date", 0, 9));
        Result := Section.AsToken();
    end;

    local procedure AddWarning(var Warnings: JsonArray; Parameter: Text)
    var
        Warning: JsonObject;
    begin
        Warning.Add('code', 'FieldReadRestricted');
        Warning.Add('severity', 'low');
        Warning.Add('message', StrSubstNo(RestrictedTxt, Parameter));
        Warning.Add('parameter', Parameter);
        Warning.Add('nextStep', PermissionNextTxt);
        Warnings.Add(Warning);
    end;

    local procedure ResponseField(Name: Text; FieldType: Text; Description: Text) Field: JsonObject
    begin
        Field.Add('name', Name);
        Field.Add('type', FieldType);
        Field.Add('description', Description);
    end;
}
