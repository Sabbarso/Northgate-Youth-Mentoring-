// =====================================================================
// DONNÉES FICTIVES : rencontres de mentorat (One-to-One Mentoring)
//
// Une rencontre = un enregistrement standard BenefitDisbursement.
// Rejouable : chaque rencontre a une clé unique dans Description.
// Si la clé existe déjà, la rencontre n'est pas recréée.
//
// Exécution : sf apex run -f scripts/apex/seedMentoringMeetings.apex
// =====================================================================

// Une petite classe pour décrire une rencontre à créer.
class Meeting {
    String key;          // clé unique, qui signale aussi une donnée fictive
    String matchId;      // Mentor_Match__c.Source_Match_ID__c
    String enrollmentId; // ProgramEnrollment.Source_Enrollment_ID__c
    Date day;
    Meeting(String key, String matchId, String enrollmentId, Date day) {
        this.key = '[DEMO] ' + key;
        this.matchId = matchId;
        this.enrollmentId = enrollmentId;
        this.day = day;
    }
}

// 1. LA LISTE DES RENCONTRES (pour en ajouter une : ajouter une ligne)
List<Meeting> meetings = new List<Meeting>{
    new Meeting('NG-MEET-001', 'NG-MM004', 'NG-E001', Date.newInstance(2026, 11, 28)), // Jayden - Mark
    new Meeting('NG-MEET-002', 'NG-MM004', 'NG-E001', Date.newInstance(2026, 12, 5)),  // Jayden - Mark
    new Meeting('NG-MEET-003', 'NG-MM001', 'NG-E003', Date.newInstance(2026, 11, 7)),  // Yassine - Gloria
    new Meeting('NG-MEET-004', 'NG-MM002', 'NG-E005', Date.newInstance(2026, 11, 28)), // Sara (Elm Rd) - Gloria
    new Meeting('NG-MEET-005', 'NG-MM003', 'NG-E007', Date.newInstance(2026, 11, 14)), // Andre - Gloria
    new Meeting('NG-MEET-006', 'NG-MM005', 'NG-E008', Date.newInstance(2026, 10, 17))  // Lucas - Mark
};

// 2. LES LECTURES : une requête par objet, jamais dans une boucle
Set<String> keys = new Set<String>();
Set<String> matchIds = new Set<String>();
Set<String> enrollmentIds = new Set<String>();
for (Meeting m : meetings) {
    keys.add(m.key);
    matchIds.add(m.matchId);
    enrollmentIds.add(m.enrollmentId);
}

Map<String, Mentor_Match__c> matches = new Map<String, Mentor_Match__c>();
for (Mentor_Match__c mm : [
    SELECT Id, Source_Match_ID__c, youth__c, youth__r.PersonContactId
    FROM Mentor_Match__c
    WHERE Source_Match_ID__c IN :matchIds
]) {
    matches.put(mm.Source_Match_ID__c, mm);
}

Map<String, BenefitAssignment> assignments = new Map<String, BenefitAssignment>();
for (BenefitAssignment ba : [
    SELECT Id, EnrolleeId, ProgramEnrollmentId, UnitOfMeasureId,
           ProgramEnrollment.Source_Enrollment_ID__c
    FROM BenefitAssignment
    WHERE Benefit.Name = 'Individual Mentoring Session'
    AND ProgramEnrollment.Source_Enrollment_ID__c IN :enrollmentIds
]) {
    assignments.put(ba.ProgramEnrollment.Source_Enrollment_ID__c, ba);
}

Set<String> existingKeys = new Set<String>();
for (BenefitDisbursement bd : [
    SELECT Description FROM BenefitDisbursement WHERE Description IN :keys
]) {
    existingKeys.add(bd.Description);
}

// BD-000000088 avait été créé à la main pour Jayden. On le réutilise pour
// sa première rencontre, seulement s'il n'a encore ni match ni description.
List<BenefitDisbursement> manualRecord = [
    SELECT Id, BenefitAssignmentId
    FROM BenefitDisbursement
    WHERE Name = 'BD-000000088'
    AND Description = NULL
    AND Mentor_Match__c = NULL
    AND ProgramEnrollment.Source_Enrollment_ID__c = 'NG-E001'
];

// 3. LA PRÉPARATION, en mémoire
List<BenefitDisbursement> toInsert = new List<BenefitDisbursement>();
List<BenefitDisbursement> toUpdate = new List<BenefitDisbursement>();

for (Meeting m : meetings) {
    if (existingKeys.contains(m.key)) {
        continue; // déjà créée : on passe à la suivante
    }
    Mentor_Match__c mm = matches.get(m.matchId);
    BenefitAssignment ba = assignments.get(m.enrollmentId);

    // Sécurité : le match et l'inscription doivent concerner le même jeune.
    // En cas d'erreur, tout s'arrête et rien n'est enregistré.
    System.assert(mm != null && ba != null, 'Donnée source introuvable pour ' + m.key);
    System.assertEquals(mm.youth__r.PersonContactId, ba.EnrolleeId, 'Jeune différent pour ' + m.key);

    BenefitDisbursement bd = new BenefitDisbursement();
    if (m.key == '[DEMO] NG-MEET-001' && !manualRecord.isEmpty()) {
        bd.Id = manualRecord[0].Id;       // réutilisation
        toUpdate.add(bd);
    } else {
        bd.BenefitAssignmentId = ba.Id;   // non modifiable après création
        toInsert.add(bd);
    }
    bd.Mentor_Match__c = mm.Id;
    bd.RecipientId = mm.youth__c;
    bd.RecipientType = 'Program Enrollment';
    bd.ProgramEnrollmentId = ba.ProgramEnrollmentId;
    bd.UnitOfMeasureId = ba.UnitOfMeasureId;
    bd.DisbursedQuantity = 1;
    bd.DisbursementStatus = 'Completed';
    // 15h GMT : même jour au Maroc et à Cleveland
    bd.ActualCompletionDate = Datetime.newInstanceGmt(m.day, Time.newInstance(15, 0, 0, 0));
    bd.Description = m.key;
}

// 4. L'ENREGISTREMENT : une seule opération par liste
update toUpdate;
insert toInsert;

System.debug('RESULTAT rencontres : ' + toInsert.size() + ' créées, '
    + toUpdate.size() + ' réutilisée(s), ' + existingKeys.size() + ' déjà présentes');
