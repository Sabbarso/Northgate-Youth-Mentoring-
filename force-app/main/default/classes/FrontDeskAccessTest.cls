/**
 * Vérifie ce qu'un bénévole de l'accueil peut voir et faire.
 * Le bénévole est simulé avec System.runAs : même profil, même permission
 * set et même groupe qu'un vrai compte. Tout est annulé à la fin du test.
 */
@isTest
private class FrontDeskAccessTest {

    private static final String ACCESS_NAME = 'Northgate_Front_Desk';

    // ---------- Préparation ----------

    private static User createVolunteer() {
        User volunteer = new User(
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Northgate Front Desk'].Id,
            LastName = 'Volunteer', Alias = 'volunt', Email = 'volunteer@example.com',
            Username = 'volunteer' + Crypto.getRandomLong() + '@example.com',
            TimeZoneSidKey = 'America/New_York', LocaleSidKey = 'en_US',
            LanguageLocaleKey = 'en_US', EmailEncodingKey = 'UTF-8');
        // runAs sépare la création de l'utilisateur de celle des données
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert volunteer;
            List<PermissionSetLicenseAssign> licenses = new List<PermissionSetLicenseAssign>();
            for (PermissionSetLicense license : [
                SELECT Id FROM PermissionSetLicense
                WHERE DeveloperName IN ('BenefitManagementPermissionSetLicense', 'GroupMembershipPsl')
            ]) {
                licenses.add(new PermissionSetLicenseAssign(
                    AssigneeId = volunteer.Id, PermissionSetLicenseId = license.Id));
            }
            insert licenses;
            insert new PermissionSetAssignment(
                AssigneeId = volunteer.Id,
                PermissionSetId = [SELECT Id FROM PermissionSet WHERE Name = :ACCESS_NAME].Id);
            insert new GroupMember(
                UserOrGroupId = volunteer.Id,
                GroupId = [SELECT Id FROM Group WHERE DeveloperName = :ACCESS_NAME].Id);
        }
        return volunteer;
    }

    private static Account createYouth() {
        Account youth = new Account(
            FirstName = 'Test', LastName = 'Youth', Is_Youth__c = true,
            PersonBirthdate = Date.newInstance(2012, 1, 1),
            Referral_Source__c = 'Sensitive value',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('PersonAccount').getRecordTypeId());
        insert youth;
        return [SELECT Id, PersonContactId FROM Account WHERE Id = :youth.Id];
    }

    // Vrai si la requête est refusée à cause des droits de l'utilisateur
    private static Boolean isRefused(String query) {
        try {
            Database.query(query, AccessLevel.USER_MODE);
            return false;
        } catch (QueryException e) {
            return true;
        }
    }

    // ---------- Tests ----------

    @isTest
    static void sensitiveFieldsAreRefused() {
        createYouth();
        System.runAs(createVolunteer()) {
            Assert.isFalse(isRefused('SELECT Name, Phone FROM Account'), 'Les champs autorisés doivent rester lisibles');

            for (String field : new List<String>{
                'PersonBirthdate', 'Referral_Source__c',
                'Background_Check_Status__c', 'Background_Check_Cleared_Date__c'
            }) {
                // Lire la valeur, ou la deviner avec un filtre : les deux sont refusés
                Assert.isTrue(isRefused('SELECT ' + field + ' FROM Account'), field + ' est lisible');
                Assert.isTrue(isRefused('SELECT Id FROM Account WHERE ' + field + ' != NULL'), field + ' est filtrable');
            }
            // Autres chemins vers les mêmes données
            Assert.isTrue(isRefused('SELECT Birthdate FROM Contact'));
            Assert.isTrue(isRefused('SELECT Account.Referral_Source__c FROM Contact'));
            Assert.isTrue(isRefused('SELECT youth__r.PersonBirthdate FROM Mentor_Match__c'));
            Assert.isTrue(isRefused('SELECT Account__r.Background_Check_Status__c FROM Mentor_Match__c'));
        }
    }

    @isTest
    static void accessIsReadOnly() {
        System.runAs(createVolunteer()) {
            for (SObjectType type : new List<SObjectType>{
                Account.SObjectType, Contact.SObjectType, Mentor_Match__c.SObjectType,
                ProgramEnrollment.SObjectType, BenefitAssignment.SObjectType, BenefitDisbursement.SObjectType
            }) {
                DescribeSObjectResult access = type.getDescribe();
                Assert.isTrue(access.isAccessible(), access.getName() + ' doit être lisible');
                Assert.isFalse(access.isCreateable(), access.getName());
                Assert.isFalse(access.isUpdateable(), access.getName());
                Assert.isFalse(access.isDeletable(), access.getName());
            }
        }
    }

    @isTest
    static void volunteerCanOpenYouthSummary() {
        // Les données appartiennent à l'administrateur : le bénévole les voit
        // grâce aux règles de partage
        Account youth = createYouth();
        Account household = new Account(Name = 'Test Household');
        insert household;
        insert new PartyRelationshipGroup(
            Name = 'Test Household', AccountId = household.Id, Type = 'Household', Status = 'Active');
        insert new AccountContactRelation(
            AccountId = household.Id, ContactId = youth.PersonContactId, Roles = 'Child');
        UnitOfMeasure unit = new UnitOfMeasure(Name = 'Test Session', UnitCode = 'TestSession');
        insert unit;
        BenefitType type = new BenefitType(
            Name = 'Test Type', ProcessType = 'ProgramManagement', UnitofMeasureId = unit.Id);
        insert type;
        Program program = new Program(
            Name = 'Saturday Study Hall', Status = 'Active', StartDate = Date.newInstance(2026, 1, 1));
        insert program;
        Benefit benefit = new Benefit(
            Name = 'Test', BenefitTypeId = type.Id, ProgramId = program.Id, UnitId = unit.Id, IsActive = true);
        insert benefit;
        ProgramEnrollment enrollment = new ProgramEnrollment(
            Name = 'Test', ProgramId = program.Id, ContactId = youth.PersonContactId,
            Status = 'In Progress', StartDate = Date.newInstance(2026, 9, 1));
        insert enrollment;
        BenefitAssignment assignment = new BenefitAssignment(
            BenefitId = benefit.Id, EnrolleeId = youth.PersonContactId, ParentRecordId = enrollment.Id,
            ProgramEnrollmentId = enrollment.Id, UnitOfMeasureId = unit.Id, Status = 'Enrolled');
        insert assignment;
        insert new BenefitDisbursement(
            BenefitAssignmentId = assignment.Id, ProgramEnrollmentId = enrollment.Id, RecipientId = youth.Id,
            DisbursedQuantity = 1, DisbursementStatus = 'Completed',
            ActualCompletionDate = System.now().addDays(-2));

        System.runAs(createVolunteer()) {
            YouthSummaryController.Summary result = YouthSummaryController.getSummary(youth.Id);
            Assert.areEqual(1, result.households.size(), 'Foyer');
            Assert.areEqual(1, result.enrollments.size(), 'Inscription partagée');
            Assert.areEqual('Saturday Study Hall', result.enrollments[0].programName);
            Assert.isNotNull(result.lastAttendanceDate, 'Présence partagée');
        }
    }
}