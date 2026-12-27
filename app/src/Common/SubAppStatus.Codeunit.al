namespace Origo.Bifrost.Subcontracting;

using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Setup;
using Origo.Bifrost;
using System.Environment.Configuration;

/// <summary>
/// Answers Help.Apps.Get for this app only. The read is Manufacturing Setup, the worksheet template and the
/// Subcontracting Setup Wizard. It does not write, call out, or report licence or trial state.
/// </summary>
codeunit 10036964 "Sub App Status ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;
    // Indirect read only on Manufacturing Setup and the worksheet template and batch; a permission set extension cannot grant Microsoft table rights (AS0110).
    Permissions = tabledata "Manufacturing Setup" = r,
                  tabledata "Req. Wksh. Template" = r,
                  tabledata "Requisition Wksh. Name" = r;

    var
        MfgSetupLbl: Label 'Manufacturing Setup', Comment = 'is-IS=Framleiðsluuppsetning';
        MfgSetupActionLbl: Label 'Open Manufacturing Setup. Subcontracting needs that company setup record.', Comment = 'is-IS=Opnaðu framleiðsluuppsetningu. Undirverktaka þarf þá færslu fyrir fyrirtækið.';
        MfgSetupNextLbl: Label 'Open Manufacturing Setup so subcontracting can be configured.', Comment = 'is-IS=Opnaðu framleiðsluuppsetningu svo hægt sé að stilla undirverktaka.';
        LegacyLbl: Label 'New subcontracting', Comment = 'is-IS=Ný undirverktaka';
        LegacyActionLbl: Label 'Turn off Legacy Subcontracting in Manufacturing Setup.', Comment = 'is-IS=Slökktu á eldri undirverktöku í framleiðsluuppsetningu.';
        LegacyNextLbl: Label 'Turn off Legacy Subcontracting in Manufacturing Setup, then continue.', Comment = 'is-IS=Slökktu á eldri undirverktöku í framleiðsluuppsetningu og haltu svo áfram.';
        WorksheetLbl: Label 'Worksheet template and batch', Comment = 'is-IS=Sniðmát og hópur vinnublaðs';
        WorksheetActionLbl: Label 'Save the subcontracting worksheet template and batch with Subcontracting.Setup.Configure.', Comment = 'is-IS=Vistaðu sniðmát og hóp undirverktakavinnublaðs með Subcontracting.Setup.Configure.';
        WorksheetNextLbl: Label 'Save the subcontracting worksheet template and batch.', Comment = 'is-IS=Vistaðu sniðmát og hóp undirverktakavinnublaðs.';
        WizardLbl: Label 'Subcontracting Setup Wizard', Comment = 'is-IS=Uppsetningarhjálp undirverktaka';
        WizardActionLbl: Label 'Finish the Subcontracting Setup Wizard with Subcontracting.Setup.Configure.', Comment = 'is-IS=Ljúktu uppsetningarhjálp undirverktaka með Subcontracting.Setup.Configure.';
        WizardNextLbl: Label 'Finish the Subcontracting Setup Wizard.', Comment = 'is-IS=Ljúktu uppsetningarhjálp undirverktaka.';
        ShowCardNextLbl: Label 'Read a subcontracting worksheet line.', Comment = 'is-IS=Lestu línu á undirverktakavinnublaði.';
        WorksheetNoteLbl: Label 'Worksheet template %1, batch %2.', Comment = '%1 = template name, %2 = batch name||is-IS=Vinnublaðssniðmát %1, hópur %2.';
        NotConfiguredNoteLbl: Label 'The subcontracting worksheet template and batch are not saved yet.', Comment = 'is-IS=Sniðmát og hópur undirverktakavinnublaðs eru ekki vistuð enn.';

    /// <summary>
    /// Reports this app's setup state. Any other app id returns immediately and leaves the builder untouched.
    /// </summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", OnGetAppStatus, '', false, false)]
    local procedure OnGetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        Info: ModuleInfo;
        TemplateName: Code[10];
        BatchName: Code[10];
        HasSetup: Boolean;
        HasWorksheet: Boolean;
        LegacyKnown: Boolean;
        LegacyOff: Boolean;
        WizardKnown: Boolean;
        WizardDone: Boolean;
    begin
        NavApp.GetCurrentModuleInfo(Info);
        if AppId <> Info.Id() then
            exit;

        ReadWorksheet(HasSetup, HasWorksheet, TemplateName, BatchName, LegacyKnown, LegacyOff);
        ReadWizard(WizardKnown, WizardDone);
        AppStatus.SetReady(IsReady(HasSetup, HasWorksheet, LegacyKnown, LegacyOff, WizardKnown, WizardDone));
        SetNext(AppStatus, HasSetup, HasWorksheet, LegacyKnown, LegacyOff, WizardKnown, WizardDone);
        if not Detail then
            exit;

        AddSteps(AppStatus, HasSetup, HasWorksheet, LegacyKnown, LegacyOff, WizardKnown, WizardDone);
        if HasWorksheet then
            AppStatus.AddNote(StrSubstNo(WorksheetNoteLbl, TemplateName, BatchName))
        else
            AppStatus.AddNote(NotConfiguredNoteLbl);
    end;

    local procedure ReadWorksheet(var HasSetup: Boolean; var HasWorksheet: Boolean; var TemplateName: Code[10]; var BatchName: Code[10]; var LegacyKnown: Boolean; var LegacyOff: Boolean)
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        Clear(TemplateName);
        Clear(BatchName);
        LegacyKnown := false;
        LegacyOff := true;
        HasWorksheet := false;
        ManufacturingSetup.SetLoadFields("Subcontracting Template Name", "Subcontracting Batch Name");
        HasSetup := ManufacturingSetup.Get();
        if not HasSetup then
            exit;

        TemplateName := ManufacturingSetup."Subcontracting Template Name";
        BatchName := ManufacturingSetup."Subcontracting Batch Name";
        ReadLegacy(ManufacturingSetup, LegacyKnown, LegacyOff);
        if (TemplateName = '') or (BatchName = '') then
            exit;

        ReqWkshTemplate.SetLoadFields(Name, Type);
        if not ReqWkshTemplate.Get(TemplateName) then
            exit;
        if ReqWkshTemplate.Type <> Enum::"Req. Worksheet Template Type"::Subcontracting then
            exit;
        RequisitionWkshName.SetLoadFields(Name, "Worksheet Template Name");
        HasWorksheet := RequisitionWkshName.Get(TemplateName, BatchName);
    end;

    internal procedure ReadLegacy(ManufacturingSetup: Record "Manufacturing Setup"; var LegacyKnown: Boolean; var LegacyOff: Boolean)
    var
        SetupRef: RecordRef;
        LegacyField: FieldRef;
        Index: Integer;
        Legacy: Boolean;
    begin
        // Microsoft removes this obsolete switch after migration. Inspect it without referencing obsolete AL symbols.
        SetupRef.GetTable(ManufacturingSetup);
        for Index := 1 to SetupRef.FieldCount() do begin
            LegacyField := SetupRef.FieldIndex(Index);
            if LegacyField.Name() = 'Legacy Subcontracting' then begin
                LegacyKnown := true;
                Legacy := LegacyField.Value();
                LegacyOff := not Legacy;
                exit;
            end;
        end;
    end;

    local procedure ReadWizard(var WizardKnown: Boolean; var WizardDone: Boolean)
    var
        GuidedExperienceMgt: Codeunit "Guided Experience";
    begin
        // Page 20505 Subcontracting Setup Wizard ships with Subcontracting 29.0. It is addressed by number, as in setup.
        WizardKnown := GuidedExperienceMgt.Exists(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, WizardPageId());
        WizardDone := WizardKnown and GuidedExperienceMgt.IsAssistedSetupComplete(ObjectType::Page, WizardPageId());
    end;

    local procedure IsReady(HasSetup: Boolean; HasWorksheet: Boolean; LegacyKnown: Boolean; LegacyOff: Boolean; WizardKnown: Boolean; WizardDone: Boolean): Boolean
    begin
        if not HasSetup then
            exit(false);
        if LegacyKnown and not LegacyOff then
            exit(false);
        if not HasWorksheet then
            exit(false);
        if WizardKnown and not WizardDone then
            exit(false);
        exit(true);
    end;

    local procedure SetNext(var AppStatus: Codeunit "Help App Status ori"; HasSetup: Boolean; HasWorksheet: Boolean; LegacyKnown: Boolean; LegacyOff: Boolean; WizardKnown: Boolean; WizardDone: Boolean)
    begin
        if not HasSetup then begin
            AppStatus.SetNextStep(MfgSetupNextLbl, '', Page::"Manufacturing Setup");
            exit;
        end;
        if LegacyKnown and not LegacyOff then begin
            AppStatus.SetNextStep(LegacyNextLbl, '', Page::"Manufacturing Setup");
            exit;
        end;
        if not HasWorksheet then begin
            AppStatus.SetNextStep(WorksheetNextLbl, 'Subcontracting.Setup.Configure', WizardPageId());
            exit;
        end;
        if WizardKnown and not WizardDone then begin
            AppStatus.SetNextStep(WizardNextLbl, 'Subcontracting.Setup.Configure', WizardPageId());
            exit;
        end;
        AppStatus.SetNextStep(ShowCardNextLbl, 'Subcontracting.Worksheet.ShowCard', 0);
    end;

    local procedure AddSteps(var AppStatus: Codeunit "Help App Status ori"; HasSetup: Boolean; HasWorksheet: Boolean; LegacyKnown: Boolean; LegacyOff: Boolean; WizardKnown: Boolean; WizardDone: Boolean)
    begin
        AppStatus.AddStep('MFGSETUP', MfgSetupLbl, HasSetup);
        AppStatus.SetStepAction('MFGSETUP', '', Page::"Manufacturing Setup", MfgSetupActionLbl);
        if LegacyKnown then begin
            AppStatus.AddStep('LEGACY', LegacyLbl, LegacyOff);
            AppStatus.SetStepAction('LEGACY', '', Page::"Manufacturing Setup", LegacyActionLbl);
        end;
        AppStatus.AddStep('WORKSHEET', WorksheetLbl, HasWorksheet);
        AppStatus.SetStepAction('WORKSHEET', 'Subcontracting.Setup.Configure', WizardPageId(), WorksheetActionLbl);
        if WizardKnown then begin
            AppStatus.AddStep('WIZARD', WizardLbl, WizardDone);
            AppStatus.SetStepAction('WIZARD', 'Subcontracting.Setup.Configure', WizardPageId(), WizardActionLbl);
        end;
    end;

    local procedure WizardPageId(): Integer
    begin
        exit(20505);
    end;
}
