namespace Origo.Bifrost.Subcontracting.Test;

using Microsoft.Finance.VAT.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Manufacturing.Document;
using Microsoft.Manufacturing.Routing;
using Microsoft.Manufacturing.Setup;
using Microsoft.Manufacturing.Subcontracting;
using Microsoft.Manufacturing.WorkCenter;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests Subcontracting.Worksheet.CarryOut through the Foundation dispatcher on self-created data.
/// </summary>
codeunit 97314 "Sub Wksh Carry Tst ori"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryPlanning: Codeunit "Library - Planning";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        Initialized: Boolean;
        TemplateName: Code[10];
        BatchName: Code[10];

    /// <summary>An accepted worksheet line becomes a subcontracting purchase order and leaves the batch.</summary>
    [Test]
    procedure CarryOut_HappyPath_CreatesPurchaseOrder()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        PurchaseLine: Record "Purchase Line";
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A calculated subcontracting worksheet line that the standard report has accepted.
        Initialize();
        CreateAcceptedLine(ProductionOrder, Vendor, 4);
        // [WHEN] The accepted line is carried out.
        ResponseText := RunText(BatchRequest());
        // [THEN] Business Central created a purchase order and removed the worksheet line.
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
        Assert.AreEqual('Success', StatusOf(Response), 'The request should succeed: ' + ResponseText);
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        Assert.IsTrue(RequisitionLine.IsEmpty(), 'The carried-out worksheet line should be gone.');
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        Assert.IsTrue(PurchaseLine.FindFirst(), 'A subcontracting purchase line should exist.');
        Assert.AreEqual(Vendor."No.", PurchaseLine."Buy-from Vendor No.", 'The purchase line should name the subcontractor.');
    end;

    /// <summary>A work center without a product posting group gives a next step that names it (issue #87).</summary>
    [Test]
    procedure CarryOut_NoGenProdPostingGroup_NextStepNamesWorkCenter()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        WorkCenter: Record "Work Center";
        RequisitionLine: Record "Requisition Line";
        VATBusinessPostingGroup: Record "VAT Business Posting Group";
        LibraryERM: Codeunit "Library - ERM";
        Response: JsonObject;
    begin
        // [GIVEN] An accepted line whose work center has no Gen. Prod. Posting Group.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 3);
        FindLine(RequisitionLine, ProductionOrder."No.");
        WorkCenter.Get(RequisitionLine."Work Center No.");
        WorkCenter."Gen. Prod. Posting Group" := '';
        WorkCenter.Modify();
        // and a vendor whose VAT business posting group has no VAT posting setup.
        LibraryERM.CreateVATBusinessPostingGroup(VATBusinessPostingGroup);
        Vendor.Find();
        Vendor."VAT Bus. Posting Group" := VATBusinessPostingGroup.Code;
        Vendor.Modify();
        // [WHEN] The batch is carried out in Icelandic and then in English.
        Response := RunInLanguage(BatchRequest(), 1039);
        // [THEN] Business Central refuses, and the next step names the work center.
        Assert.AreEqual('BusinessCentralError', TextOf(Response, 'code'), ResponseJsonText(Response));
        Assert.IsTrue(TextOf(Response, 'nextStep').StartsWith(StrSubstNo('Settu alm. vörubókunarflokk á vinnustöð(var) %1 ', WorkCenter."No.")), TextOf(Response, 'nextStep'));
        Response := RunInLanguage(BatchRequest(), 1033);
        Assert.AreEqual('BusinessCentralError', TextOf(Response, 'code'), 'Stable error code.');
        Assert.IsTrue(TextOf(Response, 'nextStep').StartsWith(StrSubstNo('Set Gen. Prod. Posting Group on work center(s) %1 and check', WorkCenter."No.")), TextOf(Response, 'nextStep'));
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        ClearBatch();
    end;

    /// <summary>A missing batch key is refused and the worksheet is unchanged.</summary>
    [Test]
    procedure CarryOut_MissingBatch_Refused()
    var
        RequisitionLine: Record "Requisition Line";
        ResponseText: Text;
        LinesBefore: Integer;
    begin
        // [GIVEN] A subcontracting batch.
        Initialize();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        // [WHEN] The batch key is omitted.
        ResponseText := RunText(StrSubstNo('{"worksheetTemplateName":"%1"}', TemplateName));
        // [THEN] The call is a missing-parameter refusal and the batch is unchanged.
        Assert.IsTrue(ResponseText.Contains('MissingParameter'), 'The refusal should be a MissingParameter code: ' + ResponseText);
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'A missing key must not change the batch.');
    end;

    /// <summary>An unknown key is refused and the worksheet is unchanged.</summary>
    [Test]
    procedure CarryOut_UnknownKey_Refused()
    var
        RequisitionLine: Record "Requisition Line";
        ResponseText: Text;
        LinesBefore: Integer;
    begin
        // [GIVEN] A subcontracting batch.
        Initialize();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        LinesBefore := RequisitionLine.Count();
        // [WHEN] The request contains a key this type does not accept.
        ResponseText := RunText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","skip":10}', TemplateName, BatchName));
        // [THEN] The unknown key is refused and the batch is unchanged.
        Assert.IsTrue(ResponseText.Contains('UnknownParameter'), 'The refusal should be an UnknownParameter code: ' + ResponseText);
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'An unknown key must not change the batch.');
    end;

    /// <summary>A blocked vendor is refused before the report runs and leaves the worksheet line.</summary>
    [Test]
    procedure CarryOut_BlockedVendor_Refused()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        PurchaseLine: Record "Purchase Line";
        Runner: Codeunit "Sub Wksh Carry Run ori";
        LinesBefore: Integer;
    begin
        // [GIVEN] An accepted worksheet line whose subcontractor is blocked.
        Initialize();
        CreateAcceptedLine(ProductionOrder, Vendor, 3);
        Vendor.Blocked := Vendor.Blocked::All;
        Vendor.Modify();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        LinesBefore := RequisitionLine.Count();
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        Runner.SetRequest(BatchRequest());
        Commit();
        // [WHEN] The standard report is asked to carry out that line on the committing dispatch path.
        Assert.IsTrue(Runner.Run(), 'A blocked vendor must come back as a refusal.');
        Assert.IsTrue(Runner.GetResponse().Contains('"status":"Error"'), 'Expected an error response: ' + Runner.GetResponse());
        Assert.IsTrue(Runner.GetResponse().Contains('PreconditionFailed'), 'The refusal code should be PreconditionFailed: ' + Runner.GetResponse());
        // [THEN] The refusal leaves the worksheet line and creates no purchase order.
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'The refusal must not remove the worksheet line.');
        Assert.IsTrue(PurchaseLine.IsEmpty(), 'The refusal must not leave a purchase order.');
        // The refusal is committed so the runner can see it. Clear it so the next test's calculate report can validate vendors.
        Vendor.Blocked := Vendor.Blocked::" ";
        Vendor.Modify();
        RequisitionLine.DeleteAll();
    end;

    /// <summary>In each language a blocked vendor is refused with a next step, and the same request then creates one order once.</summary>
    [Test]
    procedure CarryOut_BlockedVendor_RetryCreatesOneOrder()
    begin
        AssertRefusalAndRetry(1033, 'Blocked: All', 'Unblock vendor %1, then send the same request again. Nothing was changed.');
        AssertRefusalAndRetry(1039, 'Lokaður: Allt', 'Opnaðu fyrir lánardrottin %1 og sendu svo sömu beiðni aftur. Engu var breytt.');
    end;

    /// <summary>One blocked vendor refuses the whole batch, so the eligible vendor gets no order either.</summary>
    [Test]
    procedure CarryOut_MixedVendors_NothingCreated()
    var
        EligibleOrder: Record "Production Order";
        BlockedOrder: Record "Production Order";
        EligibleVendor: Record Vendor;
        BlockedVendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] Two accepted lines in one batch. The first vendor is eligible and the second is blocked.
        Initialize();
        ClearBatch();
        CreateTwoAcceptedLines(EligibleOrder, EligibleVendor, 2, BlockedOrder, BlockedVendor, 3);
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::All, false);
        // [WHEN] The batch is carried out.
        Response := RunInLanguage(BatchRequest(), 1033);
        // [THEN] The refusal names only the blocked vendor, and neither production order got a purchase order.
        AssertBlockedRefusal(Response, 'journalBatchName', BatchName, BlockedVendor."No.");
        Assert.IsFalse(TextOf(Response, 'error').Contains(EligibleVendor."No."), 'The eligible vendor is not named.');
        AssertLineUnchanged(EligibleOrder."No.", EligibleVendor."No.", 2);
        AssertLineUnchanged(BlockedOrder."No.", BlockedVendor."No.", 3);
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>All blocked vendors are listed in one refusal, each with its own block.</summary>
    [Test]
    procedure CarryOut_SeveralBlockedVendors_AllListed()
    var
        FirstOrder: Record "Production Order";
        SecondOrder: Record "Production Order";
        FirstVendor: Record Vendor;
        SecondVendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] One vendor blocked with All and one that is privacy blocked.
        Initialize();
        ClearBatch();
        CreateTwoAcceptedLines(FirstOrder, FirstVendor, 1, SecondOrder, SecondVendor, 1);
        SetBlocked(FirstVendor, FirstVendor.Blocked::All, false);
        SetBlocked(SecondVendor, SecondVendor.Blocked::" ", true);
        // [WHEN] The batch is carried out in each language.
        // [THEN] Both vendors are in the error and in the next step.
        Response := RunInLanguage(BatchRequest(), 1033);
        AssertBlockedRefusal(Response, 'journalBatchName', BatchName, FirstVendor."No." + ', ' + SecondVendor."No.");
        Assert.IsTrue(TextOf(Response, 'error').Contains(FirstVendor."No." + ' (Blocked: All)'), TextOf(Response, 'error'));
        Assert.IsTrue(TextOf(Response, 'error').Contains(SecondVendor."No." + ' (Privacy Blocked)'), TextOf(Response, 'error'));
        Response := RunInLanguage(BatchRequest(), 1039);
        AssertBlockedRefusal(Response, 'journalBatchName', BatchName, FirstVendor."No." + ', ' + SecondVendor."No.");
        Assert.IsTrue(TextOf(Response, 'error').Contains(SecondVendor."No." + ' (Lokað fyrir vegna persónuverndar)'), TextOf(Response, 'error'));
        AssertLineUnchanged(FirstOrder."No.", FirstVendor."No.", 1);
        AssertLineUnchanged(SecondOrder."No.", SecondVendor."No.", 1);
        SetBlocked(FirstVendor, FirstVendor.Blocked::" ", false);
        SetBlocked(SecondVendor, SecondVendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>A blocked pay-to vendor is refused, because the purchase header checks that vendor too.</summary>
    [Test]
    procedure CarryOut_BlockedPayToVendor_Refused()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        PayToVendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] An eligible subcontractor whose pay-to vendor is blocked.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        LibraryPurchase.CreateVendor(PayToVendor);
        SetBlocked(PayToVendor, PayToVendor.Blocked::All, false);
        Vendor."Pay-to Vendor No." := PayToVendor."No.";
        Vendor.Modify();
        // [WHEN] The batch is carried out.
        Response := RunInLanguage(BatchRequest(), 1033);
        // [THEN] The refusal names the pay-to vendor.
        AssertBlockedRefusal(Response, 'journalBatchName', BatchName, PayToVendor."No.");
        AssertLineUnchanged(ProductionOrder."No.", Vendor."No.", 2);
        SetBlocked(PayToVendor, PayToVendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>A vendor blocked for payment only still gets its order.</summary>
    [Test]
    procedure CarryOut_PaymentBlockedVendor_CreatesOrder()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] A vendor with Blocked = Payment, which Business Central accepts on purchase documents.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        SetBlocked(Vendor, Vendor.Blocked::Payment, false);
        // [WHEN] The batch is carried out.
        Response := RunInLanguage(BatchRequest(), 1033);
        // [THEN] One purchase order is created.
        AssertCarriedOut(Response, 1, 1);
        Assert.AreEqual(1, OrderCount(ProductionOrder."No.", Vendor."No."), 'One order for the payment-blocked vendor.');
        SetBlocked(Vendor, Vendor.Blocked::" ", false);
    end;

    /// <summary>With lineNo only that line's vendor counts, and the refusal points at lineNo.</summary>
    [Test]
    procedure CarryOut_LineNo_ChecksOnlyThatLine()
    var
        EligibleOrder: Record "Production Order";
        BlockedOrder: Record "Production Order";
        EligibleVendor: Record Vendor;
        BlockedVendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
    begin
        // [GIVEN] One eligible and one blocked vendor in the same batch.
        Initialize();
        ClearBatch();
        CreateTwoAcceptedLines(EligibleOrder, EligibleVendor, 2, BlockedOrder, BlockedVendor, 3);
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::All, false);
        // [WHEN] The blocked vendor's line is sent. [THEN] lineNo is the refused parameter.
        FindLine(RequisitionLine, BlockedOrder."No.");
        Response := RunInLanguage(LineRequest(RequisitionLine."Line No."), 1033);
        AssertBlockedRefusal(Response, 'lineNo', Format(RequisitionLine."Line No.", 0, 9), BlockedVendor."No.");
        // [WHEN] The eligible vendor's line is sent. [THEN] It is carried out and the blocked line stays.
        FindLine(RequisitionLine, EligibleOrder."No.");
        Response := RunInLanguage(LineRequest(RequisitionLine."Line No."), 1033);
        AssertCarriedOut(Response, 1, 1);
        Assert.AreEqual(1, OrderCount(EligibleOrder."No.", EligibleVendor."No."), 'One order for the eligible vendor.');
        AssertLineUnchanged(BlockedOrder."No.", BlockedVendor."No.", 3);
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>The refusal returns the batch name and line number as the caller sent them, not the normalized values.</summary>
    [Test]
    procedure CarryOut_BlockedVendor_ReceivedAsSent()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        SentLineNo: Text;
        SentName: Text;
    begin
        // [GIVEN] An accepted line for a blocked vendor.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        SetBlocked(Vendor, Vendor.Blocked::All, false);
        FindLine(RequisitionLine, ProductionOrder."No.");
        SentName := LowerCase(BatchName);
        SentLineNo := '0' + Format(RequisitionLine."Line No.", 0, 9);
        Assert.AreNotEqual(Format(BatchName), SentName, 'The batch name must contain letters.');
        // [WHEN] The names are sent in lowercase. [THEN] The lowercase batch name comes back in each language.
        AssertBlockedRefusal(RunInLanguage(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2"}', LowerCase(TemplateName), SentName), 1033), 'journalBatchName', SentName, Vendor."No.");
        AssertBlockedRefusal(RunInLanguage(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2"}', LowerCase(TemplateName), SentName), 1039), 'journalBatchName', SentName, Vendor."No.");
        // [WHEN] The line number is sent as text with a leading zero. [THEN] That text comes back.
        AssertBlockedRefusal(RunInLanguage(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":"%3"}', TemplateName, BatchName, SentLineNo), 1033), 'lineNo', SentLineNo, Vendor."No.");
        AssertLineUnchanged(ProductionOrder."No.", Vendor."No.", 2);
        SetBlocked(Vendor, Vendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>A line that is not accepted does not count, so its blocked vendor does not stop the batch.</summary>
    [Test]
    procedure CarryOut_UnacceptedBlockedLine_Ignored()
    var
        EligibleOrder: Record "Production Order";
        BlockedOrder: Record "Production Order";
        EligibleVendor: Record Vendor;
        BlockedVendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
    begin
        // [GIVEN] An accepted line, and a line for a blocked vendor that is not accepted.
        Initialize();
        ClearBatch();
        CreateTwoAcceptedLines(EligibleOrder, EligibleVendor, 2, BlockedOrder, BlockedVendor, 3);
        FindLine(RequisitionLine, BlockedOrder."No.");
        RequisitionLine."Accept Action Message" := false;
        RequisitionLine.Modify();
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::All, false);
        // [WHEN] The batch is carried out.
        Response := RunInLanguage(BatchRequest(), 1033);
        // [THEN] The accepted line becomes an order and the other line stays.
        AssertCarriedOut(Response, 1, 1);
        Assert.AreEqual(1, OrderCount(EligibleOrder."No.", EligibleVendor."No."), 'One order for the eligible vendor.');
        FindLine(RequisitionLine, BlockedOrder."No.");
        SetBlocked(BlockedVendor, BlockedVendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>A Cancel line creates no order, so the blocked-vendor check leaves it to the report.</summary>
    [Test]
    procedure CarryOut_CancelLine_NotCheckedForBlock()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Response: JsonObject;
    begin
        // [GIVEN] An accepted Cancel line for a blocked vendor.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        FindLine(RequisitionLine, ProductionOrder."No.");
        RequisitionLine."Action Message" := RequisitionLine."Action Message"::Cancel;
        RequisitionLine.Modify();
        SetBlocked(Vendor, Vendor.Blocked::All, false);
        // [WHEN] The batch is carried out.
        Response := RunInLanguage(BatchRequest(), 1033);
        // [THEN] Whatever the report answers, it is not the blocked-vendor refusal, and no order is created.
        Assert.AreNotEqual('PreconditionFailed', TextOf(Response, 'code'), 'A Cancel line is not checked for blocked vendors.');
        Assert.AreEqual(0, OrderCount(ProductionOrder."No.", Vendor."No."), 'A Cancel line creates no order.');
        SetBlocked(Vendor, Vendor.Blocked::" ", false);
        ClearBatch();
    end;

    /// <summary>A user without the Bifrost permission set is refused.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure CarryOut_LowerPermissions_NoBifrostSet_Refused()
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        RequisitionLine: Record "Requisition Line";
        Runner: Codeunit "Sub Wksh Carry Run ori";
        LinesBefore: Integer;
        Ran: Boolean;
    begin
        // [GIVEN] Business permissions without the Subcontracting permission set.
        // Restrictive mode drops the tenant SUPER user. Outside scope is only for fixture setup.
        Initialize();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        LinesBefore := RequisitionLine.Count();
        Runner.SetRequest(BatchRequest());
        // Permission changes are refused while the fixture write transaction is open.
        Commit();
        LibraryLowerPermissions.StartLoggingNAVPermissions();
        LibraryLowerPermissions.SetO365BusFull();
        LibraryLowerPermissions.AddO365BusinessPremium();
        LibraryLowerPermissions.AddPermissionSet('Subcontract. - Edit');
        Assert.IsTrue(LibraryLowerPermissions.HasChangedPermissions(), 'The permission mock must replace SUPER before the refusal check.');
        // [WHEN] The user carries out the worksheet.
        Ran := Runner.Run();
        LibraryLowerPermissions.SetOutsideO365Scope();
        LibraryLowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The dispatcher answers PermissionDenied and the worksheet line stays.
        Assert.IsTrue(Ran, 'A missing Bifrost permission must be a refusal, not a platform error.');
        Assert.IsTrue(Runner.GetResponse().Contains('PermissionDenied'), Runner.GetResponse());
        Assert.IsFalse(Runner.GetResponse().Contains('"status":"Success"'), Runner.GetResponse());
        Assert.AreEqual(LinesBefore, RequisitionLine.Count(), 'A permission refusal must not change the batch.');
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in English.</summary>
    [Test]
    procedure CarryOut_WrongJsonType_Refused_English()
    begin
        CheckCarryOutJsonTypes(1033);
    end;

    /// <summary>A text key sent as an object or an array is refused as malformed, an absent key as missing, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure CarryOut_WrongJsonType_Refused_Icelandic()
    begin
        CheckCarryOutJsonTypes(1039);
    end;

    /// <summary>Issue #73 AC1: a missing integer line points to existing worksheet lines in both languages.</summary>
    [Test]
    procedure Scenario_AC01_MissingLine_OffersExistingLine()
    begin
        AssertLineRefusal('999', 'RecordNotFound', '999', 1033, 'Read the subcontracting worksheet lines with Data.Records.Get on Requisition Line and send an existing line.');
        AssertLineRefusal('999', 'RecordNotFound', '999', 1039, 'Lestu línur undirverktakavinnublaðsins með Data.Records.Get á Requisition Line og sendu línu sem er til.');
    end;

    /// <summary>Issue #73 AC2: malformed line numbers retain whole-number recovery in both languages.</summary>
    [Test]
    procedure Scenario_AC02_InvalidLine_KeepsWholeNumberAdvice()
    begin
        AssertLineRefusal('"abc"', 'InvalidParameterFormat', 'abc', 1033, 'Send the worksheet line number as a whole number.');
        AssertLineRefusal('"abc"', 'InvalidParameterFormat', 'abc', 1039, 'Sendu línunúmer vinnublaðsins sem heiltölu.');
    end;

    /// <summary>Issue #80: a null line number is refused as malformed and carries nothing out, in English.</summary>
    [Test]
    procedure CarryOut_NullLineNo_Refused_English()
    begin
        AssertLineRefusal('null', 'InvalidParameterFormat', '', 1033, 'Send the worksheet line number as a whole number.');
        AssertNullLineTexts(1033, 'lineNo must be a whole number.', 'A positive whole number.');
    end;

    /// <summary>Issue #80: a null line number is refused as malformed and carries nothing out, in Icelandic.</summary>
    [Test]
    procedure CarryOut_NullLineNo_Refused_Icelandic()
    begin
        AssertLineRefusal('null', 'InvalidParameterFormat', '', 1039, 'Sendu línunúmer vinnublaðsins sem heiltölu.');
        AssertNullLineTexts(1039, 'lineNo verður að vera heiltala.', 'Jákvæð heiltala.');
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in English.</summary>
    [Test]
    procedure CarryOut_NullKey_Refused_English()
    begin
        CheckCarryOutNullKeys(1033);
    end;

    /// <summary>Issue #82: null in any key is refused with the texts of that key, and nothing changes, in Icelandic.</summary>
    [Test]
    procedure CarryOut_NullKey_Refused_Icelandic()
    begin
        CheckCarryOutNullKeys(1039);
    end;

    local procedure AssertNullLineTexts(LanguageId: Integer; ExpectedMessage: Text; ExpectedValue: Text)
    var
        Response: JsonObject;
    begin
        // [GIVEN] An existing template and batch.
        Initialize();
        // [WHEN] The public dispatcher receives lineNo null.
        Response := RunInLanguage(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":null}', TemplateName, BatchName), LanguageId);
        // [THEN] The message and the expected value are exact in the request language.
        Assert.AreEqual(ExpectedMessage, TextOf(Response, 'error'), 'The message names lineNo in the request language.');
        Assert.AreEqual(ExpectedValue, TextOf(Response, 'expected'), 'The expected value is stated in the request language.');
    end;

    local procedure AssertLineRefusal(LineToken: Text; ExpectedCode: Text; ExpectedReceived: Text; LanguageId: Integer; ExpectedNextStep: Text)
    var
        ProductionOrder: Record "Production Order";
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        RequisitionLine: Record "Requisition Line";
        Vendor: Record Vendor;
        Response: JsonObject;
        HeadersBefore: Integer;
        LinesBefore: Integer;
        WorksheetLinesBefore: Integer;
    begin
        // [GIVEN] An accepted line exists, but line 999 does not. Story #4 + #73 regression.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 2);
        Assert.IsFalse(RequisitionLine.Get(TemplateName, BatchName, 999), 'The missing-line fixture must not exist.');
        HeadersBefore := PurchaseHeader.Count();
        LinesBefore := PurchaseLine.Count();
        WorksheetLinesBefore := RequisitionLine.Count();
        // [WHEN] The public dispatcher receives a missing or malformed line selector.
        Response := RunInLanguage(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":%3}', TemplateName, BatchName, LineToken), LanguageId);
        // [THEN] Only the appropriate recovery step is returned, without carrying out the accepted line.
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'The selector is refused.');
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), 'The refusal code is unchanged.');
        Assert.AreEqual('lineNo', TextOf(Response, 'parameter'), 'The refusal identifies lineNo.');
        Assert.AreEqual(ExpectedReceived, TextOf(Response, 'received'), 'The refused value is preserved.');
        Assert.AreNotEqual('', TextOf(Response, 'expected'), 'The refusal explains the expected value.');
        Assert.AreEqual(ExpectedNextStep, TextOf(Response, 'nextStep'), 'Recovery matches the selector and request language.');
        Assert.AreEqual(HeadersBefore, PurchaseHeader.Count(), 'No purchase header is created.');
        Assert.AreEqual(LinesBefore, PurchaseLine.Count(), 'No purchase line is created.');
        Assert.AreEqual(WorksheetLinesBefore, RequisitionLine.Count(), 'No worksheet line is removed.');
        AssertLineUnchanged(ProductionOrder."No.", Vendor."No.", 2);
        ClearBatch();
    end;

    local procedure AssertRefusalAndRetry(LanguageId: Integer; ExpectedBlock: Text; ExpectedNextStep: Text)
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        Response: JsonObject;
    begin
        // [GIVEN] One accepted line whose vendor is blocked.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 5);
        SetBlocked(Vendor, Vendor.Blocked::All, false);
        // [WHEN] The batch is carried out. [THEN] The refusal is in the request language and nothing changed.
        Response := RunInLanguage(BatchRequest(), LanguageId);
        AssertBlockedRefusal(Response, 'journalBatchName', BatchName, Vendor."No.");
        Assert.IsTrue(TextOf(Response, 'error').Contains(Vendor."No." + ' (' + ExpectedBlock + ')'), TextOf(Response, 'error'));
        Assert.AreEqual(StrSubstNo(ExpectedNextStep, Vendor."No."), TextOf(Response, 'nextStep'), 'Next step in the request language.');
        AssertLineUnchanged(ProductionOrder."No.", Vendor."No.", 5);
        // [WHEN] The vendor is unblocked and the same request is sent. [THEN] It creates exactly one order.
        SetBlocked(Vendor, Vendor.Blocked::" ", false);
        AssertCarriedOut(RunInLanguage(BatchRequest(), LanguageId), 1, 1);
        Assert.AreEqual(1, OrderCount(ProductionOrder."No.", Vendor."No."), 'The retry creates one order.');
        // [WHEN] The request is sent once more. [THEN] It succeeds without another order.
        AssertCarriedOut(RunInLanguage(BatchRequest(), LanguageId), 0, 0);
        Assert.AreEqual(1, OrderCount(ProductionOrder."No.", Vendor."No."), 'The replay creates no second order.');
    end;

    local procedure AssertBlockedRefusal(Response: JsonObject; ExpectedParameter: Text; ExpectedReceived: Text; ExpectedVendorNos: Text)
    begin
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'A blocked vendor is refused.');
        Assert.AreEqual('PreconditionFailed', TextOf(Response, 'code'), 'Refusal code.');
        Assert.AreEqual(ExpectedParameter, TextOf(Response, 'parameter'), 'Refused parameter.');
        Assert.AreEqual(ExpectedReceived, TextOf(Response, 'received'), 'Received value.');
        Assert.AreNotEqual('', TextOf(Response, 'expected'), 'The refusal says what is expected.');
        Assert.IsTrue(TextOf(Response, 'nextStep').Contains(' ' + ExpectedVendorNos), 'The next step lists the blocked vendors: ' + TextOf(Response, 'nextStep'));
    end;

    local procedure AssertCarriedOut(Response: JsonObject; ExpectedLines: Integer; ExpectedOrders: Integer)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
        Assert.AreEqual(Format(ExpectedLines), TextOf(Response, 'linesCarriedOut'), 'Lines carried out.');
        Assert.AreEqual(Format(ExpectedOrders), TextOf(Response, 'purchaseOrdersCreated'), 'Purchase orders created.');
    end;

    local procedure AssertLineUnchanged(ProdOrderNo: Code[20]; VendorNo: Code[20]; ExpectedQuantity: Decimal)
    var
        PurchaseLine: Record "Purchase Line";
        RequisitionLine: Record "Requisition Line";
    begin
        FindLine(RequisitionLine, ProdOrderNo);
        Assert.AreEqual(1, RequisitionLine.Count(), 'The worksheet line stays.');
        Assert.IsTrue(RequisitionLine."Accept Action Message", 'The worksheet line is still accepted.');
        Assert.AreEqual(ExpectedQuantity, RequisitionLine.Quantity, 'The quantity is unchanged.');
        Assert.AreEqual(VendorNo, RequisitionLine."Vendor No.", 'The vendor is unchanged.');
        PurchaseLine.SetRange("Prod. Order No.", ProdOrderNo);
        Assert.IsTrue(PurchaseLine.IsEmpty(), 'No purchase line is created.');
    end;

    local procedure FindLine(var RequisitionLine: Record "Requisition Line"; ProdOrderNo: Code[20])
    begin
        RequisitionLine.Reset();
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.SetRange("Prod. Order No.", ProdOrderNo);
        RequisitionLine.FindFirst();
    end;

    local procedure OrderCount(ProdOrderNo: Code[20]; VendorNo: Code[20]): Integer
    var
        PurchaseLine: Record "Purchase Line";
        OrderNos: List of [Code[20]];
    begin
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange("Prod. Order No.", ProdOrderNo);
        PurchaseLine.SetRange("Buy-from Vendor No.", VendorNo);
        if PurchaseLine.FindSet() then
            repeat
                if not OrderNos.Contains(PurchaseLine."Document No.") then
                    OrderNos.Add(PurchaseLine."Document No.");
            until PurchaseLine.Next() = 0;
        exit(OrderNos.Count());
    end;

    local procedure SetBlocked(var Vendor: Record Vendor; NewBlocked: Enum "Vendor Blocked"; PrivacyBlocked: Boolean)
    begin
        Vendor.Get(Vendor."No.");
        Vendor.Blocked := NewBlocked;
        Vendor."Privacy Blocked" := PrivacyBlocked;
        Vendor.Modify();
    end;

    local procedure ClearBatch()
    var
        RequisitionLine: Record "Requisition Line";
    begin
        RequisitionLine.SetRange("Worksheet Template Name", TemplateName);
        RequisitionLine.SetRange("Journal Batch Name", BatchName);
        RequisitionLine.DeleteAll();
    end;

    local procedure LineRequest(LineNo: Integer): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2","lineNo":%3}', TemplateName, BatchName, Format(LineNo, 0, 9)));
    end;

    local procedure BatchRequest(): Text
    begin
        exit(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":"%2"}', TemplateName, BatchName));
    end;

    local procedure Initialize()
    var
        ManufacturingSetup: Record "Manufacturing Setup";
        ReqWkshTemplate: Record "Req. Wksh. Template";
        RequisitionWkshName: Record "Requisition Wksh. Name";
    begin
        LibraryLowerPermissions.SetOutsideO365Scope();
        if Initialized then
            exit;
        TemplateName := 'SUBCOUT';
        ReqWkshTemplate.Init();
        ReqWkshTemplate.Name := TemplateName;
        ReqWkshTemplate.Type := ReqWkshTemplate.Type::Subcontracting;
        ReqWkshTemplate."Page ID" := Page::"Subc. Subcontracting Worksheet";
        if not ReqWkshTemplate.Insert() then
            ReqWkshTemplate.Modify();
        if not RequisitionWkshName.Get(TemplateName, TemplateName) then
            LibraryPlanning.CreateRequisitionWkshName(RequisitionWkshName, ReqWkshTemplate.Name);
        BatchName := RequisitionWkshName.Name;
        ManufacturingSetup.Get();
        ManufacturingSetup."Subcontracting Template Name" := ReqWkshTemplate.Name;
        ManufacturingSetup."Subcontracting Batch Name" := RequisitionWkshName.Name;
        ManufacturingSetup.Modify();
        Initialized := true;
    end;

    local procedure CreateAcceptedLine(var ProductionOrder: Record "Production Order"; var Vendor: Record Vendor; Quantity: Decimal)
    var
        WorkCenter: Record "Work Center";
    begin
        CreateSubcontractedOrder(ProductionOrder, Vendor, WorkCenter, Quantity);
        // The report's work-center dataitem otherwise walks every subcontract work center in the company.
        WorkCenter.SetRecFilter();
        CalculateWorksheet(WorkCenter);
        AcceptLine(ProductionOrder."No.");
    end;

    local procedure CreateTwoAcceptedLines(var FirstOrder: Record "Production Order"; var FirstVendor: Record Vendor; FirstQuantity: Decimal; var SecondOrder: Record "Production Order"; var SecondVendor: Record Vendor; SecondQuantity: Decimal)
    var
        FirstWorkCenter: Record "Work Center";
        SecondWorkCenter: Record "Work Center";
        WorkCenter: Record "Work Center";
    begin
        CreateSubcontractedOrder(FirstOrder, FirstVendor, FirstWorkCenter, FirstQuantity);
        CreateSubcontractedOrder(SecondOrder, SecondVendor, SecondWorkCenter, SecondQuantity);
        // The report empties the batch each time it runs, so both work centers are calculated in one run.
        WorkCenter.SetFilter("No.", '%1|%2', FirstWorkCenter."No.", SecondWorkCenter."No.");
        CalculateWorksheet(WorkCenter);
        AcceptLine(FirstOrder."No.");
        AcceptLine(SecondOrder."No.");
    end;

    local procedure CreateSubcontractedOrder(var ProductionOrder: Record "Production Order"; var Vendor: Record Vendor; var WorkCenter: Record "Work Center"; Quantity: Decimal)
    var
        Item: Record Item;
        RoutingHeader: Record "Routing Header";
    begin
        LibraryPurchase.CreateVendor(Vendor);
        LibraryManufacturing.CreateWorkCenterWithCalendar(WorkCenter);
        WorkCenter."Subcontractor No." := Vendor."No.";
        WorkCenter.Modify();
        LibraryInventory.CreateItem(Item);
        Item.Validate("Replenishment System", Item."Replenishment System"::"Prod. Order");
        Item.Modify();
        LibraryManufacturing.CreateRoutingforWorkCenter(RoutingHeader, Item, WorkCenter."No.");
        LibraryManufacturing.CreateAndRefreshProductionOrder(
            ProductionOrder, Enum::"Production Order Status"::Released, Enum::"Prod. Order Source Type"::Item, Item."No.", Quantity);
    end;

    local procedure CalculateWorksheet(var WorkCenter: Record "Work Center")
    var
        RequisitionLine: Record "Requisition Line";
        CalculateSubcontracts: Report "Subc. Calculate Subcontracts";
    begin
        RequisitionLine.Init();
        RequisitionLine."Worksheet Template Name" := TemplateName;
        RequisitionLine."Journal Batch Name" := BatchName;
        CalculateSubcontracts.SetTableView(WorkCenter);
        CalculateSubcontracts.SetWkShLine(RequisitionLine);
        CalculateSubcontracts.UseRequestPage(false);
        CalculateSubcontracts.Run();
    end;

    local procedure AcceptLine(ProdOrderNo: Code[20])
    var
        RequisitionLine: Record "Requisition Line";
    begin
        FindLine(RequisitionLine, ProdOrderNo);
        RequisitionLine.Validate("Accept Action Message", true);
        RequisitionLine.Modify(true);
    end;

    local procedure RunText(RequestText: Text) ResponseText: Text
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
    begin
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subcontracting.Worksheet.CarryOut", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, ResponseContent, ResponseContentType, false);
        ResponseContent.GetSubText(ResponseText, 1, 8192);
    end;

    local procedure RunInLanguage(RequestText: Text; LanguageId: Integer) Response: JsonObject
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
        // The handler isolates the report with Codeunit.Run, so the fixture must be committed first.
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subcontracting.Worksheet.CarryOut", Enum::"Message Version ori"::"1.0", '', 'test', 'text/json', RequestContent, TaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, false);
        GlobalLanguage(PreviousLanguage);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher returns JSON: ' + ResponseText);
    end;

    local procedure ResponseJsonText(Response: JsonObject) Result: Text
    begin
        Response.WriteTo(Result);
    end;

    local procedure TextOf(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure StatusOf(Response: JsonObject): Text
    var
        Token: JsonToken;
    begin
        if Response.Get('status', Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure CheckCarryOutJsonTypes(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
    begin
        // [GIVEN] One accepted worksheet line.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 3);
        // [WHEN] A name is an object or an array. [THEN] The value is refused as malformed.
        AssertNotText(StrSubstNo('{"worksheetTemplateName":{"invalidShape":true},"journalBatchName":"%1"}', BatchName), 'worksheetTemplateName', LanguageId);
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        AssertNotText(StrSubstNo('{"worksheetTemplateName":["%1"],"journalBatchName":"%1"}', BatchName), 'worksheetTemplateName', LanguageId);
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        AssertNotText(StrSubstNo('{"worksheetTemplateName":"%1","journalBatchName":{}}', TemplateName), 'journalBatchName', LanguageId);
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        // [WHEN] The template name is absent or empty. [THEN] It is still a missing key.
        AssertRefusal(RunInLanguage(StrSubstNo('{"journalBatchName":"%1"}', BatchName), LanguageId), 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId));
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        AssertRefusal(RunInLanguage(StrSubstNo('{"worksheetTemplateName":"","journalBatchName":"%1"}', BatchName), LanguageId), 'MissingParameter', 'worksheetTemplateName', MissingNextStep(LanguageId));
        // [WHEN] A value is too long. [THEN] The next step asks for a correction.
        AssertRefusal(RunInLanguage(StrSubstNo('{"worksheetTemplateName":"12345678901","journalBatchName":"%1"}', BatchName), LanguageId), 'InvalidParameterFormat', 'worksheetTemplateName', CorrectNextStep(LanguageId));
        // [WHEN] The template name is a number. [THEN] It is read as text, as before.
        Assert.AreEqual('RecordNotFound', TextOf(RunInLanguage(StrSubstNo('{"worksheetTemplateName":987654321,"journalBatchName":"%1"}', BatchName), LanguageId), 'code'), 'A number is read as its text.');
        AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
    end;

    local procedure CheckCarryOutNullKeys(LanguageId: Integer)
    var
        ProductionOrder: Record "Production Order";
        Vendor: Record Vendor;
        KeyName: Text;
    begin
        // [GIVEN] One accepted worksheet line.
        Initialize();
        ClearBatch();
        CreateAcceptedLine(ProductionOrder, Vendor, 3);
        // [WHEN] One key is null in an otherwise valid request. [THEN] It is refused and nothing is carried out.
        foreach KeyName in 'worksheetTemplateName,journalBatchName'.Split(',') do begin
            AssertNullTexts(RunInLanguage(NullRequest(BatchRequest(), KeyName), LanguageId), KeyName, NotTextMessage(KeyName, LanguageId), ExpectedString(LanguageId), CorrectNextStep(LanguageId));
            AssertCarryOutUnchanged(ProductionOrder."No.", Vendor."No.");
        end;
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

    local procedure AssertCarryOutUnchanged(ProdOrderNo: Code[20]; VendorNo: Code[20])
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
    begin
        AssertLineUnchanged(ProdOrderNo, VendorNo, 3);
        PurchaseHeader.SetRange("Buy-from Vendor No.", VendorNo);
        Assert.IsTrue(PurchaseHeader.IsEmpty(), 'No purchase header is created for the vendor.');
        PurchaseLine.SetRange("Buy-from Vendor No.", VendorNo);
        Assert.IsTrue(PurchaseLine.IsEmpty(), 'No purchase line is created for the vendor.');
    end;

    local procedure AssertNotText(RequestText: Text; KeyName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
    begin
        Response := RunInLanguage(RequestText, LanguageId);
        AssertRefusal(Response, 'InvalidParameterFormat', KeyName, CorrectNextStep(LanguageId));
        Assert.AreEqual(NotTextMessage(KeyName, LanguageId), TextOf(Response, 'error'), 'The message names the wrong type.');
        Assert.AreEqual(ExpectedString(LanguageId), TextOf(Response, 'expected'), 'The refusal says what is expected.');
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
}
