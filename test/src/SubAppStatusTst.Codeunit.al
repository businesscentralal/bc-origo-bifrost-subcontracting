namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Proves this app answers Help.Apps.Get for its own id only, in 1033 and 1039.
/// </summary>
codeunit 97342 "Sub App Status Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        OriginalLeadTime: DateFormula;
        OriginalAssistedCompleted: Boolean;
        OriginalInfoLine: Boolean;
        OriginalsCaptured: Boolean;
        OriginalLegacyKnown: Boolean;
        OriginalLegacy: Boolean;
        OriginalBatch: Code[10];
        OriginalTemplate: Code[10];
        OriginalComponentLocation: Enum "Components at Location";
        OriginalDirectCost: Integer;
        FixtureTok: Label 'S41STAT', Locked = true;

    /// <summary>Without a worksheet template the app is not ready, names itself, and points at setup.</summary>
    [Test]
    procedure NotSetUp_ReportsStepsAndNextStep()
    begin
        Initialize();
        ClearWorksheet();
        AssertStatus(1033, false, 'Subcontracting.Setup.Configure', 'Save the subcontracting worksheet template and batch.', 'The subcontracting worksheet template and batch are not saved yet.', 'WORKSHEET', false);
        AssertStatus(1039, false, 'Subcontracting.Setup.Configure', 'Vistaðu sniðmát og hóp undirverktakavinnublaðs.', 'Sniðmát og hópur undirverktakavinnublaðs eru ekki vistuð enn.', 'WORKSHEET', false);
        RestoreCompany();
    end;

    /// <summary>A saved template, batch and finished wizard make the app ready and offer the worksheet read.</summary>
    [Test]
    procedure Ready_ReportsShowCardNextStep()
    begin
        Initialize();
        SaveWorksheet();
        CompleteWizard();
        AssertStatus(1033, true, 'Subcontracting.Worksheet.ShowCard', 'Read a subcontracting worksheet line.', 'Worksheet template S41STAT, batch S41STAT.', 'WORKSHEET', true);
        AssertStatus(1039, true, 'Subcontracting.Worksheet.ShowCard', 'Lestu línu á undirverktakavinnublaði.', 'Vinnublaðssniðmát S41STAT, hópur S41STAT.', 'WORKSHEET', true);
        AssertContractMentionsStatus();
        RestoreCompany();
    end;

    /// <summary>Template and batch saved, with the wizard still open, stays not ready on that one step.</summary>
    [Test]
    procedure OneStepLeft_IsNotReady()
    var
        Response: JsonObject;
    begin
        Initialize();
        SaveWorksheet();
        if WizardRegistered() then begin
            ResetWizard();
            Response := Detail(1033);
            Assert.IsFalse(ReadyOf(Response), 'An open wizard is not ready.');
            Assert.AreEqual('Subcontracting.Setup.Configure', TextOf(Response, 'nextMessageType'), 'The next action is setup.');
            Assert.AreEqual('Finish the Subcontracting Setup Wizard.', TextOf(Response, 'nextStep'), 'The next step names the wizard.');
            Assert.IsFalse(StepCompleted(Response, 'WIZARD'), 'The wizard step is open.');
            Assert.IsTrue(StepCompleted(Response, 'WORKSHEET'), 'The worksheet step is done.');
            Response := Detail(1039);
            Assert.AreEqual('Ljúktu uppsetningarhjálp undirverktaka.', TextOf(Response, 'nextStep'), 'Icelandic next step names the wizard.');
        end else begin
            ClearBatchOnly();
            Response := Detail(1033);
            Assert.IsFalse(ReadyOf(Response), 'A missing batch is not ready.');
            Assert.AreEqual('Save the subcontracting worksheet template and batch.', TextOf(Response, 'nextStep'), 'The next step names the worksheet.');
            Assert.IsFalse(StepCompleted(Response, 'WORKSHEET'), 'The worksheet step is open.');
        end;
        RestoreCompany();
    end;

    /// <summary>Foundation's entry does not receive this app's setup steps.</summary>
    [Test]
    procedure OtherApp_IsIgnored()
    var
        Response: JsonObject;
        Steps: JsonArray;
    begin
        Initialize();
        Response := DetailFor('Bifrost Foundation', 1033);
        if Response.Contains('setupSteps') then begin
            Steps := StepsOf(Response);
            Assert.IsFalse(HasStep(Steps, 'WORKSHEET'), 'Another app must not receive the worksheet step.');
            Assert.IsFalse(HasStep(Steps, 'MFGSETUP'), 'Another app must not receive the manufacturing step.');
            Assert.IsFalse(HasStep(Steps, 'WIZARD'), 'Another app must not receive the wizard step.');
        end;
        Response := Detail(1033);
        Assert.IsTrue(HasStep(StepsOf(Response), 'WORKSHEET'), 'This app still answers for itself.');
        RestoreCompany();
    end;

    local procedure AssertStatus(LanguageId: Integer; ExpectedReady: Boolean; ExpectedType: Text; ExpectedNext: Text; ExpectedNote: Text; StepCode: Text; StepDone: Boolean)
    var
        DetailResponse: JsonObject;
        Overview: JsonObject;
        Entry: JsonObject;
        Bucket: Text;
    begin
        DetailResponse := Detail(LanguageId);
        Assert.AreEqual('app', TextOf(DetailResponse, 'statusSource'), 'This app answers for itself.');
        Assert.AreEqual(ExpectedReady, ReadyOf(DetailResponse), 'Ready state.');
        Assert.AreEqual(ExpectedType, TextOf(DetailResponse, 'nextMessageType'), 'Next message type.');
        Assert.AreEqual(ExpectedNext, TextOf(DetailResponse, 'nextStep'), 'Next step.');
        Assert.IsTrue(DetailResponse.Contains('setupSteps'), 'Detail includes setup steps.');
        Assert.IsTrue(DetailResponse.Contains('notes'), 'Detail includes notes.');
        Assert.AreEqual(StepDone, StepCompleted(DetailResponse, StepCode), 'Step ' + StepCode);
        Assert.IsTrue(NotesContain(DetailResponse, ExpectedNote), 'Note: ' + ExpectedNote);
        Overview := OverviewResult(LanguageId);
        Assert.IsTrue(FindEntry(Overview, 'Bifrost Subcontracting', Entry, Bucket), 'Overview lists this app.');
        // An available update is listed only in updateAvailable, so that bucket does not say whether setup is finished.
        if Bucket = 'ready' then
            Assert.IsTrue(ExpectedReady, 'A ready-bucket app is ready.')
        else
            if Bucket = 'setupNotFinished' then
                Assert.IsFalse(ExpectedReady, 'An unfinished app is not ready.');
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'Overview names the app as the source.');
        Assert.IsFalse(Entry.Contains('setupSteps'), 'Overview omits setup steps.');
        Assert.AreEqual(ExpectedNext, TextOf(Entry, 'nextStep'), 'Overview next step.');
    end;

    local procedure AssertContractMentionsStatus()
    var
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        Request.Add('detail', 'full');
        Response := Dispatch("Message Type ori"::"Help.Implementation.Get", 'Subcontracting.Setup.Configure', Request, 1033);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Setup contract help succeeds.');
        Assert.IsTrue(ResponseText.Contains('Help.Apps.Get'), 'The setup contract says this app reports status to Help.Apps.Get.');
    end;

    local procedure Initialize()
    begin
        if not OriginalsCaptured then
            CaptureOriginals();
        RestoreCompany();
        EnsureFixture();
        SetLegacyOff();
    end;

    local procedure CaptureOriginals()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        ManufacturingSetup.SetLoadFields("Subcontracting Template Name", "Subcontracting Batch Name", "Create Prod. Order Info Line", "Component Direct Unit Cost", "Subc. Comp. Transfer Lead Time", "Subc. Default Comp. Location");
        ManufacturingSetup.Get();
        OriginalTemplate := ManufacturingSetup."Subcontracting Template Name";
        OriginalBatch := ManufacturingSetup."Subcontracting Batch Name";
        OriginalInfoLine := ManufacturingSetup."Create Prod. Order Info Line";
        OriginalDirectCost := ManufacturingSetup."Component Direct Unit Cost";
        OriginalLeadTime := ManufacturingSetup."Subc. Comp. Transfer Lead Time";
        OriginalComponentLocation := ManufacturingSetup."Subc. Default Comp. Location";
        OriginalLegacyKnown := TryReadLegacy(OriginalLegacy);
        if WizardRegistered() then
            OriginalAssistedCompleted := GuidedExperienceMgt.IsAssistedSetupComplete(ObjectType::Page, WizardPageId());
        OriginalsCaptured := true;
    end;

    local procedure RestoreCompany()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        if not OriginalsCaptured then
            exit;
        ManufacturingSetup.Get();
        ManufacturingSetup."Subcontracting Template Name" := OriginalTemplate;
        ManufacturingSetup."Subcontracting Batch Name" := OriginalBatch;
        ManufacturingSetup."Create Prod. Order Info Line" := OriginalInfoLine;
        ManufacturingSetup."Component Direct Unit Cost" := OriginalDirectCost;
        ManufacturingSetup."Subc. Comp. Transfer Lead Time" := OriginalLeadTime;
        ManufacturingSetup."Subc. Default Comp. Location" := OriginalComponentLocation;
        ManufacturingSetup.Modify();
        if OriginalLegacyKnown then
            SetLegacy(OriginalLegacy);
        if WizardRegistered() then
            if OriginalAssistedCompleted then
                GuidedExperienceMgt.CompleteAssistedSetup(ObjectType::Page, WizardPageId())
            else
                GuidedExperienceMgt.ResetAssistedSetup(ObjectType::Page, WizardPageId());
        DeleteFixture();
        Commit();
    end;

    local procedure EnsureFixture()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        if not ReqWkshTemplate.Get(FixtureTok) then begin
            ReqWkshTemplate.Init();
            ReqWkshTemplate.Name := FixtureTok;
            ReqWkshTemplate.Type := Enum::"Req. Worksheet Template Type"::Subcontracting;
            ReqWkshTemplate."Page ID" := Page::"Req. Worksheet";
            ReqWkshTemplate.Insert();
        end;
        if not RequisitionWkshName.Get(FixtureTok, FixtureTok) then begin
            RequisitionWkshName.Init();
            RequisitionWkshName."Worksheet Template Name" := FixtureTok;
            RequisitionWkshName.Name := FixtureTok;
            RequisitionWkshName.Insert();
        end;
        Commit();
    end;

    local procedure DeleteFixture()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionLine: Record "Requisition Line";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        RequisitionLine.SetRange("Worksheet Template Name", FixtureTok);
        RequisitionLine.SetRange("Journal Batch Name", FixtureTok);
        if not RequisitionLine.IsEmpty() then
            RequisitionLine.DeleteAll();
        if RequisitionWkshName.Get(FixtureTok, FixtureTok) then
            RequisitionWkshName.Delete();
        if ReqWkshTemplate.Get(FixtureTok) then
            ReqWkshTemplate.Delete();
    end;

    local procedure ClearWorksheet()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        ManufacturingSetup.Get();
        ManufacturingSetup."Subcontracting Template Name" := '';
        ManufacturingSetup."Subcontracting Batch Name" := '';
        ManufacturingSetup.Modify();
        Commit();
    end;

    local procedure ClearBatchOnly()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        ManufacturingSetup.Get();
        ManufacturingSetup."Subcontracting Template Name" := FixtureTok;
        ManufacturingSetup."Subcontracting Batch Name" := '';
        ManufacturingSetup.Modify();
        Commit();
    end;

    local procedure SaveWorksheet()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        ManufacturingSetup.Get();
        ManufacturingSetup.Validate("Subcontracting Template Name", FixtureTok);
        ManufacturingSetup.Validate("Subcontracting Batch Name", FixtureTok);
        ManufacturingSetup.Modify(true);
        Commit();
    end;

    local procedure CompleteWizard()
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        if WizardRegistered() then
            GuidedExperienceMgt.CompleteAssistedSetup(ObjectType::Page, WizardPageId());
    end;

    local procedure ResetWizard()
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        GuidedExperienceMgt.ResetAssistedSetup(ObjectType::Page, WizardPageId());
    end;

    local procedure WizardRegistered(): Boolean
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        exit(GuidedExperienceMgt.Exists(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, WizardPageId()));
    end;

    local procedure WizardPageId(): Integer
    begin
        exit(20505);
    end;

    local procedure SetLegacyOff()
    begin
        if OriginalLegacyKnown then
            SetLegacy(false);
    end;

    local procedure SetLegacy(Value: Boolean)
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        SetupRef: RecordRef;
        LegacyField: FieldRef;
        Index: Integer;
    begin
        ManufacturingSetup.Get();
        SetupRef.GetTable(ManufacturingSetup);
        for Index := 1 to SetupRef.FieldCount() do begin
            LegacyField := SetupRef.FieldIndex(Index);
            if LegacyField.Name() = 'Legacy Subcontracting' then begin
                LegacyField.Value := Value;
                SetupRef.Modify();
                Commit();
                exit;
            end;
        end;
    end;

    local procedure TryReadLegacy(var Value: Boolean): Boolean
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        SetupRef: RecordRef;
        LegacyField: FieldRef;
        Index: Integer;
    begin
        ManufacturingSetup.Get();
        SetupRef.GetTable(ManufacturingSetup);
        for Index := 1 to SetupRef.FieldCount() do begin
            LegacyField := SetupRef.FieldIndex(Index);
            if LegacyField.Name() = 'Legacy Subcontracting' then begin
                Value := LegacyField.Value();
                exit(true);
            end;
        end;
        exit(false);
    end;

    local procedure Detail(LanguageId: Integer): JsonObject
    begin
        exit(DetailFor('Bifrost Subcontracting', LanguageId));
    end;

    local procedure DetailFor(Subject: Text[250]; LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
        Response: JsonObject;
        Result: JsonObject;
        Token: JsonToken;
    begin
        Response := Dispatch("Message Type ori"::"Help.Apps.Get", Subject, Request, LanguageId);
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Help.Apps.Get succeeds for ' + Subject);
        Response.Get('result', Token);
        Result := Token.AsObject();
        exit(Result);
    end;

    local procedure OverviewResult(LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
        Response: JsonObject;
        Result: JsonObject;
        Token: JsonToken;
    begin
        Response := Dispatch("Message Type ori"::"Help.Apps.Get", '', Request, LanguageId);
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Help.Apps.Get overview succeeds.');
        Response.Get('result', Token);
        Result := Token.AsObject();
        exit(Result);
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; Subject: Text[250]; Request: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        Input: BigText;
        ResponseBody: BigText;
        ResponseStream: InStream;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        PreviousLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        Response: JsonObject;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Request.WriteTo(RequestText);
        Input.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", Subject, 'sub-app-status-test', 'text/json', Input, TaskId, LanguageId, MessageId, ResponseBlob, ContentType, ResponseTime, true);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseBody.Read(ResponseStream);
        ResponseBody.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Dispatcher returns JSON.');
        exit(Response);
    end;

    local procedure FindEntry(Result: JsonObject; AppName: Text; var Entry: JsonObject; var Bucket: Text): Boolean
    begin
        if FindInBucket(Result, 'ready', AppName, Entry) then begin
            Bucket := 'ready';
            exit(true);
        end;
        if FindInBucket(Result, 'setupNotFinished', AppName, Entry) then begin
            Bucket := 'setupNotFinished';
            exit(true);
        end;
        if FindInBucket(Result, 'updateAvailable', AppName, Entry) then begin
            Bucket := 'updateAvailable';
            exit(true);
        end;
        exit(false);
    end;

    local procedure FindInBucket(Result: JsonObject; BucketName: Text; AppName: Text; var Entry: JsonObject): Boolean
    var
        Token: JsonToken;
        Item: JsonToken;
        Items: JsonArray;
    begin
        if not Result.Get(BucketName, Token) then
            exit(false);
        Items := Token.AsArray();
        foreach Item in Items do begin
            Entry := Item.AsObject();
            if TextOf(Entry, 'name') = AppName then
                exit(true);
        end;
        exit(false);
    end;

    local procedure StepCompleted(Result: JsonObject; StepCode: Text): Boolean
    var
        Step: JsonObject;
    begin
        Assert.IsTrue(FindStep(StepsOf(Result), StepCode, Step), 'Missing step ' + StepCode);
        exit(BoolOf(Step, 'completed'));
    end;

    local procedure HasStep(Steps: JsonArray; StepCode: Text): Boolean
    var
        Step: JsonObject;
    begin
        exit(FindStep(Steps, StepCode, Step));
    end;

    local procedure FindStep(Steps: JsonArray; StepCode: Text; var Step: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        foreach Token in Steps do begin
            Step := Token.AsObject();
            if TextOf(Step, 'code') = StepCode then
                exit(true);
        end;
        exit(false);
    end;

    local procedure StepsOf(Result: JsonObject): JsonArray
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Result.Get('setupSteps', Token), 'setupSteps is present.');
        exit(Token.AsArray());
    end;

    local procedure NotesContain(Result: JsonObject; Expected: Text): Boolean
    var
        Token: JsonToken;
        Note: JsonToken;
        Notes: JsonArray;
    begin
        if not Result.Get('notes', Token) then
            exit(false);
        Notes := Token.AsArray();
        foreach Note in Notes do
            if Note.AsValue().AsText() = Expected then
                exit(true);
        exit(false);
    end;

    local procedure ReadyOf(Result: JsonObject): Boolean
    begin
        exit(BoolOf(Result, 'ready'));
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Object.Get(Name, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure BoolOf(Object: JsonObject; Name: Text): Boolean
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Object.Get(Name, Token), 'Missing boolean ' + Name);
        exit(Token.AsValue().AsBoolean());
    end;
}
