namespace Origo.Bifrost.Subcontracting;

using Microsoft.Foundation.Company;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;
using System.Environment.Configuration;

/// <summary>
/// Configures subcontracting company defaults and completes the Subcontracting Setup Wizard.
/// </summary>
codeunit 10036921 "Sub Setup Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MissingKeyErr: Label 'Provide %1.', Comment = '%1 = request key||is-IS=Tilgreindu %1.';
        TooLongErr: Label '%1 is longer than the %2 characters Business Central allows.', Comment = '%1 = request key, %2 = max length||is-IS=%1 er lengra en þeir %2 stafir sem Business Central leyfir.';
        NotTextErr: Label '%1 must be a text value.', Comment = '%1 = request key||is-IS=%1 verður að vera textagildi.';
        UnknownKeyErr: Label 'Unknown request key %1.', Comment = '%1 = request key||is-IS=Óþekktur beiðnilykill %1.';
        InvalidBooleanErr: Label '%1 must be true or false.', Comment = '%1 = request key||is-IS=%1 verður að vera true eða false.';
        InvalidCostErr: Label '%1 must be Standard or Prod. Order Component.', Comment = '%1 = request key||is-IS=%1 verður að vera Standard eða Prod. Order Component.';
        InvalidLocationErr: Label '%1 must be Purchase, Company or Manufacturing.', Comment = '%1 = request key||is-IS=%1 verður að vera Purchase, Company eða Manufacturing.';
        InvalidFormulaErr: Label '%1 must be a date formula such as 2D.', Comment = '%1 = request key||is-IS=%1 verður að vera dagsetningarformúla eins og 2D.';
        TemplateMissingErr: Label 'Requisition worksheet template %1 was not found.', Comment = '%1 = template name||is-IS=Beiðnisniðmát %1 fannst ekki.';
        BatchMissingErr: Label 'Requisition worksheet batch %1 was not found on template %2.', Comment = '%1 = batch name, %2 = template name||is-IS=Beiðnihópur %1 fannst ekki á sniðmáti %2.';
        NotSubcontractingErr: Label 'Worksheet template %1 is not a subcontracting worksheet.', Comment = '%1 = template name||is-IS=Vinnublaðssniðmát %1 er ekki undirverktakavinnublað.';
        SetupMissingErr: Label 'Manufacturing Setup was not found for this company.', Comment = 'is-IS=Framleiðsluuppsetning fannst ekki fyrir þetta fyrirtæki.';
        NoPermissionErr: Label 'User %1 does not have permission to change Manufacturing Setup, so subcontracting cannot be configured.', Comment = '%1 = User ID||is-IS=Notandinn %1 hefur ekki heimild til að breyta framleiðsluuppsetningu, því er ekki hægt að stilla undirverktaka.';
        AssistedSetupNotAvailableTxt: Label 'The Subcontracting setup wizard is not registered in this company yet, so it was not marked as completed. The template and batch were saved. Open Assisted Setup in Business Central once and send the request again.', Comment = 'is-IS=Uppsetningarhjálp undirverktaka er ekki enn skráð í þessu fyrirtæki og var því ekki merkt sem lokið. Sniðmátið og hópurinn voru vistuð. Opnaðu Uppsetningu með hjálp í Business Central einu sinni og sendu beiðnina aftur.';
        NextStepPermissionTxt: Label 'Ask an administrator to assign a permission set that can modify Manufacturing Setup, in addition to BIFROST Subc ori.', Comment = 'is-IS=Biddu stjórnanda um að úthluta heimildasamstæðu sem getur breytt framleiðsluuppsetningu, til viðbótar við BIFROST Subc ori.';
        PermissionExpectedTxt: Label 'write permission on Manufacturing Setup', Comment = 'is-IS=skrifheimild á framleiðsluuppsetningu';
        AtMostTxt: Label 'At most %1 characters', Comment = '%1 = max length||is-IS=Mest %1 stafir';
        NextStepProvideTxt: Label 'Send the key in data and call again.', Comment = 'is-IS=Sendu lykilinn í data og kallaðu aftur.';
        NextStepCorrectTxt: Label 'Correct the value of this key and call again.', Comment = 'is-IS=Leiðréttu gildi þessa lykils og kallaðu aftur.';
        NextStepTemplateTxt: Label 'Send the name of a subcontracting worksheet template and its batch.', Comment = 'is-IS=Sendu nafn undirverktakasniðmáts og hóps þess.';
        NextStepBooleanTxt: Label 'Send true or false.', Comment = 'is-IS=Sendu true eða false.';
        NextStepCostTxt: Label 'Send Standard or Prod. Order Component.', Comment = 'is-IS=Sendu Standard eða Prod. Order Component.';
        NextStepLocationTxt: Label 'Send Purchase, Company or Manufacturing.', Comment = 'is-IS=Sendu Purchase, Company eða Manufacturing.';
        NextStepFormulaTxt: Label 'Send a date formula such as 2D.', Comment = 'is-IS=Sendu dagsetningarformúlu eins og 2D.';
        ExpectedStringTxt: Label 'A string', Comment = 'is-IS=Strengur';
        CompanyLocationErr: Label 'Location Code is blank in Company Information, so defaultComponentLocation Company cannot be saved.', Comment = 'is-IS=Reiturinn Kóði birgðageymslu í Stofngögnum er auður, því er ekki hægt að vista defaultComponentLocation með gildinu Company.';
        CompanyLocationExpectedTxt: Label 'Location Code in Company Information', Comment = 'is-IS=Kóði birgðageymslu í Stofngögnum';
        NextStepCompanyLocationTxt: Label 'Fill in Location Code in Company Information, or send another value.', Comment = 'is-IS=Fylltu út reitinn Kóði birgðageymslu í Stofngögnum eða sendu annað gildi.';
        ManufacturingLocationErr: Label 'Components at Location is blank in Manufacturing Setup, so defaultComponentLocation Manufacturing cannot be saved.', Comment = 'is-IS=Reiturinn Íhlutir á staðnum í Framleiðslugrunni er auður, því er ekki hægt að vista defaultComponentLocation með gildinu Manufacturing.';
        ManufacturingLocationExpectedTxt: Label 'Components at Location in Manufacturing Setup', Comment = 'is-IS=Íhlutir á staðnum í Framleiðslugrunni';
        NextStepManufacturingLocationTxt: Label 'Fill in Components at Location in Manufacturing Setup, or send another value.', Comment = 'is-IS=Fylltu út reitinn Íhlutir á staðnum í Framleiðslugrunni eða sendu annað gildi.';
        DescriptionLbl: Label 'Saves the subcontracting worksheet template and batch on Manufacturing Setup and completes the Subcontracting assisted setup.', MaxLength = 250, Comment = 'is-IS=Vistar sniðmát og hóp undirverktakavinnublaðs á framleiðsluuppsetningu og lýkur aðstoðaðri uppsetningu undirverktaka.';

    /// <summary>Reports that subcontracting setup is available.</summary>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns Manufacturing Setup, the record this operation changes.</summary>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Manufacturing Setup");
    end;

    /// <summary>Describes subcontracting setup configuration.</summary>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns search terms for subcontracting setup.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontracting, setup, assisted setup, worksheet template, manufacturing setup, guided experience', Comment = 'is-IS=undirverktaka, uppsetning, aðstoðuð uppsetning, vinnublaðssniðmát, framleiðsluuppsetning, leiðsögn';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains the operation when a caller selects it.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Saves the subcontracting company defaults and marks the Subcontracting Setup Wizard complete. A repeated call with the same values changes nothing further.', Comment = 'is-IS=Vistar sjálfgildi undirverktaka fyrir fyrirtækið og merkir uppsetningarhjálp undirverktaka lokna. Endurtekið kall með sömu gildum breytir engu frekar.';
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

    /// <summary>Describes the company defaults this operation saves.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.worksheetTemplateName', 'worksheet template name', 'Subcontracting requisition worksheet template saved on Manufacturing Setup.'));
        Target.Add(ContractMgt.TargetEntry('data.journalBatchName', 'journal batch name', 'Batch of that template saved on Manufacturing Setup.'));
        Target.Add(ContractMgt.TargetEntry('data.createProdOrderInfoLine', 'create production order info line', 'Optional. When omitted, the current Manufacturing Setup value is kept.'));
        Target.Add(ContractMgt.TargetEntry('data.componentDirectUnitCost', 'component direct unit cost', 'Optional. Standard or Prod. Order Component. When omitted, the current value is kept.'));
        Target.Add(ContractMgt.TargetEntry('data.componentTransferLeadTime', 'component transfer lead time', 'Optional date formula, such as 2D. When omitted, the current value is kept.'));
        Target.Add(ContractMgt.TargetEntry('data.defaultComponentLocation', 'default component location', 'Optional. Purchase, Company or Manufacturing. When omitted, the current value is kept.'));
        exit(true);
    end;

    /// <summary>Describes the setup parameters.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('worksheetTemplateName', 'string', true, 'Subcontracting requisition worksheet template.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', true, 'Batch of that template.'));
        Parameters.Add(ContractMgt.Parameter('createProdOrderInfoLine', 'boolean', false, 'Optional. Whether subcontracting purchase orders include a production order information line.'));
        Parameters.Add(ContractMgt.Parameter('componentDirectUnitCost', 'string', false, 'Optional. Standard or Prod. Order Component.'));
        Parameters.Add(ContractMgt.Parameter('componentTransferLeadTime', 'string', false, 'Optional date formula for the component transfer lead time, such as 2D.'));
        Parameters.Add(ContractMgt.Parameter('defaultComponentLocation', 'string', false, 'Optional source of the default component location: Purchase, Company or Manufacturing. Purchase needs nothing. Company needs Location Code in Company Information and Manufacturing needs Components at Location in Manufacturing Setup, unless Legacy Subcontracting is on.'));
        exit(true);
    end;

    /// <summary>Describes the successful response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Fields: JsonArray;
        ResponseField: JsonObject;
    begin
        ResponseField.Add('name', 'status');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Success when Manufacturing Setup was saved. When the setup wizard is not registered in this company, it is not marked as completed and the warnings field says so.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'worksheetTemplateName');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Subcontracting worksheet template saved on Manufacturing Setup.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'journalBatchName');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Subcontracting worksheet batch saved on Manufacturing Setup.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'assistedSetupCompleted');
        ResponseField.Add('type', 'boolean');
        ResponseField.Add('description', 'True when the Subcontracting Setup Wizard assisted setup is completed. False when the wizard is not registered or not completed.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'warnings');
        ResponseField.Add('type', 'array');
        ResponseField.Add('description', 'Present only when the Subcontracting Setup Wizard (page 20505) is not registered in Assisted Setup for this company: one entry with code AssistedSetupNotAvailable and severity low. The template and batch are still saved.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'createProdOrderInfoLine');
        ResponseField.Add('type', 'boolean');
        ResponseField.Add('description', 'Create Prod. Order Info Line after the call.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'componentDirectUnitCost');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Standard or Prod. Order Component.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'componentTransferLeadTime');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Component transfer lead time as a date formula.');
        Fields.Add(ResponseField);
        Clear(ResponseField);
        ResponseField.Add('name', 'defaultComponentLocation');
        ResponseField.Add('type', 'string');
        ResponseField.Add('description', 'Purchase, Company, Manufacturing or Empty.');
        Fields.Add(ResponseField);
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Describes refusals for subcontracting setup.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'worksheetTemplateName or journalBatchName is missing.', 'Send both keys.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, 'The request contains a key this type does not accept.', 'Remove the key.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A key is null or too long, a text key is an object or an array, or a boolean, cost, location or date formula is not valid.', 'Send valid values.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'Manufacturing Setup, the worksheet template or the batch does not exist.', 'Check the company setup and the template and batch names.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The template is not a subcontracting worksheet.', 'Choose a subcontracting template.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'defaultComponentLocation is Company and Location Code in Company Information is blank, or it is Manufacturing and Components at Location in Manufacturing Setup is blank, while Legacy Subcontracting is off.', 'Fill in the named field or send another value. Manufacturing Setup is unchanged.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot change Manufacturing Setup.', 'Ask an administrator for that permission in addition to BIFROST Subc ori.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central refused a setup value.', 'Fix the condition Business Central named. Manufacturing Setup is unchanged.'));
        exit(true);
    end;

    /// <summary>Declares the write effect of subcontracting setup.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        Effect.Add('effect', 'write');
        Effect.Add('changes', 'Validates and saves the subcontracting fields on Manufacturing Setup the way page Subcontracting Setup Wizard does when it finishes, then calls Guided Experience.CompleteAssistedSetup for that page and Application Area Mgmt. Facade.RefreshExperienceTierCurrentCompany. It does not open work centers, vendors, locations, prices or production BOMs. The internal Subc. Application Area Mgmt. and feature telemetry codeunits are not called. This type has no Commit().');
        Effect.Add('idempotent', true);
        Effect.Add('idempotentNote', 'Sending the same values again leaves Manufacturing Setup as it is and leaves the assisted setup completed. Omitted optional keys keep the values already stored.');
        Effect.Add('permissionSet', 'BIFROST Subc ori');
        Preconditions.Add('Manufacturing Setup exists for the company.');
        Preconditions.Add('worksheetTemplateName is a subcontracting requisition template and journalBatchName is a batch of that template.');
        Preconditions.Add('The caller can modify Manufacturing Setup.');
        Preconditions.Add('When Legacy Subcontracting is off, defaultComponentLocation Company needs Location Code in Company Information and Manufacturing needs Components at Location in Manufacturing Setup.');
        Effect.Add('preconditions', Preconditions);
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

    /// <summary>Describes setup in the subcontracting workflow.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Steps: JsonArray;
        WorkflowStep: JsonObject;
    begin
        WorkflowStep.Add('messageType', 'Subcontracting.Setup.Configure');
        WorkflowStep.Add('purpose', 'Choose the subcontracting worksheet template and batch and finish assisted setup.');
        Steps.Add(WorkflowStep);
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Provides a representative setup request and response.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        RequestData: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Example: JsonObject;
    begin
        RequestData.Add('worksheetTemplateName', 'SUBC');
        RequestData.Add('journalBatchName', 'DEFAULT');
        RequestData.Add('createProdOrderInfoLine', true);
        RequestData.Add('componentDirectUnitCost', 'Standard');
        RequestData.Add('componentTransferLeadTime', '2D');
        RequestData.Add('defaultComponentLocation', 'Purchase');
        Request.Add('type', 'Subcontracting.Setup.Configure');
        Request.Add('data', RequestData);
        Response.Add('status', 'Success');
        Response.Add('worksheetTemplateName', 'SUBC');
        Response.Add('journalBatchName', 'DEFAULT');
        Response.Add('assistedSetupCompleted', true);
        Response.Add('createProdOrderInfoLine', true);
        Response.Add('componentDirectUnitCost', 'Standard');
        Response.Add('componentTransferLeadTime', '2D');
        Response.Add('defaultComponentLocation', 'Purchase');
        Example.Add('title', 'Configure subcontracting and finish assisted setup');
        Example.Add('request', Request);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Explains when to configure subcontracting.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Saves the subcontracting worksheet template and batch, and the other company defaults from the Subcontracting Setup Wizard, then completes that assisted setup.';
        exit(true);
    end;

    /// <summary>Documents the effect and idempotency of subcontracting setup.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The effect is the Finish action of page Subcontracting Setup Wizard: Manufacturing Setup is validated and saved, Guided Experience.CompleteAssistedSetup marks the wizard complete, and the public experience-tier refresh runs. The same request again is idempotent and does not stack changes. Omitted optional keys keep the stored values. There is no Commit() in this type. A Business Central error, such as choosing Company when the company has no location code, rolls the save back. An unknown or missing key changes nothing. Business Central registers the wizard page 20505 in Assisted Setup when a setup page is opened. When it is not registered in this company, or the user cannot read that list, the template and batch are still saved on Manufacturing Setup, assistedSetupCompleted is false and warnings carries AssistedSetupNotAvailable (severity low). This app reports its setup status to Help.Apps.Get.';
        exit(true);
    end;

    /// <summary>Returns the inbound message direction.</summary>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformConfigure(Rec);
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
            PerformConfigure(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub Setup Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    local procedure PerformConfigure(var Argument: Record "Message Argument ori")
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
        LeadTime: DateFormula;
        HasCost: Boolean;
        HasInfoLine: Boolean;
        HasLeadTime: Boolean;
        HasLocation: Boolean;
        InfoLine: Boolean;
        BatchName: Code[10];
        TemplateName: Code[10];
        ComponentLocation: Enum "Components at Location";
        RequestJson: JsonObject;
        BatchText: Text;
        CostText: Text;
        LeadTimeText: Text;
        LocationText: Text;
        TemplateText: Text;
    begin
        RequestJson := Argument.GetRequestJson();
        if not RejectUnknownKeys(Argument, RequestJson) then
            exit;
        if not ReadCode(RequestJson, 'worksheetTemplateName', Argument, MaxStrLen(TemplateName), TemplateText) then
            exit;
        TemplateName := CopyStr(TemplateText, 1, MaxStrLen(TemplateName));
        if not ReadCode(RequestJson, 'journalBatchName', Argument, MaxStrLen(BatchName), BatchText) then
            exit;
        BatchName := CopyStr(BatchText, 1, MaxStrLen(BatchName));
        if not ReadOptionalBoolean(RequestJson, 'createProdOrderInfoLine', Argument, HasInfoLine, InfoLine) then
            exit;
        if not ReadOptionalText(RequestJson, 'componentDirectUnitCost', Argument, 30, HasCost, CostText) then
            exit;
        if not ReadOptionalText(RequestJson, 'componentTransferLeadTime', Argument, 32, HasLeadTime, LeadTimeText) then
            exit;
        if not ReadOptionalText(RequestJson, 'defaultComponentLocation', Argument, 30, HasLocation, LocationText) then
            exit;

        if HasCost and not IsDirectUnitCost(CostText) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidCostErr, 'componentDirectUnitCost'), 'componentDirectUnitCost', CopyStr(CostText, 1, 80), 'Standard or Prod. Order Component', NextStepCostTxt);
            exit;
        end;
        if HasLocation and not TryLocation(LocationText, ComponentLocation) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidLocationErr, 'defaultComponentLocation'), 'defaultComponentLocation', CopyStr(LocationText, 1, 80), 'Purchase, Company or Manufacturing', NextStepLocationTxt);
            exit;
        end;
        if HasLeadTime and not TryLeadTime(LeadTimeText, LeadTime) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidFormulaErr, 'componentTransferLeadTime'), 'componentTransferLeadTime', CopyStr(LeadTimeText, 1, 80), 'A date formula such as 2D', NextStepFormulaTxt);
            exit;
        end;

        ManufacturingSetup.SetLoadFields("Subcontracting Template Name", "Subcontracting Batch Name", "Create Prod. Order Info Line", "Component Direct Unit Cost", "Subc. Comp. Transfer Lead Time", "Subc. Default Comp. Location", "Components at Location");
        if not ManufacturingSetup.Get() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, SetupMissingErr, '', '', 'Manufacturing Setup', NextStepTemplateTxt);
            exit;
        end;

        ReqWkshTemplate.SetLoadFields(Name, Type);
        if not ReqWkshTemplate.Get(TemplateName) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateMissingErr, TemplateName), 'worksheetTemplateName', TemplateName, 'A requisition worksheet template', NextStepTemplateTxt);
            exit;
        end;
        if ReqWkshTemplate.Type <> Enum::"Req. Worksheet Template Type"::Subcontracting then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NotSubcontractingErr, TemplateName), 'worksheetTemplateName', TemplateName, 'A subcontracting worksheet template', NextStepTemplateTxt);
            exit;
        end;
        RequisitionWkshName.SetLoadFields(Name, "Worksheet Template Name");
        if not RequisitionWkshName.Get(TemplateName, BatchName) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(BatchMissingErr, BatchName, TemplateName), 'journalBatchName', BatchName, 'A batch of the worksheet template', NextStepTemplateTxt);
            exit;
        end;

        if not CanConfigure() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(NoPermissionErr, UserId()), '', '', PermissionExpectedTxt, NextStepPermissionTxt);
            exit;
        end;

        if HasLocation then
            if not CheckLocationSource(Argument, ManufacturingSetup, ComponentLocation, LocationText) then
                exit;

        ManufacturingSetup.Validate("Subcontracting Template Name", TemplateName);
        ManufacturingSetup.Validate("Subcontracting Batch Name", BatchName);
        if HasInfoLine then
            ManufacturingSetup.Validate("Create Prod. Order Info Line", InfoLine);
        if HasCost then
            ApplyDirectUnitCost(ManufacturingSetup, CostText);
        if HasLeadTime then
            ManufacturingSetup.Validate("Subc. Comp. Transfer Lead Time", LeadTime);
        if HasLocation then
            ManufacturingSetup.Validate("Subc. Default Comp. Location", ComponentLocation);
        ManufacturingSetup.Modify(true);

        FinishAssistedSetup();
        WriteResponse(Argument, ManufacturingSetup);
    end;

    local procedure CheckLocationSource(var Argument: Record "Message Argument ori"; ManufacturingSetup: Record "Manufacturing Setup"; ComponentLocation: Enum "Components at Location"; LocationText: Text): Boolean
    var
        CompanyInformation: Record "Company Information";
        AppStatus: Codeunit "Sub App Status ori";
        LegacyKnown: Boolean;
        LegacyOff: Boolean;
    begin
        // Business Central only checks the source of the component location when Legacy Subcontracting is off or gone.
        AppStatus.ReadLegacy(ManufacturingSetup, LegacyKnown, LegacyOff);
        if LegacyKnown and not LegacyOff then
            exit(true);
        case ComponentLocation of
            Enum::"Components at Location"::Company:
                begin
                    CompanyInformation.SetLoadFields("Location Code");
                    CompanyInformation.Get();
                    if CompanyInformation."Location Code" = '' then begin
                        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, CompanyLocationErr, 'defaultComponentLocation', CopyStr(LocationText, 1, 80), CompanyLocationExpectedTxt, NextStepCompanyLocationTxt);
                        exit(false);
                    end;
                end;
            Enum::"Components at Location"::Manufacturing:
                if ManufacturingSetup."Components at Location" = '' then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, ManufacturingLocationErr, 'defaultComponentLocation', CopyStr(LocationText, 1, 80), ManufacturingLocationExpectedTxt, NextStepManufacturingLocationTxt);
                    exit(false);
                end;
        end;
        exit(true);
    end;

    local procedure CanConfigure(): Boolean
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        exit(ManufacturingSetup.WritePermission());
    end;

    local procedure FinishAssistedSetup()
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
        ApplicationAreaMgmtFacade: Codeunit "Application Area Mgmt. Facade";
    begin
        if WizardRegistered(GuidedExperienceMgt) then
            GuidedExperienceMgt.CompleteAssistedSetup(ObjectType::Page, WizardPageId());
        ApplicationAreaMgmtFacade.RefreshExperienceTierCurrentCompany();
    end;

    local procedure WriteResponse(var Argument: Record "Message Argument ori"; ManufacturingSetup: Record "Manufacturing Setup")
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
        ResponseJson: JsonObject;
        Warnings: JsonArray;
        Warning: JsonObject;
    begin
        ManufacturingSetup.SetLoadFields("Subcontracting Template Name", "Subcontracting Batch Name", "Create Prod. Order Info Line", "Component Direct Unit Cost", "Subc. Comp. Transfer Lead Time", "Subc. Default Comp. Location");
        ManufacturingSetup.Get();
        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('worksheetTemplateName', ManufacturingSetup."Subcontracting Template Name");
        ResponseJson.Add('journalBatchName', ManufacturingSetup."Subcontracting Batch Name");
        ResponseJson.Add('assistedSetupCompleted', AssistedSetupCompleted());
        ResponseJson.Add('createProdOrderInfoLine', ManufacturingSetup."Create Prod. Order Info Line");
        ResponseJson.Add('componentDirectUnitCost', DirectUnitCostName(ManufacturingSetup));
        ResponseJson.Add('componentTransferLeadTime', Format(ManufacturingSetup."Subc. Comp. Transfer Lead Time", 0, 9));
        ResponseJson.Add('defaultComponentLocation', LocationName(ManufacturingSetup."Subc. Default Comp. Location"));
        if not WizardRegistered(GuidedExperienceMgt) then begin
            Warning.Add('code', 'AssistedSetupNotAvailable');
            Warning.Add('severity', 'low');
            Warning.Add('message', AssistedSetupNotAvailableTxt);
            Warnings.Add(Warning);
            ResponseJson.Add('warnings', Warnings);
        end;
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure AssistedSetupCompleted(): Boolean
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        if not WizardRegistered(GuidedExperienceMgt) then
            exit(false);
        exit(GuidedExperienceMgt.IsAssistedSetupComplete(ObjectType::Page, WizardPageId()));
    end;

    local procedure WizardRegistered(var GuidedExperienceMgt: Codeunit "Guided Experience"): Boolean
    begin
        // Page 20505 "Subcontracting Setup Wizard" is addressed by number. It is listed only after Microsoft has registered it in this company.
        exit(GuidedExperienceMgt.Exists(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, WizardPageId()));
    end;

    local procedure WizardPageId(): Integer
    begin
        exit(20505);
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
        exit((KeyName = 'worksheetTemplateName') or (KeyName = 'journalBatchName') or (KeyName = 'createProdOrderInfoLine') or
          (KeyName = 'componentDirectUnitCost') or (KeyName = 'componentTransferLeadTime') or (KeyName = 'defaultComponentLocation'));
    end;

    local procedure ReadCode(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; MaxLength: Integer; var Result: Text): Boolean
    var
        Token: JsonToken;
        Value: Text;
    begin
        if not RequestJson.Get(KeyName, Token) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', 'A non-empty string', NextStepProvideTxt);
            exit(false);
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
        if Value = '' then begin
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

    local procedure ReadOptionalBoolean(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; var HasValue: Boolean; var Result: Boolean): Boolean
    var
        Token: JsonToken;
        Raw: Text;
    begin
        HasValue := false;
        if not RequestJson.Contains(KeyName) then
            exit(true);
        if RequestJson.Get(KeyName, Token) and Token.IsValue() then begin
            Token.WriteTo(Raw);
            if (Raw = 'true') or (Raw = 'false') then begin
                HasValue := true;
                Result := Raw = 'true';
                exit(true);
            end;
        end;
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidBooleanErr, KeyName), KeyName, '', 'true or false', NextStepBooleanTxt);
        exit(false);
    end;

    local procedure ReadOptionalText(RequestJson: JsonObject; KeyName: Text; var Argument: Record "Message Argument ori"; MaxLength: Integer; var HasValue: Boolean; var Result: Text): Boolean
    var
        Token: JsonToken;
        Value: Text;
    begin
        HasValue := false;
        if not RequestJson.Get(KeyName, Token) then
            exit(true);
        if not Token.IsValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectedStringTxt, NextStepCorrectTxt);
            exit(false);
        end;
        if Token.AsValue().IsNull() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotTextErr, KeyName), KeyName, '', ExpectedStringTxt, NextStepCorrectTxt);
            exit(false);
        end;
        Value := Token.AsValue().AsText();
        if Value = '' then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(MissingKeyErr, KeyName), KeyName, '', 'A non-empty string', NextStepProvideTxt);
            exit(false);
        end;
        if StrLen(Value) > MaxLength then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TooLongErr, KeyName, MaxLength), KeyName, CopyStr(Value, 1, 80), StrSubstNo(AtMostTxt, MaxLength), NextStepCorrectTxt);
            exit(false);
        end;
        HasValue := true;
        Result := Value;
        exit(true);
    end;

    local procedure IsDirectUnitCost(CostText: Text): Boolean
    begin
        exit((CostText = 'Standard') or (CostText = 'Prod. Order Component'));
    end;

    local procedure ApplyDirectUnitCost(var ManufacturingSetup: Record "Manufacturing Setup"; CostText: Text)
    begin
        if CostText = 'Standard' then
            ManufacturingSetup.Validate("Component Direct Unit Cost", ManufacturingSetup."Component Direct Unit Cost"::Standard)
        else
            ManufacturingSetup.Validate("Component Direct Unit Cost", ManufacturingSetup."Component Direct Unit Cost"::"Prod. Order Component");
    end;

    local procedure DirectUnitCostName(ManufacturingSetup: Record "Manufacturing Setup"): Text
    begin
        if ManufacturingSetup."Component Direct Unit Cost" = ManufacturingSetup."Component Direct Unit Cost"::Standard then
            exit('Standard');
        exit('Prod. Order Component');
    end;

    local procedure TryLocation(LocationText: Text; var ComponentLocation: Enum "Components at Location"): Boolean
    var
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
    begin
        if not (LocationText in ['Purchase', 'Company', 'Manufacturing']) then
            exit(false);
        Names := ComponentLocation.Names();
        Ordinals := ComponentLocation.Ordinals();
        for Index := 1 to Names.Count() do
            if Names.Get(Index) = LocationText then begin
                ComponentLocation := Enum::"Components at Location".FromInteger(Ordinals.Get(Index));
                exit(true);
            end;
        exit(false);
    end;

    local procedure TryLeadTime(LeadTimeText: Text; var LeadTime: DateFormula): Boolean
    begin
        exit(Evaluate(LeadTime, LeadTimeText, 9));
    end;

    local procedure LocationName(ComponentLocation: Enum "Components at Location"): Text
    var
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
    begin
        Names := ComponentLocation.Names();
        Ordinals := ComponentLocation.Ordinals();
        for Index := 1 to Ordinals.Count() do
            if Ordinals.Get(Index) = ComponentLocation.AsInteger() then
                exit(Names.Get(Index));
    end;
}
