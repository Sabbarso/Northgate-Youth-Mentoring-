/**
 * Prépare les informations affichées par le composant LWC « youthSummary ».
 *
 * Sécurité :
 * - « with sharing » respecte les règles de partage des enregistrements ;
 * - « WITH USER_MODE » respecte les droits sur les objets et les champs ;
 * - Birthdate, Referral Source et Background Check ne sont jamais lus.
 */
public with sharing class YouthSummaryController {

    private static final Integer INACTIVITY_DAYS = 21; // trois semaines
    private static final String STUDY_HALL = 'Saturday Study Hall';

    // Modifiables par les tests uniquement, pour choisir la date et les périodes
    @TestVisible private static Datetime currentTime = System.now();
    @TestVisible private static List<School_Term__mdt> terms = School_Term__mdt.getAll().values();

    // ---------- Méthode appelée par le LWC ----------

    @AuraEnabled(cacheable=true)
    public static Summary getSummary(Id accountId) {
        try {
            List<Account> youths = [
                SELECT Id, PersonContactId
                FROM Account
                WHERE Id = :accountId AND Is_Youth__c = TRUE
                WITH USER_MODE
            ];
            if (youths.isEmpty()) {
                throw newError('This person is not a youth participant, or you do not have access.');
            }
            Account youth = youths[0];

            Summary result = new Summary();
            addHousehold(result, youth);
            addEnrollments(result, youth);
            addMentoring(result, youth);
            addStudyHall(result, youth);
            return result;
        } catch (QueryException e) {
            // L'utilisateur n'a pas accès à un objet ou à un champ
            throw newError('You do not have permission to view this summary.');
        }
    }

    // ---------- Section 1 : Household & Guardians ----------

    private static void addHousehold(Summary result, Account youth) {
        // Les foyers actifs du jeune
        Set<Id> householdIds = new Set<Id>();
        for (AccountContactRelation relation : [
            SELECT AccountId, Account.Name
            FROM AccountContactRelation
            WHERE ContactId = :youth.PersonContactId
            AND IsActive = TRUE
            AND AccountId IN (
                SELECT AccountId FROM PartyRelationshipGroup
                WHERE Type = 'Household' AND Status = 'Active'
            )
            WITH USER_MODE
            ORDER BY Account.Name
        ]) {
            householdIds.add(relation.AccountId);
            result.households.add(relation.Account.Name);
        }

        // Les personnes ayant le rôle Guardian dans ces foyers
        Set<Id> alreadyAdded = new Set<Id>();
        for (AccountContactRelation relation : [
            SELECT ContactId, Contact.Name, Contact.Phone, Contact.Email
            FROM AccountContactRelation
            WHERE AccountId IN :householdIds
            AND ContactId != :youth.PersonContactId
            AND Roles INCLUDES ('Guardian')
            AND IsActive = TRUE
            WITH USER_MODE
            ORDER BY Contact.Name
        ]) {
            if (alreadyAdded.add(relation.ContactId)) { // évite un doublon entre deux foyers
                Guardian person = new Guardian();
                person.id = relation.ContactId;
                person.name = relation.Contact.Name;
                person.phone = relation.Contact.Phone;
                person.email = relation.Contact.Email;
                result.guardians.add(person);
            }
        }
    }

    // ---------- Section 2 : Program Enrollments ----------

    private static void addEnrollments(Summary result, Account youth) {
        for (ProgramEnrollment enrollment : [
            SELECT Id, Program.Name, Status, StartDate
            FROM ProgramEnrollment
            WHERE ContactId = :youth.PersonContactId OR AccountId = :youth.Id
            WITH USER_MODE
            ORDER BY StartDate DESC
        ]) {
            Enrollment item = new Enrollment();
            item.id = enrollment.Id;
            item.programName = enrollment.Program.Name;
            item.status = enrollment.Status;
            item.startDate = enrollment.StartDate;
            result.enrollments.add(item);
        }
    }

    // ---------- Section 3 : Mentoring ----------

    private static void addMentoring(Summary result, Account youth) {
        // Le mentor actuel = le match actif le plus récent
        List<Mentor_Match__c> activeMatches = [
            SELECT Account__r.Name, Start_Date__c
            FROM Mentor_Match__c
            WHERE youth__c = :youth.Id AND status__c = 'Active'
            WITH USER_MODE
            ORDER BY Start_Date__c DESC NULLS LAST, CreatedDate DESC
            LIMIT 1
        ];

        // Les cinq dernières rencontres qui ont vraiment eu lieu
        for (BenefitDisbursement disbursement : [
            SELECT Id, ActualCompletionDate, Mentor_Match__r.Account__r.Name
            FROM BenefitDisbursement
            WHERE Mentor_Match__r.youth__c = :youth.Id
            AND DisbursementStatus = 'Completed'
            AND ActualCompletionDate <= :currentTime
            WITH USER_MODE
            ORDER BY ActualCompletionDate DESC
            LIMIT 5
        ]) {
            Meeting item = new Meeting();
            item.id = disbursement.Id;
            item.meetingDate = disbursement.ActualCompletionDate.date();
            item.mentorName = disbursement.Mentor_Match__r.Account__r?.Name;
            result.meetings.add(item);
        }
        if (!result.meetings.isEmpty()) {
            result.lastMeetingDate = result.meetings[0].meetingDate;
        }

        if (!activeMatches.isEmpty()) {
            result.mentorName = activeMatches[0].Account__r?.Name;
            result.isInactive = isInactive(result.lastMeetingDate, activeMatches[0].Start_Date__c);
        }
    }

    // Vrai si trois semaines ou plus se sont écoulées sans rencontre.
    // Un match récent laisse trois semaines pour organiser la première.
    private static Boolean isInactive(Date lastMeeting, Date matchStart) {
        Date reference = lastMeeting;
        if (reference == null || (matchStart != null && matchStart > reference)) {
            reference = matchStart;
        }
        return reference == null || reference.daysBetween(currentTime.date()) >= INACTIVITY_DAYS;
    }

    // ---------- Section 4 : Saturday Study Hall ----------

    private static void addStudyHall(Summary result, Account youth) {
        // « Completed » = présent. Absent, Excused et les dates futures sont exclus.
        List<BenefitDisbursement> lastAttendance = [
            SELECT ActualCompletionDate
            FROM BenefitDisbursement
            WHERE ProgramEnrollment.ContactId = :youth.PersonContactId
            AND ProgramEnrollment.Program.Name = :STUDY_HALL
            AND DisbursementStatus = 'Completed'
            AND ActualCompletionDate <= :currentTime
            WITH USER_MODE
            ORDER BY ActualCompletionDate DESC
            LIMIT 1
        ];
        if (!lastAttendance.isEmpty()) {
            result.lastAttendanceDate = lastAttendance[0].ActualCompletionDate.date();
        }

        School_Term__mdt term = findCurrentTerm();
        if (term == null) {
            return; // vacances : pas de période en cours, donc pas de total
        }
        // Du premier jour à 00:00 jusqu'au lendemain du dernier jour à 00:00 (exclu)
        Time midnight = Time.newInstance(0, 0, 0, 0);
        Datetime termStart = Datetime.newInstance(term.Start_Date__c, midnight);
        Datetime termEnd = Datetime.newInstance(term.End_Date__c.addDays(1), midnight);

        result.termName = term.MasterLabel;
        result.termAttendanceCount = [
            SELECT COUNT()
            FROM BenefitDisbursement
            WHERE ProgramEnrollment.ContactId = :youth.PersonContactId
            AND ProgramEnrollment.Program.Name = :STUDY_HALL
            AND DisbursementStatus = 'Completed'
            AND ActualCompletionDate <= :currentTime
            AND ActualCompletionDate >= :termStart
            AND ActualCompletionDate < :termEnd
            WITH USER_MODE
        ];
    }

    private static School_Term__mdt findCurrentTerm() {
        Date today = currentTime.date();
        for (School_Term__mdt term : terms) {
            if (term.Start_Date__c <= today && today <= term.End_Date__c) {
                return term;
            }
        }
        return null;
    }

    private static AuraHandledException newError(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }

    // ---------- Les données envoyées au LWC ----------

    public class Summary {
        @AuraEnabled public List<String> households = new List<String>();
        @AuraEnabled public List<Guardian> guardians = new List<Guardian>();
        @AuraEnabled public List<Enrollment> enrollments = new List<Enrollment>();
        @AuraEnabled public String mentorName;
        @AuraEnabled public List<Meeting> meetings = new List<Meeting>();
        @AuraEnabled public Date lastMeetingDate;
        @AuraEnabled public Boolean isInactive = false;
        @AuraEnabled public Date lastAttendanceDate;
        @AuraEnabled public String termName;
        @AuraEnabled public Integer termAttendanceCount;
    }

    public class Guardian {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String phone;
        @AuraEnabled public String email;
    }

    public class Enrollment {
        @AuraEnabled public Id id;
        @AuraEnabled public String programName;
        @AuraEnabled public String status;
        @AuraEnabled public Date startDate;
    }

    public class Meeting {
        @AuraEnabled public Id id;
        @AuraEnabled public Date meetingDate;
        @AuraEnabled public String mentorName;
    }
}
