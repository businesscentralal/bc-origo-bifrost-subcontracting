namespace Origo.Bifrost.Subcontracting;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;

/// <summary>
/// Applies Microsoft subcontractor prices without a production order refresh.
/// </summary>
codeunit 10036911 "Sub Price Apply Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Help01Lbl: Label 'The subject is not used.', Comment = 'is-IS=Efni er ekki notað.';
        Help02Lbl: Label 'production order', Comment = 'is-IS=framleiðslupöntun';
        Help03Lbl: Label 'One production order, qualified by prodOrderStatus.', Comment = 'is-IS=Ein framleiðslupöntun, auðkennd með prodOrderStatus.';
        Help04Lbl: Label 'planned, firmPlanned or released. Finished and simulated orders are refused.', Comment = 'is-IS=planned, firmPlanned eða released. Loknum og hermdum pöntunum er hafnað.';
        Help05Lbl: Label 'Exact production order number, at most 20 characters.', Comment = 'is-IS=Nákvæmt númer framleiðslupöntunar, mest 20 stafir.';
        Help06Lbl: Label 'Exact number of selected subcontracting routing lines, including lines without a price.', Comment = 'is-IS=Nákvæmur fjöldi valinna leiðarlína undirverktaka, þar með taldar línur án verðs.';
        Help07Lbl: Label 'Exact routing number, at most 20 characters.', Comment = 'is-IS=Nákvæmt leiðarnúmer, mest 20 stafir.';
        Help08Lbl: Label 'Exact operation number, at most 10 characters.', Comment = 'is-IS=Nákvæmt aðgerðarnúmer, mest 10 stafir.';
        Help09Lbl: Label 'Production order line number; narrowed through its routing reference.', Comment = 'is-IS=Línunúmer framleiðslupöntunar; valið er þrengt með leiðartilvísun línunnar.';
        Help10Lbl: Label 'status, updatedCount and lines. Each line has lineNo, routingNo, operationNo, workCenterNo, skipped, priceFound, directUnitCost, unitCost, unitOfMeasure and currency. unitCost is the routing Unit Cost per; currency is blank because Microsoft converts routing costs to local currency. Non-subcontracting lines are returned with skipped=true.', Comment = 'is-IS=status, updatedCount og lines. Hver lína inniheldur lineNo, routingNo, operationNo, workCenterNo, skipped, priceFound, directUnitCost, unitCost, unitOfMeasure og currency. unitCost er einingarkostnaður leiðarlínu; currency er tómt því Microsoft breytir leiðarkostnaði í staðbundinn gjaldmiðil. Aðrar línur skila skipped=true.';
        Help11Lbl: Label 'A required request key is absent.', Comment = 'is-IS=Nauðsynlegan beiðnilykil vantar.';
        Help12Lbl: Label 'Provide prodOrderStatus, prodOrderNo and expectedCount.', Comment = 'is-IS=Tilgreindu prodOrderStatus, prodOrderNo og expectedCount.';
        Help13Lbl: Label 'Unknown request key.', Comment = 'is-IS=Óþekktur beiðnilykill.';
        Help14Lbl: Label 'Remove the key.', Comment = 'is-IS=Fjarlægðu lykilinn.';
        Help15Lbl: Label 'Malformed string, status or nonnegative integer.', Comment = 'is-IS=Ógildur texti, staða eða heiltala sem á að vera ekki neikvæð.';
        Help16Lbl: Label 'Use the documented keys and types.', Comment = 'is-IS=Notaðu skráða lykla og gagnategundir.';
        Help17Lbl: Label 'Production order or line does not exist.', Comment = 'is-IS=Framleiðslupöntun eða lína er ekki til.';
        Help18Lbl: Label 'Check the exact status, number and line.', Comment = 'is-IS=Athugaðu nákvæma stöðu, númer og línu.';
        Help19Lbl: Label 'Finished order, no subcontracting lines or count mismatch.', Comment = 'is-IS=Lokið pöntun, engar undirverktakalínur eða fjöldi stemmir ekki.';
        Help20Lbl: Label 'Choose a supported order and check the selection count.', Comment = 'is-IS=Veldu studda pöntun og athugaðu fjölda valinna lína.';
        Help21Lbl: Label 'Routing write permission is missing.', Comment = 'is-IS=Skrifheimild á leiðarlínur vantar.';
        Help22Lbl: Label 'Use the Foundation full role and manufacturing data permissions.', Comment = 'is-IS=Notaðu fullt Foundation hlutverk og heimildir á framleiðslugögn.';
        Help23Lbl: Label 'Microsoft pricing failed. All line changes roll back.', Comment = 'is-IS=Verðútreikningur Microsoft mistókst. Allar línubreytingar eru bakfærðar.';
        Help24Lbl: Label 'Correct the reported condition.', Comment = 'is-IS=Leiðréttu tilgreint vandamál.';
        Help25Lbl: Label 'Prod. Order Routing Line: Microsoft GetSubcPriceList calculates costs; only matching subcontractor prices are persisted. No matching price preserves the line. Count and permissions are checked before writes. Any failure rolls back every line.', Comment = 'is-IS=Leiðarlína framleiðslupöntunar: GetSubcPriceList frá Microsoft reiknar kostnað; aðeins samsvarandi undirverktakaverð eru vistuð. Ef ekkert verð finnst helst línan óbreytt. Fjöldi og heimildir eru athuguð fyrir skrif. Sérhver villa bakfærir allar línur.';
        Help26Lbl: Label 'For unchanged price lists, work centers, exchange rates, production quantities and work date.', Comment = 'is-IS=Ef verðlistar, vinnustöðvar, gengi, framleiðslumagn og vinnudagsetning eru óbreytt.';
        Help27Lbl: Label 'Microsoft Subcontracting pricing enabled; planned, firm planned or released order; at least one subcontractor work-center routing line; exact expectedCount; routing line modify permission.', Comment = 'is-IS=Verðútreikningur Microsoft Subcontracting virkur; áætluð, fastáætluð eða útgefin pöntun; að minnsta kosti ein leiðarlína undirverktakavinnustöðvar; nákvæmt expectedCount; breytingarheimild á leiðarlínum.';
        Help28Lbl: Label 'After a price-list change, apply prices without refreshing the whole production order.', Comment = 'is-IS=Eftir verðlistabreytingu er hægt að beita verðum án þess að endurnýja alla framleiðslupöntunina.';
        MissingErr: Label 'Provide %1.', Comment = '%1 = request key||is-IS=Tilgreindu %1.';
        InvalidErr: Label 'Invalid value for %1.', Comment = '%1 = request key||is-IS=Ógilt gildi fyrir %1.';
        UnknownErr: Label 'Unknown request key %1.', Comment = '%1 = request key||is-IS=Óþekktur beiðnilykill %1.';
        OrderErr: Label 'Production order %1 was not found.', Comment = '%1 = order number||is-IS=Framleiðslupöntun %1 fannst ekki.';
        FinishedErr: Label 'Only planned, firm planned and released orders can be priced.', Comment = 'is-IS=Aðeins er hægt að verðleggja áætlaðar, fastáætlaðar og útgefnar pantanir.';
        EmptyErr: Label 'No subcontracting routing lines match the request.', Comment = 'is-IS=Engar leiðarlínur undirverktaka passa við beiðnina.';
        CountErr: Label 'Expected %1 subcontracting routing lines, but found %2. Nothing changed.', Comment = '%1 = expected count, %2 = actual count||is-IS=Búist var við %1 leiðarlínum undirverktaka en %2 fundust. Engu var breytt.';
        SetupErr: Label 'Enable the Microsoft Subcontracting app in Manufacturing Setup before applying prices.', Comment = 'is-IS=Virkjaðu Microsoft Subcontracting í framleiðslugrunni áður en verðum er beitt.';
        PermissionErr: Label 'Permission to modify production order routing lines is required.', Comment = 'is-IS=Heimild til að breyta leiðarlínum framleiðslupöntunar er nauðsynleg.';
        RetryLbl: Label 'Correct the request and call again.', Comment = 'is-IS=Leiðréttu beiðnina og kallaðu aftur.';
        DescriptionLbl: Label 'Re-applies Microsoft subcontractor prices to one production order and returns the costs used.', MaxLength = 250, Comment = 'is-IS=Beitir aftur undirverktakaverðum Microsoft á eina framleiðslupöntun og skilar kostnaði sem var notaður.';

    /// <summary>Reports that price application is available.</summary>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns the production routing line table.</summary>
    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Prod. Order Routing Line");
    end;

    /// <summary>Describes applying subcontractor prices.</summary>
    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized search keywords.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'subcontractor, price, cost, production order, routing', Comment = 'is-IS=undirverktaki, verð, kostnaður, framleiðslupöntun, leið';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains the operation in message type selection.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Describes the request envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Subject: JsonObject;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('description', Help01Lbl);
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(true);
    end;

    /// <summary>Identifies the production order target.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target.Add(ContractMgt.TargetEntry('data.prodOrderNo', Help02Lbl, Help03Lbl));
        exit(true);
    end;

    /// <summary>Documents exact request keys and types.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters.Add(ContractMgt.Parameter('prodOrderStatus', 'string', true, Help04Lbl));
        Parameters.Add(ContractMgt.Parameter('prodOrderNo', 'string', true, Help05Lbl));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', true, Help06Lbl));
        Parameters.Add(ContractMgt.Parameter('routingNo', 'string', false, Help07Lbl));
        Parameters.Add(ContractMgt.Parameter('operationNo', 'string', false, Help08Lbl));
        Parameters.Add(ContractMgt.Parameter('lineNo', 'integer', false, Help09Lbl));
        exit(true);
    end;

    /// <summary>Documents per-line cost results.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    begin
        Response.Add('contentType', 'text/json');
        Response.Add('description', Help10Lbl);
        Response.Add('fields', ResponseFields());
        exit(true);
    end;

    local procedure ResponseFields() Fields: JsonArray
    var
        Lines: JsonObject;
        LineFields: JsonArray;
        StatusLbl: Label 'Success when the prices were applied.', Locked = true;
        UpdatedCountLbl: Label 'Number of selected subcontracting routing lines, equal to expectedCount. Includes lines without a price; excludes skipped lines.', Locked = true;
        LinesLbl: Label 'One entry per selected routing line.', Locked = true;
        LineNoLbl: Label 'Routing reference number of the routing line.', Locked = true;
        RoutingNoLbl: Label 'Routing number.', Locked = true;
        OperationNoLbl: Label 'Operation number.', Locked = true;
        WorkCenterNoLbl: Label 'Number of the work center or machine center on the routing line.', Locked = true;
        SkippedLbl: Label 'True when the operation is not subcontracted. Its costs are not changed.', Locked = true;
        PriceFoundLbl: Label 'True when a subcontractor price matched. When false, directUnitCost and unitCost are unchanged.', Locked = true;
        DirectUnitCostLbl: Label 'Direct unit cost of the routing line after the call.', Locked = true;
        UnitCostLbl: Label 'Unit Cost per of the routing line after the call.', Locked = true;
        UnitOfMeasureLbl: Label 'Unit of measure code of the production order line, or blank when there is none.', Locked = true;
        CurrencyLbl: Label 'Always blank, because the costs are in local currency.', Locked = true;
    begin
        Fields.Add(ResponseField('status', 'string', StatusLbl));
        Fields.Add(ResponseField('updatedCount', 'integer', UpdatedCountLbl));
        LineFields.Add(ResponseField('lineNo', 'integer', LineNoLbl));
        LineFields.Add(ResponseField('routingNo', 'string', RoutingNoLbl));
        LineFields.Add(ResponseField('operationNo', 'string', OperationNoLbl));
        LineFields.Add(ResponseField('workCenterNo', 'string', WorkCenterNoLbl));
        LineFields.Add(ResponseField('skipped', 'boolean', SkippedLbl));
        LineFields.Add(ResponseField('priceFound', 'boolean', PriceFoundLbl));
        LineFields.Add(ResponseField('directUnitCost', 'decimal', DirectUnitCostLbl));
        LineFields.Add(ResponseField('unitCost', 'decimal', UnitCostLbl));
        LineFields.Add(ResponseField('unitOfMeasure', 'string', UnitOfMeasureLbl));
        LineFields.Add(ResponseField('currency', 'string', CurrencyLbl));
        Lines := ResponseField('lines', 'array', LinesLbl);
        Lines.Add('children', LineFields);
        Fields.Add(Lines);
    end;

    local procedure ResponseField(Name: Text; FieldType: Text; Description: Text) Result: JsonObject
    begin
        Result.Add('name', Name);
        Result.Add('type', FieldType);
        Result.Add('description', Description);
    end;

    /// <summary>Documents preflight and Microsoft pricing refusals.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, Help11Lbl, Help12Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, Help13Lbl, Help14Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, Help15Lbl, Help16Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, Help17Lbl, Help18Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, Help19Lbl, Help20Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, Help21Lbl, Help22Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, Help23Lbl, Help24Lbl));
        exit(true);
    end;

    /// <summary>Declares atomic writes, permissions, preconditions and idempotency.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect.Add('effect', 'write');
        Effect.Add('changes', Help25Lbl);
        Effect.Add('idempotent', true);
        Effect.Add('idempotentNote', Help26Lbl);
        Effect.Add('permissionSet', 'BIFROST SC Full ori');
        Effect.Add('preconditions', Help27Lbl);
        exit(true);
    end;

    /// <summary>Declares no extra metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Links to full production order refresh when that feature is installed.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Names: List of [Text];
    begin
        Names := Enum::"Message Type ori".Names();
        if not Names.Contains('Manufacturing.ProductionOrder.Refresh') then
            exit(false);
        Related.Add(ContractMgt.RelatedEntry('Manufacturing.ProductionOrder.Refresh', Help28Lbl));
        exit(true);
    end;

    /// <summary>Explains applying prices after a price-list change.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        Workflow.Add('description', Help28Lbl);
        exit(true);
    end;

    /// <summary>Provides a representative request.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Example: JsonObject;
        RequestEnvelope: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        Line: JsonObject;
        Lines: JsonArray;
    begin
        Request.Add('prodOrderStatus', 'released');
        Request.Add('prodOrderNo', 'XPROD001');
        Request.Add('expectedCount', 1);
        Line.Add('lineNo', 10000);
        Line.Add('routingNo', 'XPROD001');
        Line.Add('operationNo', '10');
        Line.Add('workCenterNo', 'XWORK001');
        Line.Add('skipped', false);
        Line.Add('priceFound', true);
        Line.Add('directUnitCost', 12);
        Line.Add('unitCost', 12);
        Line.Add('unitOfMeasure', 'PCS');
        Line.Add('currency', '');
        Lines.Add(Line);
        Response.Add('status', 'Success');
        Response.Add('updatedCount', 1);
        Response.Add('lines', Lines);
        RequestEnvelope.Add('type', 'Subcontracting.SubcontractorPrice.Apply');
        RequestEnvelope.Add('data', Request);
        Example.Add('title', 'Apply subcontractor prices to a released production order');
        Example.Add('request', RequestEnvelope);
        Example.Add('response', Response);
        Examples.Add(Example);
        exit(true);
    end;

    /// <summary>Returns the localized overview.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := DescriptionLbl;
        exit(true);
    end;

    /// <summary>Explains effects, idempotency and the related refresh operation.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Write: updates production routing costs through Microsoft pricing. Idempotent for unchanged prices, quantities, exchange rates and work date. No match preserves existing costs. Every line is rolled back if pricing fails. [Manufacturing.ProductionOrder.Refresh](https://docs.bifrost.origo.is/en-us/manufacturing/) also applies prices during a full refresh. Requires Microsoft Subcontracting.', Comment = 'is-IS=Skrif: uppfærir kostnað framleiðsluleiðar með verðútreikningi Microsoft. Sama niðurstaða fæst ef verð, magn, gengi og vinnudagsetning eru óbreytt. Ef ekkert verð finnst helst fyrri kostnaður. Öllum línum er bakfært ef verðútreikningur mistekst. [Manufacturing.ProductionOrder.Refresh](https://docs.bifrost.origo.is/is-is/manufacturing/) beitir einnig verðum við fulla endurnýjun. Krefst Microsoft Subcontracting.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Returns the inbound direction.</summary>
    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        PerformApply(Rec);
    end;

    /// <summary>Applies prices through the licensed Foundation dispatcher.</summary>
    /// <param name="Argument">The message argument and response record.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        BusinessCentralNextStepTxt: Label 'Correct the standard Business Central error before retrying.', Comment = 'is-IS=Leiðréttu stöðluðu Business Central villuna áður en þú reynir aftur.';
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        Argument.SetErrorContext('', '', BusinessCentralNextStepTxt);
        if Argument."Omit Commit" then
            PerformApply(Argument)
        else
            if not Codeunit.Run(Codeunit::"Sub Price Apply Impl ori", Argument) then begin
                Argument.RespondWithLastError();
                exit;
            end;
        Argument.ClearErrorContext();
    end;

    [CommitBehavior(CommitBehavior::Error)]
    local procedure PerformApply(var Argument: Record "Message Argument ori")
    var
        ProductionOrder: Record "Production Order";
        ProdOrderLine: Record "Prod. Order Line";
        RoutingLine: Record "Prod. Order Routing Line";
        TempSelected: Record "Prod. Order Routing Line" temporary;
        WorkCenter: Record "Work Center";
        PriceManagement: Codeunit "Subc. Price Management";
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        Result: JsonObject;
        Status: Enum "Production Order Status";
        OrderNo: Text;
        StatusText: Text;
        RoutingNo: Text;
        OperationNo: Text;
        KeyName: Text;
        ExpectedCount: Integer;
        LineNo: Integer;
        ActualCount: Integer;
        PriceFound: Boolean;
        Skipped: Boolean;
    begin
        Request := Argument.GetRequestJson();
        foreach KeyName in Request.Keys() do
            if not (KeyName in ['prodOrderStatus', 'prodOrderNo', 'expectedCount', 'routingNo', 'operationNo', 'lineNo']) then begin
                Refuse(Argument, "Bifrost Error Code ori"::UnknownParameter, StrSubstNo(UnknownErr, KeyName), KeyName);
                exit;
            end;
        if not ReadString(Argument, Request, 'prodOrderStatus', 20, true, StatusText) then
            exit;
        if not ReadString(Argument, Request, 'prodOrderNo', 20, true, OrderNo) then
            exit;
        if not ReadInteger(Argument, Request, 'expectedCount', true, ExpectedCount) then
            exit;
        if not ReadString(Argument, Request, 'routingNo', 20, false, RoutingNo) then
            exit;
        if not ReadString(Argument, Request, 'operationNo', 10, false, OperationNo) then
            exit;
        if not ReadInteger(Argument, Request, 'lineNo', false, LineNo) then
            exit;
        case StatusText of
            'planned':
                Status := Status::Planned;
            'firmPlanned', 'firm planned':
                Status := Status::"Firm Planned";
            'released':
                Status := Status::Released;
            'finished':
                begin
                    Refuse(Argument, "Bifrost Error Code ori"::PreconditionFailed, FinishedErr, 'prodOrderStatus');
                    exit;
                end;
            else begin
                Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidErr, 'prodOrderStatus'), 'prodOrderStatus');
                exit;
            end;
        end;
        if not RoutingLine.WritePermission() then begin
            Refuse(Argument, "Bifrost Error Code ori"::PermissionDenied, PermissionErr, '');
            exit;
        end;
        ProductionOrder.SetLoadFields(Status, "No.");
        if not ProductionOrder.Get(Status, OrderNo) then begin
            Refuse(Argument, "Bifrost Error Code ori"::RecordNotFound, StrSubstNo(OrderErr, OrderNo), 'prodOrderNo');
            exit;
        end;
        if not PricingEnabled() then begin
            Refuse(Argument, "Bifrost Error Code ori"::PreconditionFailed, SetupErr, '');
            exit;
        end;
        RoutingLine.ReadIsolation := IsolationLevel::UpdLock;
        RoutingLine.LockTable();
        RoutingLine.SetRange(Status, Status);
        RoutingLine.SetRange("Prod. Order No.", OrderNo);
        if RoutingNo <> '' then
            RoutingLine.SetRange("Routing No.", RoutingNo);
        if OperationNo <> '' then
            RoutingLine.SetRange("Operation No.", OperationNo);
        if Request.Contains('lineNo') then begin
            ProdOrderLine.ReadIsolation := IsolationLevel::RepeatableRead;
            ProdOrderLine.SetLoadFields("Routing Reference No.", "Routing No.");
            if not ProdOrderLine.Get(Status, OrderNo, LineNo) then begin
                Refuse(Argument, "Bifrost Error Code ori"::RecordNotFound, StrSubstNo(OrderErr, OrderNo), 'lineNo');
                exit;
            end;
            RoutingLine.SetRange("Routing Reference No.", ProdOrderLine."Routing Reference No.");
            if RoutingNo = '' then
                RoutingLine.SetRange("Routing No.", ProdOrderLine."Routing No.");
        end;
        if RoutingLine.FindSet() then
            repeat
                TempSelected := RoutingLine;
                TempSelected.Insert();
                if IsSubcontracting(RoutingLine, WorkCenter) then
                    ActualCount += 1;
            until RoutingLine.Next() = 0;
        if ActualCount = 0 then begin
            Refuse(Argument, "Bifrost Error Code ori"::PreconditionFailed, EmptyErr, 'prodOrderNo');
            exit;
        end;
        if ActualCount <> ExpectedCount then begin
            Refuse(Argument, "Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(CountErr, ExpectedCount, ActualCount), 'expectedCount');
            exit;
        end;
        TempSelected.FindSet();
        repeat
            RoutingLine.Get(TempSelected.Status, TempSelected."Prod. Order No.", TempSelected."Routing Reference No.", TempSelected."Routing No.", TempSelected."Operation No.");
            Skipped := not IsSubcontracting(RoutingLine, WorkCenter);
            PriceFound := false;
            if not Skipped then begin
                PriceFound := HasMatchingPrice(RoutingLine, WorkCenter);
                // Microsoft owns all cost assignments. No-match results are deliberately not persisted.
                PriceManagement.GetSubcPriceList(RoutingLine);
                if PriceFound then
                    RoutingLine.Modify()
                else
                    RoutingLine := TempSelected;
            end;
            Clear(Result);
            Result.Add('lineNo', RoutingLine."Routing Reference No.");
            Result.Add('routingNo', RoutingLine."Routing No.");
            Result.Add('operationNo', RoutingLine."Operation No.");
            Result.Add('workCenterNo', RoutingLine."No.");
            Result.Add('skipped', Skipped);
            Result.Add('priceFound', PriceFound);
            Result.Add('directUnitCost', RoutingLine."Direct Unit Cost");
            Result.Add('unitCost', RoutingLine."Unit Cost per");
            ProdOrderLine.Reset();
            ProdOrderLine.ReadIsolation := IsolationLevel::RepeatableRead;
            ProdOrderLine.SetLoadFields("Unit of Measure Code");
            ProdOrderLine.SetRange(Status, Status);
            ProdOrderLine.SetRange("Prod. Order No.", OrderNo);
            ProdOrderLine.SetRange("Routing No.", RoutingLine."Routing No.");
            ProdOrderLine.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
            if ProdOrderLine.FindFirst() then
                Result.Add('unitOfMeasure', ProdOrderLine."Unit of Measure Code")
            else
                Result.Add('unitOfMeasure', '');
            Result.Add('currency', '');
            Lines.Add(Result);
        until TempSelected.Next() = 0;
        Response.Add('status', 'Success');
        Response.Add('updatedCount', ActualCount);
        Response.Add('lines', Lines);
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure PricingEnabled(): Boolean
    var
        Setup: Record "Manufacturing Setup";
        SetupRef: RecordRef;
        LegacyField: FieldRef;
        Index: Integer;
        Legacy: Boolean;
    begin
        if not Setup.Get() then
            exit(false);
        SetupRef.GetTable(Setup);
        // Microsoft removes this obsolete switch after migration. Inspect it without referencing obsolete AL symbols.
        for Index := 1 to SetupRef.FieldCount() do begin
            LegacyField := SetupRef.FieldIndex(Index);
            if LegacyField.Name() = 'Legacy Subcontracting' then begin
                Legacy := LegacyField.Value();
                exit(not Legacy);
            end;
        end;
        exit(true);
    end;

    local procedure IsSubcontracting(RoutingLine: Record "Prod. Order Routing Line"; var WorkCenter: Record "Work Center"): Boolean
    begin
        if RoutingLine.Type <> RoutingLine.Type::"Work Center" then
            exit(false);
        WorkCenter.SetLoadFields("Subcontractor No.");
        if not WorkCenter.Get(RoutingLine."No.") then
            exit(false);
        exit(WorkCenter."Subcontractor No." <> '');
    end;

    local procedure HasMatchingPrice(RoutingLine: Record "Prod. Order Routing Line"; WorkCenter: Record "Work Center"): Boolean
    var
        Price: Record "Subcontractor Price";
        ProdLine: Record "Prod. Order Line";
        Vendor: Record Vendor;
        Item: Record Item;
        UOMManagement: Codeunit "Unit of Measure Management";
        VendorNo: Code[20];
        Currency: Code[10];
        Quantity: Decimal;
    begin
        // Read-only existence proof follows Microsoft's candidate filters. No price or cost is calculated here.
        ProdLine.ReadIsolation := IsolationLevel::RepeatableRead;
        ProdLine.SetLoadFields("Item No.", "Variant Code", "Unit of Measure Code", Quantity, "Quantity (Base)");
        ProdLine.SetRange(Status, RoutingLine.Status);
        ProdLine.SetRange("Prod. Order No.", RoutingLine."Prod. Order No.");
        ProdLine.SetRange("Routing No.", RoutingLine."Routing No.");
        ProdLine.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
        ProdLine.FindFirst();
        VendorNo := WorkCenter."Subcontractor No.";
        if RoutingLine."Vendor No. Subc. Price" <> '' then
            VendorNo := RoutingLine."Vendor No. Subc. Price";
        Vendor.SetLoadFields("Currency Code");
        if Vendor.Get(VendorNo) then
            Currency := Vendor."Currency Code";
        Price.ReadIsolation := IsolationLevel::RepeatableRead;
        Price.SetLoadFields("Unit of Measure Code", "Direct Unit Cost");
        Price.SetRange("Vendor No.", VendorNo);
        Price.SetRange("Work Center No.", WorkCenter."No.");
        Price.SetRange("Item No.", ProdLine."Item No.");
        Price.SetFilter("Variant Code", '%1|%2', ProdLine."Variant Code", '');
        Price.SetFilter("Unit of Measure Code", '%1|%2', ProdLine."Unit of Measure Code", '');
        Price.SetFilter("Standard Task Code", '%1|%2', RoutingLine."Standard Task Code", '');
        Price.SetFilter("Currency Code", '%1|%2', Currency, '');
        Price.SetRange("Starting Date", 0D, WorkDate());
        Price.SetFilter("Ending Date", '>=%1|%2', WorkDate(), 0D);
        if not Price.FindLast() then
            exit(false);
        Quantity := ProdLine.Quantity;
        if Price."Unit of Measure Code" <> ProdLine."Unit of Measure Code" then begin
            Item.SetLoadFields("Base Unit of Measure");
            Item.Get(ProdLine."Item No.");
            Quantity := ProdLine."Quantity (Base)" / UOMManagement.GetQtyPerUnitOfMeasure(Item, Price."Unit of Measure Code");
        end;
        Price.SetRange("Unit of Measure Code", Price."Unit of Measure Code");
        Price.SetRange("Minimum Quantity", 0, Quantity);
        if not Price.FindLast() then
            exit(false);
        exit(Price."Direct Unit Cost" <> 0);
    end;

    local procedure ReadString(
        var Argument: Record "Message Argument ori";
        Request: JsonObject;
        KeyName: Text;
        MaxLength: Integer;
        Required: Boolean;
        var Value: Text): Boolean
    var
        Token: JsonToken;
        Raw: Text;
    begin
        if not Request.Get(KeyName, Token) then begin
            if Required then
                Refuse(Argument, "Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, KeyName), KeyName);
            exit(not Required);
        end;
        Token.WriteTo(Raw);
        if not Token.IsValue() or (CopyStr(Raw, 1, 1) <> '"') then begin
            Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidErr, KeyName), KeyName);
            exit(false);
        end;
        Value := Token.AsValue().AsText();
        if Value.Trim() = '' then begin
            Refuse(Argument, "Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, KeyName), KeyName);
            exit(false);
        end;
        if (StrLen(Value) > MaxLength) or (Value <> Value.Trim()) then begin
            Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidErr, KeyName), KeyName);
            exit(false);
        end;
        exit(true);
    end;

    local procedure ReadInteger(
        var Argument: Record "Message Argument ori";
        Request: JsonObject;
        KeyName: Text;
        Required: Boolean;
        var Value: Integer): Boolean
    var
        Token: JsonToken;
        Raw: Text;
        Digit: Char;
    begin
        if not Request.Get(KeyName, Token) then begin
            if Required then
                Refuse(Argument, "Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, KeyName), KeyName);
            exit(not Required);
        end;
        Token.WriteTo(Raw);
        foreach Digit in Raw do
            if (Digit < '0') or (Digit > '9') then begin
                Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidErr, KeyName), KeyName);
                exit(false);
            end;
        if not Evaluate(Value, Raw, 9) then begin
            Refuse(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidErr, KeyName), KeyName);
            exit(false);
        end;
        exit(true);
    end;

    local procedure Refuse(
        var Argument: Record "Message Argument ori";
        ErrorCode: Enum "Bifrost Error Code ori";
        MessageText: Text;
        KeyName: Text)
    begin
        Argument.RespondWithError(ErrorCode, MessageText, KeyName, '', '', RetryLbl);
    end;
}
