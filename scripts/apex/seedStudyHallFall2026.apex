// =====================================================================
// DONNÉES FICTIVES : calendrier Study Hall « Fall 2026 » et présences
//
// À lancer APRÈS seedStudyHallAttendance.apex, qui crée les
// Benefit Assignments « Homework Support » réutilisés ici.
// Rejouable : le calendrier, les sessions et les présences ne sont
// créés que s'ils n'existent pas encore.
//
// Exécution : sf apex run -f scripts/apex/seedStudyHallFall2026.apex
// =====================================================================

// Une présence (ou une absence) à créer
class Attendance {
    String enrollmentId; // ProgramEnrollment.Source_Enrollment_ID__c
    Date day;
    String status;       // Completed = présent, Absent, Excused = absence excusée
    String key;
    Attendance(String enrollmentId, Date day, String status) {
        this.enrollmentId = enrollmentId;
        this.day = day;
        this.status = status;
        this.key = '[DEMO] NG-ATT ' + enrollmentId + ' ' + String.valueOf(day);
    }
}

// 1. LES DONNÉES VOULUES
String scheduleName = '[DEMO] Saturday Study Hall - Fall 2026';
List<Date> days = new List<Date>{ // cinq samedis passés
    Date.newInstance(2026, 9, 19),
    Date.newInstance(2026, 10, 10),
    Date.newInstance(2026, 11, 14),
    Date.newInstance(2026, 11, 21),
    Date.newInstance(2026, 12, 5)
};
List<Attendance> attendances = new List<Attendance>{
    // Jayden Johnson : 4 présences
    new Attendance('NG-E002', days[0], 'Completed'),
    new Attendance('NG-E002', days[1], 'Completed'),
    new Attendance('NG-E002', days[2], 'Completed'),
    new Attendance('NG-E002', days[3], 'Completed'),
    // Yasin Amrani : 2 présences, puis une absence
    new Attendance('NG-E004', days[1], 'Completed'),
    new Attendance('NG-E004', days[3], 'Completed'),
    new Attendance('NG-E004', days[4], 'Absent'),
    // Sara Cohen (Birch St) : 1 présence, puis une absence excusée
    new Attendance('NG-E006', days[2], 'Completed'),
    new Attendance('NG-E006', days[3], 'Excused')
};
// Horaire fictif : 15h-17h GMT, donc le même jour au Maroc et à Cleveland
Time startTime = Time.newInstance(15, 0, 0, 0);
Time endTime = Time.newInstance(17, 0, 0, 0);

// 2. LE CALENDRIER : on le réutilise s'il existe
Benefit homework = [
    SELECT Id, UnitId
    FROM Benefit
    WHERE Name = 'Homework Support' AND Program.Name = 'Saturday Study Hall'
];
List<BenefitSchedule> schedules = [SELECT Id FROM BenefitSchedule WHERE Name = :scheduleName];
if (schedules.isEmpty()) {
    schedules.add(new BenefitSchedule(
        Name = scheduleName,
        BenefitId = homework.Id,
        Description = 'Fictional schedule for demo purposes only.',
        FirstSessionStartDateTime = Datetime.newInstanceGmt(days[0], startTime),
        FirstSessionEndDateTime = Datetime.newInstanceGmt(days[0], endTime),
        DefaultBenefitQuantity = 1
    ));
    insert schedules;
}

// 3. LES SESSIONS : on crée seulement celles qui manquent
Map<Date, BenefitSession> sessions = new Map<Date, BenefitSession>();
for (BenefitSession s : [
    SELECT Id, StartDateTime FROM BenefitSession WHERE BenefitScheduleId = :schedules[0].Id
]) {
    sessions.put(s.StartDateTime.dateGmt(), s);
}
List<BenefitSession> newSessions = new List<BenefitSession>();
for (Date day : days) {
    if (!sessions.containsKey(day)) {
        BenefitSession s = new BenefitSession(
            Name = String.valueOf(day) + ': ' + scheduleName,
            BenefitScheduleId = schedules[0].Id,
            StartDateTime = Datetime.newInstanceGmt(day, startTime),
            EndDateTime = Datetime.newInstanceGmt(day, endTime),
            Status = 'Completed'
        );
        newSessions.add(s);
        sessions.put(day, s);
    }
}
insert newSessions;

// 4. LES PRÉSENCES : on saute celles qui existent déjà
Set<String> keys = new Set<String>();
Set<String> enrollmentIds = new Set<String>();
for (Attendance a : attendances) {
    keys.add(a.key);
    enrollmentIds.add(a.enrollmentId);
}
Map<String, BenefitAssignment> assignments = new Map<String, BenefitAssignment>();
for (BenefitAssignment ba : [
    SELECT Id, ProgramEnrollmentId, ProgramEnrollment.Source_Enrollment_ID__c,
           ProgramEnrollment.Contact.AccountId
    FROM BenefitAssignment
    WHERE BenefitId = :homework.Id
    AND ProgramEnrollment.Source_Enrollment_ID__c IN :enrollmentIds
]) {
    assignments.put(ba.ProgramEnrollment.Source_Enrollment_ID__c, ba);
}
System.assertEquals(enrollmentIds.size(), assignments.size(),
    'Lancer d\'abord seedStudyHallAttendance.apex');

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
    BenefitAssignment ba = assignments.get(a.enrollmentId);
    BenefitSession session = sessions.get(a.day);
    toInsert.add(new BenefitDisbursement(
        BenefitAssignmentId = ba.Id,
        BenefitSessionId = session.Id,
        RecipientId = ba.ProgramEnrollment.Contact.AccountId,
        RecipientType = 'Program Enrollment',
        ProgramEnrollmentId = ba.ProgramEnrollmentId,
        UnitOfMeasureId = homework.UnitId,
        DisbursedQuantity = a.status == 'Completed' ? 1 : 0,
        DisbursementStatus = a.status,
        ActualCompletionDate = session.StartDateTime,
        Description = a.key
    ));
}
insert toInsert;

System.debug('RESULTAT Fall 2026 : ' + newSessions.size() + ' sessions créées, '
    + toInsert.size() + ' présences/absences créées, ' + existingKeys.size() + ' déjà présentes');
