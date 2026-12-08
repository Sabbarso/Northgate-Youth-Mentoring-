/**
 * Teste YouthSummaryController avec ses propres données.
 * « Aujourd'hui » est fixé au 30 novembre 2026 pour que les tests
 * donnent toujours le même résultat.
 */
@isTest
private class YouthSummaryControllerTest {

    private static final Date TODAY = Date.newInstance(2026, 11, 30);

    // ---------- Préparation ----------

    @TestSetup
    static void createData() {
        Account youth = newPerson('Youth');
        youth.Is_Youth__c = true;
        Account emptyYouth = newPerson('Empty');
        emptyYouth.Is_Youth__c = true;
        Account guardian = newPerson('Guardian');
        guardian.Phone = '555-0100';
        guardian.PersonEmail = 'guardian@example.com';
        Account mentor = newPerson('Mentor');
        mentor.Is_Mentor__c = true;
        mentor.Mentor_Status__c = 'Active';
        mentor.Background_Check_Status__c = 'Cleared'; // exigé par le Flow
        mentor.Background_Check_Cleared_Date__c = Date.today();
        insert new List<Account>{ youth, emptyYouth, guardian, mentor };

        Account household = new Account(Name = 'Test Household');
        insert household;
        insert new PartyRelationshipGroup(
            Name = 'Test Household', AccountId = household.Id, Type = 'Household', Status = 'Active');
        insert new List<AccountContactRelation>{
            new AccountContactRelation(AccountId = household.Id, ContactId = contactId('Youth'), Roles = 'Child'),
            new AccountContactRelation(AccountId = household.Id, ContactId = contactId('Guardian'), Roles = 'Guardian')
        };

        UnitOfMeasure unit = new UnitOfMeasure(Name = 'Test Session', UnitCode = 'TestSession');
        insert unit;
        BenefitType type = new BenefitType(
            Name = 'Test Type', ProcessType = 'ProgramManagement', UnitofMeasureId = unit.Id);
        insert type;
        createProgram('One-to-One Mentoring', type, unit);
        createProgram('Saturday Study Hall', type, unit);
    }

    // Crée un programme, son service, l'inscription du jeune et son assignment
    private static void createProgram(String name, BenefitType type, UnitOfMeasure unit) {
        Program program = new Program(Name = name, Status = 'Active', StartDate = Date.newInstance(2026, 1, 1));
        insert program;
        Benefit benefit = new Benefit(
            Name = name, BenefitTypeId = type.Id, ProgramId = program.Id, UnitId = unit.Id, IsActive = true);
        insert benefit;
        ProgramEnrollment enrollment = new ProgramEnrollment(
            Name = name, ProgramId = program.Id, ContactId = contactId('Youth'),
            Status = 'In Progress', StartDate = Date.newInstance(2026, 9, 1));
        insert enrollment;
        insert new BenefitAssignment(
            BenefitId = benefit.Id, EnrolleeId = enrollment.ContactId, ParentRecordId = enrollment.Id,
            ProgramEnrollmentId = enrollment.Id, UnitOfMeasureId = unit.Id, Status = 'Enrolled');
    }

    private static Account newPerson(String lastName) {
        return new Account(
            FirstName = 'Test', LastName = lastName,
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('PersonAccount').getRecordTypeId());
    }

    private static Account person(String lastName) {
        return [SELECT Id, PersonContactId FROM Account WHERE FirstName = 'Test' AND LastName = :lastName];
    }

    private static Id contactId(String lastName) {
        return person(lastName).PersonContactId;
    }

    private static BenefitDisbursement newDisbursement(String programName, Date day, String status) {
        BenefitAssignment assignment = [
            SELECT Id, ProgramEnrollmentId FROM BenefitAssignment WHERE Benefit.Name = :programName
        ];
        return new BenefitDisbursement(
            BenefitAssignmentId = assignment.Id,
            ProgramEnrollmentId = assignment.ProgramEnrollmentId,
            RecipientId = person('Youth').Id,
            DisbursedQuantity = 1,
            DisbursementStatus = status,
            ActualCompletionDate = Datetime.newInstance(day, Time.newInstance(10, 0, 0, 0)));
    }

    private static void addAttendance(Date day, String status) {
        insert newDisbursement('Saturday Study Hall', day, status);
    }

    private static Mentor_Match__c addMatch(Date startDate) {
        Mentor_Match__c match = new Mentor_Match__c(
            Account__c = person('Mentor').Id, youth__c = person('Youth').Id,
            status__c = 'Active', Start_Date__c = startDate);
        insert match;
        return match;
    }

    private static void addMeeting(Mentor_Match__c match, Date day, String status) {
        BenefitDisbursement meeting = newDisbursement('One-to-One Mentoring', day, status);
        meeting.Mentor_Match__c = match.Id;
        insert meeting;
    }

    // Appelle le contrôleur comme si nous étions le jour indiqué, à midi
    private static YouthSummaryController.Summary getSummary(String lastName, Date day) {
        YouthSummaryController.currentTime = Datetime.newInstance(day, Time.newInstance(12, 0, 0, 0));
        YouthSummaryController.terms = new List<School_Term__mdt>{
            new School_Term__mdt(MasterLabel = 'Test Fall',
                Start_Date__c = Date.newInstance(2026, 9, 12), End_Date__c = Date.newInstance(2026, 12, 19)),
            new School_Term__mdt(MasterLabel = 'Test Spring',
                Start_Date__c = Date.newInstance(2027, 1, 9), End_Date__c = Date.newInstance(2027, 6, 26))
        };
        return YouthSummaryController.getSummary(person(lastName).Id);
    }

    // ---------- Tests ----------

    @isTest
    static void returnsCompleteSummary() {
        Mentor_Match__c match = addMatch(null);
        addMeeting(match, TODAY.addDays(-10), 'Completed');
        addMeeting(match, TODAY.addDays(-2), 'Completed');
        addAttendance(Date.newInstance(2026, 11, 21), 'Completed');

        YouthSummaryController.Summary result = getSummary('Youth', TODAY);

        Assert.areEqual(new List<String>{ 'Test Household' }, result.households);
        Assert.areEqual(1, result.guardians.size());
        Assert.areEqual('Test Guardian', result.guardians[0].name);
        Assert.areEqual('555-0100', result.guardians[0].phone);
        Assert.areEqual('guardian@example.com', result.guardians[0].email);
        Assert.areEqual(2, result.enrollments.size());
        Assert.areEqual('In Progress', result.enrollments[0].status);
        Assert.areEqual('Test Mentor', result.mentorName);
        Assert.areEqual(2, result.meetings.size());
        Assert.areEqual(TODAY.addDays(-2), result.lastMeetingDate);
        Assert.isFalse(result.isInactive);
        Assert.areEqual(Date.newInstance(2026, 11, 21), result.lastAttendanceDate);
        Assert.areEqual('Test Fall', result.termName);
        Assert.areEqual(1, result.termAttendanceCount);
    }

    @isTest
    static void handlesMissingData() {
        YouthSummaryController.Summary result = getSummary('Empty', TODAY);
        Assert.isTrue(result.households.isEmpty());
        Assert.isTrue(result.guardians.isEmpty());
        Assert.isTrue(result.enrollments.isEmpty());
        Assert.isNull(result.mentorName);
        Assert.isTrue(result.meetings.isEmpty());
        Assert.isFalse(result.isInactive, 'Sans mentor, il n\'y a pas d\'alerte');
        Assert.isNull(result.lastAttendanceDate);
        Assert.areEqual(0, result.termAttendanceCount);
    }

    @isTest
    static void ignoresAbsencesAndFutureSessions() {
        addAttendance(Date.newInstance(2026, 11, 14), 'Completed');
        addAttendance(Date.newInstance(2026, 11, 21), 'Absent');
        addAttendance(Date.newInstance(2026, 11, 28), 'Excused');
        addAttendance(Date.newInstance(2026, 12, 5), 'Completed'); // futur

        YouthSummaryController.Summary result = getSummary('Youth', TODAY);
        Assert.areEqual(1, result.termAttendanceCount);
        Assert.areEqual(Date.newInstance(2026, 11, 14), result.lastAttendanceDate);
    }

    @isTest
    static void countsFirstAndLastDayOfTerm() {
        addAttendance(Date.newInstance(2026, 9, 11), 'Completed');  // veille du début : exclu
        addAttendance(Date.newInstance(2026, 9, 12), 'Completed');  // premier jour : inclus
        addAttendance(Date.newInstance(2026, 12, 19), 'Completed'); // dernier jour : inclus
        addAttendance(Date.newInstance(2026, 12, 20), 'Completed'); // pendant les vacances

        Assert.areEqual(2, getSummary('Youth', Date.newInstance(2026, 12, 19)).termAttendanceCount);

        // Pendant les vacances : aucune période, mais la dernière présence reste connue
        YouthSummaryController.Summary holidays = getSummary('Youth', Date.newInstance(2026, 12, 25));
        Assert.isNull(holidays.termName);
        Assert.isNull(holidays.termAttendanceCount);
        Assert.areEqual(Date.newInstance(2026, 12, 20), holidays.lastAttendanceDate);

        // Nouvelle période : le compteur repart à zéro
        YouthSummaryController.Summary spring = getSummary('Youth', Date.newInstance(2027, 1, 9));
        Assert.areEqual('Test Spring', spring.termName);
        Assert.areEqual(0, spring.termAttendanceCount);
    }

    @isTest
    static void flagsInactivityAfterThreeWeeks() {
        Mentor_Match__c match = addMatch(null);
        Assert.isTrue(getSummary('Youth', TODAY).isInactive, 'Aucune rencontre connue');

        addMeeting(match, TODAY.addDays(-20), 'Completed');
        addMeeting(match, TODAY.addDays(-1), 'Absent');   // ne compte pas
        addMeeting(match, TODAY.addDays(5), 'Completed'); // futur, ne compte pas
        Assert.isFalse(getSummary('Youth', TODAY).isInactive, '20 jours : pas encore');
        Assert.isTrue(getSummary('Youth', TODAY.addDays(1)).isInactive, '21 jours : alerte');
    }

    @isTest
    static void newMatchHasThreeWeeksForFirstMeeting() {
        addMatch(TODAY.addDays(-5));
        Assert.isFalse(getSummary('Youth', TODAY).isInactive);
        Assert.isTrue(getSummary('Youth', TODAY.addDays(16)).isInactive);
    }

    @isTest
    static void refusesPersonWhoIsNotYouth() {
        String message;
        try {
            getSummary('Mentor', TODAY);
        } catch (AuraHandledException e) {
            message = e.getMessage();
        }
        Assert.isTrue(message != null && message.contains('not a youth participant'), message);
    }

    @isTest
    static void refusesUserWithoutPermission() {
        Id youthId = person('Youth').Id;
        User limitedUser = new User(
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce'].Id,
            LastName = 'Limited', Alias = 'limited', Email = 'limited@example.com',
            Username = 'limited' + Crypto.getRandomLong() + '@example.com',
            TimeZoneSidKey = 'America/New_York', LocaleSidKey = 'en_US',
            LanguageLocaleKey = 'en_US', EmailEncodingKey = 'UTF-8');
        String message;
        System.runAs(limitedUser) {
            try {
                YouthSummaryController.getSummary(youthId);
            } catch (AuraHandledException e) {
                message = e.getMessage();
            }
        }
        Assert.isTrue(message != null && message.contains('permission'), message);
    }
}
