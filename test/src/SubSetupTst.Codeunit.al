namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Foundation.Company;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Origo.Bifrost;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.Setup.Configure through the Foundation dispatcher on self-created data.
/// </summary>
codeunit 97334 "Sub Setup Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        OriginalLeadTime: DateFormula;
        OriginalAssistedCompleted: Boolean;
        OriginalInfoLine: Boolean;
        OriginalLegacy: Boolean;
        OriginalsCaptured: Boolean;
        OriginalBatch: Code[10];
        OriginalManufacturingLocation: Code[10];
        OriginalLocationCode: Code[10];
        OriginalTemplate: Code[10];
        OriginalComponentLocation: Enum "Components at Location";
        OriginalDirectCost: Integer;

    /// <summary>Company defaults are saved and the assisted setup is completed. A second call keeps those values.</summary>
    [Test]
    procedure Configure_HappyPath_SavesDefaultsAndCompletesSetup()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        LeadTime: DateFormula;
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A subcontracting worksheet template and batch, and the company's current setup.
        Initialize();
        // [WHEN] The assisted setup is configured with the wizard's company defaults.
        ResponseText := RunText(FullRequest());
        // [THEN] Manufacturing Setup stores those defaults and the wizard is complete.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), 'The request should succeed: ' + ResponseText);
        if WizardRegistered() then begin
            Assert.IsTrue(ResponseText.Contains('"assistedSetupCompleted":true'), 'Assisted setup should be completed: ' + ResponseText);
            Assert.IsFalse(ResponseText.Contains('AssistedSetupNotAvailable'), 'No warning is expected when the wizard exists: ' + ResponseText);
        end else begin
            // Wizard not registered: the flag is false and a low-severity warning is returned; template and batch are still saved below.
            Assert.IsTrue(ResponseText.Contains('"assistedSetupCompleted":false'), 'Without the wizard the flag should be false: ' + ResponseText);
            Assert.IsTrue(ResponseText.Contains('"code":"AssistedSetupNotAvailable"'), 'Without the wizard a warning is expected: ' + ResponseText);
            Assert.IsTrue(ResponseText.Contains('"severity":"low"'), 'The warning should be low severity: ' + ResponseText);
        end;
        ManufacturingSetup.Get();
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Template Name", 'The worksheet template should be saved.');
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Batch Name", 'The worksheet batch should be saved.');
        Assert.IsTrue(ManufacturingSetup."Create Prod. Order Info Line", 'The information-line flag should be saved.');
        Assert.AreEqual(ManufacturingSetup."Component Direct Unit Cost"::"Prod. Order Component", ManufacturingSetup."Component Direct Unit Cost", 'The component cost source should be saved.');
        Assert.IsTrue(Evaluate(LeadTime, '2D', 9), '2D should be a date formula.');
        Assert.AreEqual(LeadTime, ManufacturingSetup."Subc. Comp. Transfer Lead Time", 'The transfer lead time should be saved.');
        Assert.AreEqual(ManufacturingSetup."Subc. Default Comp. Location"::Purchase, ManufacturingSetup."Subc. Default Comp. Location", 'The component location source should be saved.');
        // [WHEN] The same request is sent again.
        ResponseText := RunText(FullRequest());
        // [THEN] The call is idempotent.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), 'The repeated request should succeed: ' + ResponseText);
        ManufacturingSetup.Get();
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Template Name", 'The repeated call should keep the template.');
        if WizardRegistered() then
            Assert.IsTrue(AssistedSetupCompleted(), 'Assisted setup should stay completed.');
        RestoreCompany();
    end;

    /// <summary>Where the wizard is not registered, the defaults are saved, the flag is false and a low-severity warning says why, in English and Icelandic.</summary>
    [Test]
    procedure Configure_WizardNotRegistered_SavedWithWarning()
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        Initialize();
        GuidedExperienceMgt.Remove(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, WizardPageId());
        Commit();
        Assert.IsFalse(WizardRegistered(), 'The wizard should not be registered for this test.');
        AssertNotRegisteredWarning(1033, 'The Subcontracting setup wizard is not registered in this company yet, so it was not marked as completed. The template and batch were saved. Open Assisted Setup in Business Central once and send the request again.');
        AssertNotRegisteredWarning(1039, 'Uppsetningarhjálp undirverktaka er ekki enn skráð í þessu fyrirtæki og var því ekki merkt sem lokið. Sniðmátið og hópurinn voru vistuð. Opnaðu Uppsetningu með hjálp í Business Central einu sinni og sendu beiðnina aftur.');
        RegisterWizard();
        RestoreCompany();
    end;

    local procedure AssertNotRegisteredWarning(LanguageId: Integer; ExpectedMessage: Text)
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        Response: JsonObject;
        Token: JsonToken;
        Warning: JsonObject;
        ResponseText: Text;
    begin
        ResponseText := RunInLanguage(FullRequest(), LanguageId);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), ResponseText);
        Assert.AreEqual('false', TextOf(Response, 'assistedSetupCompleted'), ResponseText);
        Assert.IsTrue(Response.Get('warnings', Token), ResponseText);
        Assert.AreEqual(1, Token.AsArray().Count(), ResponseText);
        Token.AsArray().Get(0, Token);
        Warning := Token.AsObject();
        Assert.AreEqual('AssistedSetupNotAvailable', TextOf(Warning, 'code'), ResponseText);
        Assert.AreEqual('low', TextOf(Warning, 'severity'), ResponseText);
        Assert.AreEqual(ExpectedMessage, TextOf(Warning, 'message'), ResponseText);
        ManufacturingSetup.Get();
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Template Name", 'The worksheet template should be saved.');
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Batch Name", 'The worksheet batch should be saved.');
    end;

    local procedure RegisterWizard()
    var
        AssistedSetup: TestPage "Assisted Setup";
    begin
        AssistedSetup.OpenView();
        AssistedSetup.Close();
    end;

    /// <summary>A missing template key is refused and Manufacturing Setup is unchanged.</summary>
    [Test]
    procedure Configure_MissingTemplate_Refused()
    var
        TemplateBefore: Code[10];
        ResponseText: Text;
    begin
        // [GIVEN] The company's current worksheet template.
        Initialize();
        TemplateBefore := CurrentTemplate();
        // [WHEN] The template key is omitted.
        ResponseText := RunText('{"journalBatchName":"S17CFG"}');
        // [THEN] The call is a missing-parameter refusal and setup is unchanged.
        Assert.IsTrue(ResponseText.Contains('MissingParameter'), 'The refusal should be a MissingParameter code: ' + ResponseText);
        Assert.AreEqual(TemplateBefore, CurrentTemplate(), 'A missing key must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>An unknown key is refused and Manufacturing Setup is unchanged.</summary>
    [Test]
    procedure Configure_UnknownKey_Refused()
    var
        TemplateBefore: Code[10];
        ResponseText: Text;
    begin
        // [GIVEN] The company's current worksheet template.
        Initialize();
        TemplateBefore := CurrentTemplate();
        // [WHEN] The request contains a key this type does not accept.
        ResponseText := RunText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","skip":true}');
        // [THEN] The unknown key is refused and setup is unchanged.
        Assert.IsTrue(ResponseText.Contains('UnknownParameter'), 'The refusal should be an UnknownParameter code: ' + ResponseText);
        Assert.AreEqual(TemplateBefore, CurrentTemplate(), 'An unknown key must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>A planning worksheet template is refused and Manufacturing Setup is unchanged.</summary>
    [Test]
    procedure Configure_PlanningTemplate_Refused()
    var
        TemplateBefore: Code[10];
        ResponseText: Text;
    begin
        // [GIVEN] A planning worksheet template, which is not subcontracting.
        Initialize();
        CreatePlanningTemplate();
        TemplateBefore := CurrentTemplate();
        // [WHEN] Setup is asked to use that template.
        ResponseText := RunText('{"worksheetTemplateName":"S17PLAN","journalBatchName":"S17CFG"}');
        // [THEN] Business Central's template type is refused and setup is unchanged.
        Assert.IsTrue(ResponseText.Contains('PreconditionFailed'), 'The refusal should be a PreconditionFailed code: ' + ResponseText);
        Assert.AreEqual(TemplateBefore, CurrentTemplate(), 'A planning template must not be saved.');
        DeletePlanningTemplate();
        RestoreCompany();
    end;

    /// <summary>A lead time that is not a date formula is refused and Manufacturing Setup is unchanged.</summary>
    [Test]
    procedure Configure_BadLeadTime_Refused()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        LeadTimeBefore: DateFormula;
        ResponseText: Text;
    begin
        // [GIVEN] The company's current transfer lead time.
        Initialize();
        ManufacturingSetup.Get();
        LeadTimeBefore := ManufacturingSetup."Subc. Comp. Transfer Lead Time";
        // [WHEN] The lead time is not a date formula.
        ResponseText := RunText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","componentTransferLeadTime":"tomorrow"}');
        // [THEN] The value is refused and the stored lead time is unchanged.
        Assert.IsTrue(ResponseText.Contains('InvalidParameterFormat'), 'The refusal should be an InvalidParameterFormat code: ' + ResponseText);
        ManufacturingSetup.Get();
        Assert.AreEqual(LeadTimeBefore, ManufacturingSetup."Subc. Comp. Transfer Lead Time", 'An invalid lead time must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>An omitted optional flag keeps the value already stored.</summary>
    [Test]
    procedure Configure_OmittedInfoLine_KeepsStoredValue()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        ResponseText: Text;
    begin
        // [GIVEN] Create Prod. Order Info Line is already true.
        Initialize();
        ManufacturingSetup.Get();
        ManufacturingSetup."Create Prod. Order Info Line" := true;
        ManufacturingSetup.Modify();
        Commit();
        // [WHEN] Setup is configured without that key.
        ResponseText := RunText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG"}');
        // [THEN] The template is saved and the omitted flag stays true.
        Assert.IsTrue(ResponseText.Contains('"status":"Success"'), ResponseText);
        ManufacturingSetup.Get();
        Assert.AreEqual('S17CFG', ManufacturingSetup."Subcontracting Template Name", 'The template should be saved.');
        Assert.IsTrue(ManufacturingSetup."Create Prod. Order Info Line", 'An omitted optional key must keep the stored value.');
        RestoreCompany();
    end;

    /// <summary>Company without a company location code is refused before any write, in English and Icelandic.</summary>
    [Test]
    procedure Configure_CompanyWithoutLocation_PreconditionFailed()
    begin
        Initialize();
        SetLegacy(false);
        SetLocations('', '');
        AssertLocationRefused('Company', 1033, 'Location Code is blank in Company Information', 'Fill in Location Code in Company Information, or send another value.');
        AssertLocationRefused('Company', 1039, 'Reiturinn Kóði birgðageymslu í Stofngögnum er auður', 'Fylltu út reitinn Kóði birgðageymslu í Stofngögnum eða sendu annað gildi.');
        RestoreCompany();
    end;

    /// <summary>Manufacturing without Components at Location is refused before any write, in English and Icelandic.</summary>
    [Test]
    procedure Configure_ManufacturingWithoutLocation_PreconditionFailed()
    begin
        Initialize();
        SetLegacy(false);
        SetLocations('', '');
        AssertLocationRefused('Manufacturing', 1033, 'Components at Location is blank in Manufacturing Setup', 'Fill in Components at Location in Manufacturing Setup, or send another value.');
        AssertLocationRefused('Manufacturing', 1039, 'Reiturinn Íhlutir á staðnum í Framleiðslugrunni er auður', 'Fylltu út reitinn Íhlutir á staðnum í Framleiðslugrunni eða sendu annað gildi.');
        RestoreCompany();
    end;

    /// <summary>Each source is saved when the location it needs is filled in; Purchase and an omitted value need nothing.</summary>
    [Test]
    procedure Configure_LocationSourceConditionMet_Saved()
    begin
        Initialize();
        SetLegacy(false);
        SetLocations('', '');
        AssertLocationSaved('Purchase');
        Assert.IsTrue(RunText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG"}').Contains('"status":"Success"'), 'An omitted source needs no location.');
        SetLocations(TestLocationCode(), '');
        AssertLocationSaved('Company');
        SetLocations('', TestLocationCode());
        AssertLocationSaved('Manufacturing');
        RestoreCompany();
    end;

    /// <summary>With Legacy Subcontracting on, Business Central checks neither source, so the calls keep working.</summary>
    [Test]
    procedure Configure_LegacyOnBlankLocations_Saved()
    begin
        Initialize();
        if not SetLegacy(true) then begin
            RestoreCompany();
            exit;
        end;
        SetLocations('', '');
        AssertLocationSaved('Company');
        AssertLocationSaved('Manufacturing');
        RestoreCompany();
    end;

    /// <summary>A caller without write permission is refused for permission before the location is checked.</summary>
    [Test]
    procedure Configure_NoSetupWriteBlankLocation_PermissionDenied()
    var
        Runner: Codeunit "Sub Setup Run ori";
        Ran: Boolean;
    begin
        Initialize();
        SetLegacy(false);
        SetLocations('', '');
        Runner.SetRequest(LocationRequest('Company'));
        LibraryLowerPermissions.SetExactPermissionSet('D365 Read');
        LibraryLowerPermissions.AddPermissionSet('BIFROST Subc ori');
        LibraryLowerPermissions.AddPermissionSet('Subc Tst Run ori');
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(Ran, 'The permission refusal must come back as a response: ' + GetLastErrorText());
        Assert.IsTrue(Runner.GetResponse().Contains('PermissionDenied'), 'The refusal code should be PermissionDenied: ' + Runner.GetResponse());
        RestoreCompany();
    end;

    local procedure LocationRequest(Source: Text): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","defaultComponentLocation":"%1"}', Source));
    end;

    local procedure AssertLocationRefused(Source: Text; LanguageId: Integer; ErrorStart: Text; NextStep: Text)
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        Before: Enum "Components at Location";
        TemplateBefore: Code[10];
        Response: JsonObject;
        ResponseText: Text;
    begin
        TemplateBefore := CurrentTemplate();
        ManufacturingSetup.Get();
        Before := ManufacturingSetup."Subc. Default Comp. Location";
        ResponseText := RunInLanguage(LocationRequest(Source), LanguageId);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Error', StatusOf(Response), ResponseText);
        Assert.AreEqual('PreconditionFailed', TextOf(Response, 'code'), ResponseText);
        Assert.AreEqual('defaultComponentLocation', TextOf(Response, 'parameter'), ResponseText);
        Assert.AreEqual(Source, TextOf(Response, 'received'), ResponseText);
        Assert.AreEqual(NextStep, TextOf(Response, 'nextStep'), ResponseText);
        Assert.IsTrue(ResponseText.Contains(ErrorStart), ResponseText);
        Assert.AreEqual(TemplateBefore, CurrentTemplate(), 'A refused call must not save the template.');
        ManufacturingSetup.Get();
        Assert.AreEqual(Before, ManufacturingSetup."Subc. Default Comp. Location", 'A refused call must not save the source.');
    end;

    local procedure RunInLanguage(RequestText: Text; LanguageId: Integer) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        ResponseContentType: Text[100];
        ResponseTime: Duration;
        PreviousLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
    begin
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.Setup.Configure", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
    end;

    local procedure AssertLocationSaved(Source: Text)
    var
        Response: JsonObject;
        ResponseText: Text;
    begin
        ResponseText := RunText(LocationRequest(Source));
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), Source + ': ' + ResponseText);
        Assert.AreEqual(Source, TextOf(Response, 'defaultComponentLocation'), ResponseText);
    end;

    local procedure TextOf(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure TestLocationCode(): Code[10]
    var
        Location: Record Location;
    begin
        Location.SetRange("Use As In-Transit", false);
        Location.FindFirst();
        exit(Location.Code);
    end;

    local procedure SetLocations(CompanyLocation: Code[10]; ManufacturingLocation: Code[10])
    var
        CompanyInformation: Record "Company Information";
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        CompanyInformation.Get();
        CompanyInformation."Location Code" := CompanyLocation;
        CompanyInformation.Modify();
        ManufacturingSetup.Get();
        ManufacturingSetup."Components at Location" := ManufacturingLocation;
        ManufacturingSetup.Modify();
        Commit();
    end;

    // The switch is obsolete at Microsoft, so it is set by field name. False means the field does not exist.
    local procedure SetLegacy(Value: Boolean): Boolean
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
                LegacyField.Value(Value);
                SetupRef.Modify();
                Commit();
                exit(true);
            end;
        end;
        exit(false);
    end;

    /// <summary>A user who cannot change Manufacturing Setup is refused with PermissionDenied.</summary>
    [Test]
    procedure Configure_NoSetupWrite_PermissionDenied()
    var
        Runner: Codeunit "Sub Setup Run ori";
        TemplateBefore: Code[10];
        Ran: Boolean;
    begin
        // [GIVEN] Read access, including BIFROST Subc ori, and no permission to modify Manufacturing Setup.
        // SetExactPermissionSet avoids the All Objects grant that SetRead adds, which would still allow the write.
        Initialize();
        TemplateBefore := CurrentTemplate();
        Runner.SetRequest(FullRequest());
        LibraryLowerPermissions.SetExactPermissionSet('D365 Read');
        LibraryLowerPermissions.AddPermissionSet('BIFROST Subc ori');
        LibraryLowerPermissions.AddPermissionSet('Subc Tst Run ori');
        // [WHEN] The user configures subcontracting. Codeunit.Run is required because the dispatcher inserts a message.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The call is refused with PermissionDenied and setup is unchanged.
        Assert.IsTrue(Ran, 'The permission refusal must come back as a response: ' + GetLastErrorText());
        Assert.IsTrue(Runner.GetResponse().Contains('"status":"Error"'), 'Expected a read-only error response: ' + Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('PermissionDenied'), 'The refusal code should be PermissionDenied: ' + Runner.GetResponse());
        Assert.AreEqual(TemplateBefore, CurrentTemplate(), 'A permission refusal must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in English.</summary>
    [Test]
    procedure Configure_WrongJsonType_Refused_English()
    begin
        CheckConfigureJsonTypes(1033);
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Configure_WrongJsonType_Refused_Icelandic()
    begin
        CheckConfigureJsonTypes(1039);
    end;

    /// <summary>A caller who cannot change Manufacturing Setup gets the same wrong-type refusal.</summary>
    [Test]
    procedure Configure_WrongJsonType_LowerPermissions_Refused()
    var
        Runner: Codeunit "Sub Setup Run ori";
        SetupBefore: Text;
        Ran: Boolean;
    begin
        // [GIVEN] Read access and BIFROST Subc ori only.
        Initialize();
        SetupBefore := SetupSnapshot();
        Runner.SetRequest('{"worksheetTemplateName":{"invalidShape":true},"journalBatchName":"S17CFG"}');
        LibraryLowerPermissions.SetExactPermissionSet('D365 Read');
        LibraryLowerPermissions.AddPermissionSet('BIFROST Subc ori');
        LibraryLowerPermissions.AddPermissionSet('Subc Tst Run ori');
        // [WHEN] The template name is an object.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The value is refused as malformed and setup is unchanged.
        Assert.IsTrue(Ran, 'The refusal must come back as a response: ' + GetLastErrorText());
        Assert.IsTrue(Runner.GetResponse().Contains('InvalidParameterFormat'), Runner.GetResponse());
        Assert.AreEqual(SetupBefore, SetupSnapshot(), 'A refusal must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in English.</summary>
    [Test]
    procedure Configure_NullKey_Refused_English()
    begin
        CheckConfigureNullKeys(1033);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure Configure_NullKey_Refused_Icelandic()
    begin
        CheckConfigureNullKeys(1039);
    end;

    /// <summary>Issue #82: a caller who cannot change Manufacturing Setup gets the same null refusal.</summary>
    [Test]
    procedure Configure_NullKey_LowerPermissions_Refused()
    var
        Runner: Codeunit "Sub Setup Run ori";
        SetupBefore: Text;
        Ran: Boolean;
    begin
        // [GIVEN] Read access and BIFROST Subc ori only.
        Initialize();
        SetupBefore := SetupSnapshot();
        Runner.SetRequest(NullRequest(FullRequest(), 'componentTransferLeadTime'));
        LibraryLowerPermissions.SetExactPermissionSet('D365 Read');
        LibraryLowerPermissions.AddPermissionSet('BIFROST Subc ori');
        LibraryLowerPermissions.AddPermissionSet('Subc Tst Run ori');
        // [WHEN] An optional key is null.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        // [THEN] The value is refused as malformed and setup is unchanged.
        Assert.IsTrue(Ran, 'The refusal must come back as a response: ' + GetLastErrorText());
        Assert.IsTrue(Runner.GetResponse().Contains('InvalidParameterFormat'), Runner.GetResponse());
        Assert.AreEqual(SetupBefore, SetupSnapshot(), 'A refusal must not change Manufacturing Setup.');
        RestoreCompany();
    end;

    /// <summary>Issue #82: an empty optional key keeps its own refusal, which asks for a non-empty string.</summary>
    [Test]
    procedure Configure_EmptyOptionalKey_RefusedAsBefore()
    var
        Response: JsonObject;
        KeyName: Text;
    begin
        Initialize();
        foreach KeyName in 'componentDirectUnitCost,componentTransferLeadTime,defaultComponentLocation'.Split(',') do begin
            Response := AssertConfigureRefused(StrSubstNo('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","%1":""}', KeyName), 'InvalidParameterFormat', KeyName, MissingNextStep(1033), 1033);
            Assert.AreEqual('A non-empty string', TextOf(Response, 'expected'), 'An empty value keeps its own refusal.');
        end;
        RestoreCompany();
    end;

    local procedure FullRequest(): Text
    begin
        exit('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","createProdOrderInfoLine":true,"componentDirectUnitCost":"Prod. Order Component","componentTransferLeadTime":"2D","defaultComponentLocation":"Purchase"}');
    end;

    local procedure Initialize()
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        CaptureOriginals();
        RestoreCompany();
        EnsureFixture();
    end;

    local procedure CaptureOriginals()
    var
        CompanyInformation: Record "Company Information";
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        if OriginalsCaptured then
            exit;
        ManufacturingSetup.Get();
        OriginalTemplate := ManufacturingSetup."Subcontracting Template Name";
        OriginalManufacturingLocation := ManufacturingSetup."Components at Location";
        OriginalLegacy := LegacyIsOn();
        OriginalBatch := ManufacturingSetup."Subcontracting Batch Name";
        OriginalInfoLine := ManufacturingSetup."Create Prod. Order Info Line";
        OriginalDirectCost := ManufacturingSetup."Component Direct Unit Cost";
        OriginalLeadTime := ManufacturingSetup."Subc. Comp. Transfer Lead Time";
        OriginalComponentLocation := ManufacturingSetup."Subc. Default Comp. Location";
        OriginalAssistedCompleted := AssistedSetupCompleted();
        CompanyInformation.SetLoadFields("Location Code");
        CompanyInformation.Get();
        OriginalLocationCode := CompanyInformation."Location Code";
        OriginalsCaptured := true;
    end;

    local procedure LegacyIsOn(): Boolean
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        SetupRef: RecordRef;
        LegacyField: FieldRef;
        Index: Integer;
        Result: Boolean;
    begin
        ManufacturingSetup.Get();
        SetupRef.GetTable(ManufacturingSetup);
        for Index := 1 to SetupRef.FieldCount() do begin
            LegacyField := SetupRef.FieldIndex(Index);
            if LegacyField.Name() = 'Legacy Subcontracting' then
                Result := LegacyField.Value();
        end;
        exit(Result);
    end;

    local procedure RestoreAssistedSetup()
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        if not WizardRegistered() then
            RegisterWizard();
        if not WizardRegistered() then
            exit;
        if OriginalAssistedCompleted then
            GuidedExperienceMgt.CompleteAssistedSetup(ObjectType::Page, WizardPageId())
        else
            GuidedExperienceMgt.ResetAssistedSetup(ObjectType::Page, WizardPageId());
    end;

    local procedure RestoreCompany()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        if not OriginalsCaptured then
            exit;
        RestoreCompanyLocation();
        SetLegacy(OriginalLegacy);
        ManufacturingSetup.Get();
        ManufacturingSetup."Components at Location" := OriginalManufacturingLocation;
        ManufacturingSetup."Subcontracting Template Name" := OriginalTemplate;
        ManufacturingSetup."Subcontracting Batch Name" := OriginalBatch;
        ManufacturingSetup."Create Prod. Order Info Line" := OriginalInfoLine;
        ManufacturingSetup."Component Direct Unit Cost" := OriginalDirectCost;
        ManufacturingSetup."Subc. Comp. Transfer Lead Time" := OriginalLeadTime;
        ManufacturingSetup."Subc. Default Comp. Location" := OriginalComponentLocation;
        ManufacturingSetup.Modify();
        RestoreAssistedSetup();
        Commit();
        DeleteFixture();
    end;

    local procedure DeleteFixture()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionLine: Record "Requisition Line";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        RequisitionLine.SetRange("Worksheet Template Name", 'S17CFG');
        RequisitionLine.SetRange("Journal Batch Name", 'S17CFG');
        if not RequisitionLine.IsEmpty() then
            RequisitionLine.DeleteAll();
        if RequisitionWkshName.Get('S17CFG', 'S17CFG') then
            RequisitionWkshName.Delete();
        if ReqWkshTemplate.Get('S17CFG') then
            ReqWkshTemplate.Delete();
        Commit();
    end;

    local procedure RestoreCompanyLocation()
    var
        CompanyInformation: Record "Company Information";
    begin
        if not OriginalsCaptured then
            exit;
        CompanyInformation.Get();
        if CompanyInformation."Location Code" = OriginalLocationCode then
            exit;
        CompanyInformation."Location Code" := OriginalLocationCode;
        CompanyInformation.Modify();
        Commit();
    end;

    local procedure EnsureFixture()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        if not ReqWkshTemplate.Get('S17CFG') then begin
            ReqWkshTemplate.Init();
            ReqWkshTemplate.Name := 'S17CFG';
            ReqWkshTemplate.Type := Enum::"Req. Worksheet Template Type"::Subcontracting;
            ReqWkshTemplate."Page ID" := Page::"Req. Worksheet";
            ReqWkshTemplate.Insert();
        end;
        if not RequisitionWkshName.Get('S17CFG', 'S17CFG') then begin
            RequisitionWkshName.Init();
            RequisitionWkshName."Worksheet Template Name" := 'S17CFG';
            RequisitionWkshName.Name := 'S17CFG';
            RequisitionWkshName.Insert();
        end;
        Commit();
    end;

    local procedure CreatePlanningTemplate()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
    begin
        if ReqWkshTemplate.Get('S17PLAN') then
            exit;
        ReqWkshTemplate.Init();
        ReqWkshTemplate.Name := 'S17PLAN';
        ReqWkshTemplate.Type := Enum::"Req. Worksheet Template Type"::Planning;
        ReqWkshTemplate."Page ID" := Page::"Req. Worksheet";
        ReqWkshTemplate.Insert();
        Commit();
    end;

    local procedure DeletePlanningTemplate()
    var
        ReqWkshTemplate: Record "Req. Wksh. Template";
    begin
        if ReqWkshTemplate.Get('S17PLAN') then
            ReqWkshTemplate.Delete();
    end;

    local procedure CurrentTemplate(): Code[10]
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        ManufacturingSetup.SetLoadFields("Subcontracting Template Name");
        ManufacturingSetup.Get();
        exit(ManufacturingSetup."Subcontracting Template Name");
    end;

    local procedure AssistedSetupCompleted(): Boolean
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        if not WizardRegistered() then
            exit(false);
        exit(GuidedExperienceMgt.IsAssistedSetupComplete(ObjectType::Page, WizardPageId()));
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

    local procedure RunText(RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.Setup.Configure", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
    end;

    local procedure StatusOf(Response: JsonObject): Text
    var
        Token: JsonToken;
    begin
        if Response.Get('status', Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure CheckConfigureJsonTypes(LanguageId: Integer)
    begin
        // [GIVEN] A subcontracting worksheet template and batch, and the company's current setup.
        Initialize();
        // [WHEN] The template name is an object or an array. [THEN] The value is refused as malformed.
        AssertNotText('{"worksheetTemplateName":{"invalidShape":true},"journalBatchName":"S17CFG"}', 'worksheetTemplateName', LanguageId);
        AssertNotText('{"worksheetTemplateName":["S17CFG"],"journalBatchName":"S17CFG"}', 'worksheetTemplateName', LanguageId);
        AssertNotText('{"worksheetTemplateName":"S17CFG","journalBatchName":{}}', 'journalBatchName', LanguageId);
        // [WHEN] An optional text key is an object. [THEN] That key is refused.
        AssertNotText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","componentDirectUnitCost":{}}', 'componentDirectUnitCost', LanguageId);
        AssertNotText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","componentTransferLeadTime":{}}', 'componentTransferLeadTime', LanguageId);
        AssertNotText('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","defaultComponentLocation":{}}', 'defaultComponentLocation', LanguageId);
        // [WHEN] The template name is absent or empty. [THEN] It is still a missing key.
        AssertConfigureRefused('{"journalBatchName":"S17CFG"}', 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId), LanguageId);
        AssertConfigureRefused('{"worksheetTemplateName":"","journalBatchName":"S17CFG"}', 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId), LanguageId);
        // [WHEN] A value is too long. [THEN] The next step asks for a correction.
        AssertConfigureRefused('{"worksheetTemplateName":"12345678901","journalBatchName":"S17CFG"}', 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep(LanguageId), LanguageId);
        AssertConfigureRefused('{"worksheetTemplateName":"S17CFG","journalBatchName":"S17CFG","defaultComponentLocation":"1234567890123456789012345678901"}', 'InvalidParameterFormat', 'defaultComponentLocation', CorrectNextStep(LanguageId), LanguageId);
        // [WHEN] The template name is a number. [THEN] It is read as text, as before.
        Assert.AreEqual('RecordNotFound', TextOf(ConfigureInLanguage('{"worksheetTemplateName":987654321,"journalBatchName":"S17CFG"}', LanguageId), 'code'), 'A number is read as its text.');
        RestoreCompany();
    end;

    local procedure AssertNotText(RequestText: Text; KeyName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
    begin
        Response := AssertConfigureRefused(RequestText, 'InvalidParameterFormat', KeyName, CorrectNextStep(LanguageId), LanguageId);
        Assert.AreEqual(NotTextMessage(KeyName, LanguageId), TextOf(Response, 'error'), 'The message names the wrong type.');
        Assert.AreEqual(ExpectedString(LanguageId), TextOf(Response, 'expected'), 'The refusal says what is expected.');
    end;

    local procedure CheckConfigureNullKeys(LanguageId: Integer)
    var
        SetupBefore: Text;
        KeyName: Text;
    begin
        // [GIVEN] A subcontracting worksheet template and batch, and the company's current setup.
        Initialize();
        SetupBefore := SetupSnapshot();
        // [WHEN] One key is null in an otherwise valid request. [THEN] It is refused with the text guidance and nothing is saved.
        foreach KeyName in 'worksheetTemplateName,journalBatchName,componentDirectUnitCost,componentTransferLeadTime,defaultComponentLocation'.Split(',') do begin
            AssertNullTexts(ConfigureInLanguage(NullRequest(FullRequest(), KeyName), LanguageId), KeyName, NotTextMessage(KeyName, LanguageId), ExpectedString(LanguageId), CorrectNextStep(LanguageId));
            Assert.AreEqual(SetupBefore, SetupSnapshot(), 'A refusal must not change Manufacturing Setup or the assisted setup.');
        end;
        RestoreCompany();
    end;

    local procedure NullRequest(RequestText: Text; KeyName: Text) NullText: Text
    var
        RequestJson: JsonObject;
        NullValue: JsonValue;
    begin
        // An otherwise valid request with one key set to null.
        RequestJson.ReadFrom(RequestText);
        NullValue.SetValueToNull();
        if RequestJson.Contains(KeyName) then
            RequestJson.Replace(KeyName, NullValue)
        else
            RequestJson.Add(KeyName, NullValue);
        RequestJson.WriteTo(NullText);
    end;

    local procedure AssertNullTexts(Response: JsonObject; KeyName: Text; ExpectedMessage: Text; ExpectedValue: Text; ExpectedNextStep: Text)
    begin
        AssertRefusal(Response, 'InvalidParameterFormat', KeyName, ExpectedNextStep);
        Assert.AreEqual(ExpectedMessage, TextOf(Response, 'error'), 'The message names the key and what it must be.');
        Assert.AreEqual(ExpectedValue, TextOf(Response, 'expected'), 'The refusal says what is expected.');
        Assert.AreEqual('', TextOf(Response, 'received'), 'Null has no received value.');
    end;

    local procedure AssertConfigureRefused(RequestText: Text; ExpectedCode: Text; KeyName: Text; ExpectedNextStep: Text; LanguageId: Integer) Response: JsonObject
    var
        SetupBefore: Text;
    begin
        SetupBefore := SetupSnapshot();
        Response := ConfigureInLanguage(RequestText, LanguageId);
        AssertRefusal(Response, ExpectedCode, KeyName, ExpectedNextStep);
        Assert.AreEqual(SetupBefore, SetupSnapshot(), 'A refusal must not change Manufacturing Setup or the assisted setup.');
    end;

    local procedure SetupSnapshot(): Text
    var
        ManufacturingSetup: Record "Manufacturing Setup";
    begin
        ManufacturingSetup.Get();
        exit(StrSubstNo('%1|%2|%3|%4|%5|%6|%7', ManufacturingSetup."Subcontracting Template Name", ManufacturingSetup."Subcontracting Batch Name",
            ManufacturingSetup."Create Prod. Order Info Line", ManufacturingSetup."Component Direct Unit Cost", ManufacturingSetup."Subc. Comp. Transfer Lead Time",
            ManufacturingSetup."Subc. Default Comp. Location", AssistedSetupCompleted()));
    end;

    local procedure CorrectNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Leiðréttu gildi þessa lykils og kallaðu aftur.');
        exit('Correct the value of this key and call again.');
    end;

    local procedure MissingNextStep(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Sendu lykilinn í data og kallaðu aftur.');
        exit('Send the key in data and call again.');
    end;

    local procedure NotTextMessage(KeyName: Text; LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit(KeyName + ' verður að vera textagildi.');
        exit(KeyName + ' must be a text value.');
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; ExpectedParameter: Text; ExpectedNextStep: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), Format(Response));
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), Format(Response));
        Assert.AreEqual(ExpectedParameter, TextOf(Response, 'parameter'), Format(Response));
        Assert.AreEqual(ExpectedNextStep, TextOf(Response, 'nextStep'), Format(Response));
    end;

    local procedure ExpectedString(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Strengur');
        exit('A string');
    end;

    local procedure ConfigureInLanguage(RequestText: Text; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        ResponseText: Text;
        ResponseContentType: Text[100];
        ResponseTime: Duration;
        PreviousLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
    begin
        // The handler runs in Codeunit.Run, so the fixture must be committed first.
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.Setup.Configure", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher returns JSON: ' + ResponseText);
    end;
}
