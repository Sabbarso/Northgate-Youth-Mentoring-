// =====================================================================
// VÉRIFICATION du Flow « Mentor Match Validation » sur les vraies données
//
// Rien n'est conservé : Database.rollback annule tout à la fin.
// Exécution : sf apex run -f scripts/apex/checkMentorMatchFlow.apex
// =====================================================================
Map<String, Id> people = new Map<String, Id>();
for (Account a : [SELECT Id, Source_Person_ID__c FROM Account WHERE Source_Person_ID__c LIKE 'NG-P%']) {
    people.put(a.Source_Person_ID__c, a.Id);
}
Id grace = people.get('NG-P011');
Id mark = people.get('NG-P014');

Savepoint start = Database.setSavepoint();
try {
    // 1. Quatre créations qui doivent être REFUSÉES
    Map<String, Mentor_Match__c> refused = new Map<String, Mentor_Match__c>{
        'Mark + Grace (3e match)' => new Mentor_Match__c(Account__c = mark, youth__c = grace, status__c = 'Active'),
        'Mark + Jayden (doublon)' => new Mentor_Match__c(Account__c = mark, youth__c = people.get('NG-P001'), status__c = 'Active'),
        'Daniel + Grace (Pending)' => new Mentor_Match__c(Account__c = people.get('NG-P012'), youth__c = grace, status__c = 'Active'),
        'Keisha + Grace (pas mentor)' => new Mentor_Match__c(Account__c = people.get('NG-P003'), youth__c = grace, status__c = 'Active')
    };
    for (String label : refused.keySet()) {
        // DML dans une boucle : acceptable ici, quatre essais indépendants
        Database.SaveResult r = Database.insert(refused.get(label), false);
        System.debug('RESULTAT ' + label + ' : '
            + (r.isSuccess() ? 'ACCEPTE (anormal)' : 'refusé - ' + r.getErrors()[0].getMessage()));
    }

    // 2. Les cinq matchs historiques doivent pouvoir être modifiés puis CLÔTURÉS
    List<Mentor_Match__c> history = [SELECT Id FROM Mentor_Match__c WHERE Source_Match_ID__c LIKE 'NG-MM%'];
    for (Mentor_Match__c m : history) { m.Start_Date__c = Date.today(); }
    update history;
    for (Mentor_Match__c m : history) { m.status__c = 'Ended'; }
    update history;
    System.debug('RESULTAT modification et clôture acceptées : ' + history.size() + ' matchs');

    // 3. Mark n'a plus de match actif : Grace peut lui être confiée
    insert new Mentor_Match__c(Account__c = mark, youth__c = grace, status__c = 'Active');
    System.debug('RESULTAT Mark + Grace après clôture : accepté');
} finally {
    Database.rollback(start);
    System.debug('RESULTAT tout est annulé');
}
