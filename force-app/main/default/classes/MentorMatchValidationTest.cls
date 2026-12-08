/**
 * Teste le Flow « Mentor Match Validation ».
 * Les personnes et les matchs créés ici sont fictifs : Salesforce annule
 * automatiquement toutes les données d'un test à la fin de son exécution.
 */
@isTest
private class MentorMatchValidationTest {

    // ---------- Méthodes d'aide ----------

    private static Account createPerson(String lastName) {
        Account person = new Account(
            FirstName = 'Test',
            LastName = lastName,
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('PersonAccount').getRecordTypeId()
        );
        insert person;
        return person;
    }

    private static Account createMentor(String checkStatus, Date clearedDate) {
        Account mentor = createPerson('Mentor');
        mentor.Is_Mentor__c = true;
        mentor.Mentor_Status__c = 'Active';
        mentor.Background_Check_Status__c = checkStatus;
        mentor.Background_Check_Cleared_Date__c = clearedDate;
        update mentor;
        return mentor;
    }

    private static Account createValidMentor() {
        return createMentor('Cleared', Date.today().addMonths(-6));
    }

    private static Mentor_Match__c newMatch(Id mentorId, Id youthId) {
        return new Mentor_Match__c(Account__c = mentorId, youth__c = youthId, status__c = 'Active');
    }

    // Essaie de créer le match et vérifie que le Flow le refuse avec le bon message
    private static void assertRefused(Mentor_Match__c match, String expectedMessage) {
        Database.SaveResult result = Database.insert(match, false);
        Assert.isFalse(result.isSuccess(), 'Le match aurait dû être refusé');
        Assert.isTrue(result.getErrors()[0].getMessage().contains(expectedMessage),
            'Message reçu : ' + result.getErrors()[0].getMessage());
    }

    // ---------- Création ----------

    @isTest
    static void validMatchesAreAccepted() {
        Account mentor = createValidMentor();
        insert newMatch(mentor.Id, createPerson('Youth1').Id);
        insert newMatch(mentor.Id, createPerson('Youth2').Id);
        Assert.areEqual(2, [SELECT COUNT() FROM Mentor_Match__c WHERE Account__c = :mentor.Id]);
    }

    @isTest
    static void thirdActiveMatchIsRefused() {
        Account mentor = createValidMentor();
        insert newMatch(mentor.Id, createPerson('Youth1').Id);
        insert newMatch(mentor.Id, createPerson('Youth2').Id);
        assertRefused(newMatch(mentor.Id, createPerson('Youth3').Id), 'already has two active matches');
    }

    @isTest
    static void duplicateIsRefused() {
        Account mentor = createValidMentor();
        Account youth = createPerson('Youth');
        insert newMatch(mentor.Id, youth.Id);
        assertRefused(newMatch(mentor.Id, youth.Id), 'already have an active match');
    }

    @isTest
    static void ineligiblePersonIsRefused() {
        Account youth = createPerson('Youth');
        Account inactiveMentor = createValidMentor();
        inactiveMentor.Mentor_Status__c = 'Inactive';
        update inactiveMentor;

        assertRefused(newMatch(createPerson('NotMentor').Id, youth.Id), 'active mentor');
        assertRefused(newMatch(inactiveMentor.Id, youth.Id), 'active mentor');
        assertRefused(newMatch(null, youth.Id), 'active mentor');
    }

    @isTest
    static void invalidBackgroundCheckIsRefused() {
        Account youth = createPerson('Youth');
        Date tooOld = Date.today().addMonths(-25);
        assertRefused(newMatch(createMentor('Pending', null).Id, youth.Id), 'background check');
        assertRefused(newMatch(createMentor('Cleared', null).Id, youth.Id), 'background check');
        assertRefused(newMatch(createMentor('Cleared', tooOld).Id, youth.Id), 'background check');
    }

    // ---------- Modification ----------

    // Même situation que Gloria : le contrôle expire APRÈS la création du match
    @isTest
    static void existingMatchCanBeEditedAndClosedButNotReopened() {
        Account mentor = createValidMentor();
        Mentor_Match__c match = newMatch(mentor.Id, createPerson('Youth').Id);
        insert match;
        mentor.Background_Check_Cleared_Date__c = Date.today().addYears(-3);
        update mentor;

        match.Start_Date__c = Date.today(); // simple modification : acceptée
        update match;
        match.status__c = 'Ended';          // clôture : acceptée
        update match;

        match.status__c = 'Active';         // réouverture : contrôlée, donc refusée
        Database.SaveResult result = Database.update(match, false);
        Assert.isFalse(result.isSuccess(), 'La réouverture aurait dû être refusée');
    }

    // Le match modifié ne doit pas se compter lui-même
    @isTest
    static void currentMatchIsExcludedFromCount() {
        Account mentor = createValidMentor();
        insert newMatch(mentor.Id, createPerson('Youth1').Id);
        Mentor_Match__c match = newMatch(mentor.Id, createPerson('Youth2').Id);
        insert match;

        match.youth__c = createPerson('Youth3').Id;
        update match;
        Assert.areEqual(match.youth__c, [SELECT youth__c FROM Mentor_Match__c WHERE Id = :match.Id].youth__c);
    }
}