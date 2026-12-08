// =====================================================================
// DONNÉES FICTIVES : présences au Saturday Study Hall
//
// Réutilise le calendrier « Saturday Study Hall - Spring 2027 » et ses
// sessions. Aucune session n'est créée ni modifiée.
// Rejouable : chaque présence a une clé unique dans Description.
//
// Exécution : sf apex run -f scripts/apex/seedStudyHallAttendance.apex
// =====================================================================

// Une petite classe pour décrire une présence (ou une absence) à créer.
class Attendance {
    String enrollmentId; // ProgramEnrollment.Source_Enrollment_ID__c
    Date day;            // doit être la date d'une session existante
    String status;       // Completed = présent, Absent, Excused = absence excusée
    String key;          // clé unique, qui signale aussi une donnée fictive
    Attendance(String enrollmentId, Date day, String status) {
        this.enrollmentId = enrollmentId;
        this.day = day;
        this.status = status;
        this.key = '[DEMO] NG-ATT ' + enrollmentId + ' ' + String.valueOf(day);
    }
}

// 1. LA LISTE DES PRÉSENCES
List<Attendance> attendances = new List<Attendance>{
    // Jayden Johnson : 4 présences (3 de janvier à mars, 1 en avril)
    new Attendance('NG-E002', Date.newInstance(2027, 1, 9), 'Completed'),
    new Attendance('NG-E002', Date.newInstance(2027, 1, 16), 'Completed'),
    new Attendance('NG-E002', Date.newInstance(2027, 1, 23), 'Completed'),
    new Attendance('NG-E002', Date.newInstance(2027, 4, 10), 'Completed'),
    // Yasin Amrani : 2 présences, puis une absence
    new Attendance('NG-E004', Date.newInstance(2027, 1, 9), 'Completed'),
    new Attendance('NG-E004', Date.newInstance(2027, 1, 23), 'Completed'),
    new Attendance('NG-E004', Date.newInstance(2027, 1, 30), 'Absent'),
    // Sara Cohen (Birch St) : 1 présence, puis une absence excusée
    new Attendance('NG-E006', Date.newInstance(2027, 1, 16), 'Completed'),
    new Attendance('NG-E006', Date.newInstance(2027, 1, 23), 'Excused')
};

// 2. LES LECTURES : une requête par objet, jamais dans une boucle
Set<String> keys = new Set<String>();
Set<String> enrollmentIds = new Set<String>();
for (Attendance a : attendances) {
    keys.add(a.key);
    enrollmentIds.add(a.enrollmentId);
}

Benefit homework = [
    SELECT Id, UnitId
    FROM Benefit
    WHERE Name = 'Homework Support' AND Program.Name = 'Saturday Study Hall'
];

Map<String, ProgramEnrollment> enrollments = new Map<String, ProgramEnrollment>();
for (ProgramEnrollment pe : [
    SELECT Id, ContactId, Contact.AccountId, Source_Enrollment_ID__c
    FROM ProgramEnrollment
    WHERE Source_Enrollment_ID__c IN :enrollmentIds
    AND Program.Name = 'Saturday Study Hall'
]) {
    enrollments.put(pe.Source_Enrollment_ID__c, pe);
}
System.assertEquals(enrollmentIds.size(), enrollments.size(), 'Inscription Study Hall introuvable');

// Les sessions existantes, rangées par date
Map<Date, BenefitSession> sessions = new Map<Date, BenefitSession>();
for (BenefitSession s : [
    SELECT Id, StartDateTime
    FROM BenefitSession
    WHERE BenefitSchedule.Name = 'Saturday Study Hall - Spring 2027'
    AND BenefitSchedule.BenefitId = :homework.Id
]) {
    sessions.put(s.StartDateTime.dateGmt(), s);
}

// 3. LES BENEFIT ASSIGNMENTS : on crée seulement ceux qui manquent
Map<Id, Id> assignmentByEnrollment = new Map<Id, Id>();
for (BenefitAssignment ba : [
    SELECT Id, ProgramEnrollmentId
    FROM BenefitAssignment
    WHERE BenefitId = :homework.Id AND ProgramEnrollment.Source_Enrollment_ID__c IN :enrollmentIds
]) {
    assignmentByEnrollment.put(ba.ProgramEnrollmentId, ba.Id);
}

List<BenefitAssignment> newAssignments = new List<BenefitAssignment>();
for (ProgramEnrollment pe : enrollments.values()) {
    if (!assignmentByEnrollment.containsKey(pe.Id)) {
        newAssignments.add(new BenefitAssignment(
            BenefitId = homework.Id,
            EnrolleeId = pe.ContactId,
            ParentRecordId = pe.Id,
            ProgramEnrollmentId = pe.Id,
            UnitOfMeasureId = homework.UnitId,
            Status = 'Enrolled'
        ));
    }
}
insert newAssignments;
for (BenefitAssignment ba : newAssignments) {
    assignmentByEnrollment.put(ba.ProgramEnrollmentId, ba.Id);
}

// 4. LES PRÉSENCES : on saute celles qui existent déjà
Set<String> existingKeys = new Set<String>();
for (BenefitDisbursement bd : [
    SELECT Description FROM BenefitDisbursement WHERE Description IN :keys
]) {
    existingKeys.add(bd.Description);
}

List<BenefitDisbursement> toInsert = new List<BenefitDisbursement>();
for (Attendance a : attendances) {
    if (existingKeys.contains(a.key)) {
        continue;
    }
    ProgramEnrollment pe = enrollments.get(a.enrollmentId);
    BenefitSession session = sessions.get(a.day);
    // Pas de session à cette date : tout s'arrête et rien n'est enregistré
    System.assert(session != null, 'Aucune session le ' + String.valueOf(a.day));

    toInsert.add(new BenefitDisbursement(
        BenefitAssignmentId = assignmentByEnrollment.get(pe.Id),
        BenefitSessionId = session.Id,
        RecipientId = pe.Contact.AccountId,
        RecipientType = 'Program Enrollment',
        ProgramEnrollmentId = pe.Id,
        UnitOfMeasureId = homework.UnitId,
        DisbursedQuantity = a.status == 'Completed' ? 1 : 0, // absent = 0 session reçue
        DisbursementStatus = a.status,
        // Heure de DÉBUT : l'heure de fin enregistrée (23h) semble erronée.
        ActualCompletionDate = session.StartDateTime,
        Description = a.key
    ));
}
insert toInsert;

System.debug('RESULTAT Study Hall : ' + newAssignments.size() + ' assignments créés, '
    + toInsert.size() + ' présences/absences créées, ' + existingKeys.size() + ' déjà présentes');
