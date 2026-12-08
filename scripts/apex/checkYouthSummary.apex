// =====================================================================
// VÉRIFICATION : affiche ce que Youth Summary renvoie pour chaque jeune.
// Lecture seule. Exécution : sf apex run -f scripts/apex/checkYouthSummary.apex
// =====================================================================
for (Account youth : [
    SELECT Id, Name, Source_Person_ID__c
    FROM Account
    WHERE Source_Person_ID__c LIKE 'NG-P%' AND Is_Youth__c = TRUE
    ORDER BY Source_Person_ID__c
]) {
    // Appel dans une boucle : acceptable ici, seulement 10 jeunes (80 requêtes sur 100)
    System.debug(youth.Source_Person_ID__c + ' ' + youth.Name + ' : '
        + JSON.serialize(YouthSummaryController.getSummary(youth.Id)));
}
