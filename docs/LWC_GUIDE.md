# Guide du composant « Youth Summary »

**En une phrase, pour l'entretien :** « Youth Summary rassemble sur la fiche d'un jeune sa famille, ses inscriptions, son mentor et ses présences, et avertit l'équipe s'il n'a pas vu son mentor depuis trois semaines. »

Le composant est en lecture seule. Il s'affiche en haut de la fiche, dans l'application **Program Management**, uniquement si **Is Youth** est coché.

## 1. Architecture

```mermaid
flowchart LR
    A[Fiche du jeune] -- recordId --> B[LWC youthSummary]
    B -- "@wire" --> C[Apex YouthSummaryController]
    C -- SOQL --> D[(Données Salesforce)]
    C -. lit .-> E[School Terms]
    C -- Summary --> B
```

1. L'utilisateur ouvre la fiche d'un jeune. Salesforce donne son Id au composant.
2. Le composant appelle la méthode Apex `getSummary`.
3. Apex lit les données, fait les calculs et renvoie un seul objet, `Summary`.
4. Le composant l'affiche.

**Règle simple : Apex calcule, le LWC affiche.**

## 2. Le rôle de chaque fichier

| Fichier | Rôle |
|---|---|
| `classes/YouthSummaryController.cls` | Lit les données et calcule les dates, le total et l'alerte |
| `classes/YouthSummaryControllerTest.cls` | Vérifie le contrôleur avec des données fictives |
| `lwc/youthSummary/youthSummary.html` | Structure de l'écran : quatre sections |
| `lwc/youthSummary/youthSummary.js` | Appelle Apex et prépare les textes |
| `lwc/youthSummary/youthSummary.css` | Grille responsive et couleur de l'alerte |
| `lwc/youthSummary/youthSummary.js-meta.xml` | Autorise le composant sur les pages Account |
| `objects/School_Term__mdt` et `customMetadata/` | Dates des périodes scolaires |
| `flexipages/Account_Record_Page2` | Page où le composant est placé |

## 3. Les méthodes Apex importantes

| Méthode | Ce qu'elle fait |
|---|---|
| `getSummary` | Seule méthode appelée par le LWC. Vérifie que la personne est un jeune, puis remplit les quatre sections |
| `addHousehold` | Trouve les foyers du jeune, puis les membres ayant le rôle Guardian |
| `addEnrollments` | Liste les inscriptions et leurs statuts |
| `addMentoring` | Trouve le mentor actuel et les cinq dernières rencontres |
| `isInactive` | Décide si l'alerte s'affiche |
| `addStudyHall` | Trouve la dernière présence et compte celles de la période en cours |
| `findCurrentTerm` | Cherche la période scolaire qui contient la date du jour |

### Les règles de calcul

- **Présence** = statut `Completed`, à une date passée. `Absent`, `Excused`, `Enrolled` et les séances futures ne comptent pas.
- **Période scolaire** : le premier et le dernier jour sont inclus. Pendant les vacances, l'écran affiche « No school term in progress ».
- **Alerte** : elle s'affiche à partir de **21 jours** sans rencontre, seulement si le jeune a un mentor actuel. Un match qui vient de commencer laisse trois semaines pour la première rencontre. S'il n'y a ni rencontre ni date de début, l'alerte s'affiche aussi.

## 4. Les concepts à connaître

| Concept | Explication simple | Dans le code |
|---|---|---|
| `recordId` | L'Id de la fiche ouverte, donné par Salesforce | `@api recordId;` |
| `@api` | Rend une propriété publique : la page peut la remplir | `@api recordId;` |
| `@wire` | Appelle Apex automatiquement et remet l'écran à jour quand les données arrivent | `@wire(getSummary, { accountId: '$recordId' })` |
| `$` dans `'$recordId'` | « Rappelle Apex si cette valeur change » | Même ligne |
| `@AuraEnabled` | Autorise le LWC à appeler une méthode Apex ou à lire une propriété | `getSummary` et `Summary` |
| `cacheable=true` | Garde le résultat en mémoire pour aller plus vite. Obligatoire avec `@wire`, et interdit de modifier des données | `@AuraEnabled(cacheable=true)` |
| `refreshApex` | Redemande des données fraîches | Bouton Refresh |

**Pourquoi un bouton Refresh ?** Le résultat étant gardé en mémoire, une rencontre ajoutée à l'instant peut ne pas apparaître tout de suite.

## 5. Les requêtes SOQL

Le contrôleur fait 8 requêtes par fiche, sur 100 autorisées. Aucune n'est dans une boucle.

Exemple, les rencontres :

```sql
SELECT Id, ActualCompletionDate, Mentor_Match__r.Account__r.Name
FROM BenefitDisbursement
WHERE Mentor_Match__r.youth__c = :youth.Id
AND DisbursementStatus = 'Completed'
AND ActualCompletionDate <= :currentTime
WITH USER_MODE
ORDER BY ActualCompletionDate DESC
LIMIT 5
```

- `Mentor_Match__r.Account__r.Name` suit deux relations : rencontre → match → mentor. `__r` sert à suivre une relation, `__c` à lire le champ.
- `:youth.Id` insère une variable Apex, sans risque d'injection.
- `WITH USER_MODE` applique les droits de l'utilisateur.
- `ORDER BY … DESC LIMIT 5` garde les cinq plus récentes.

Les foyers utilisent une **sous-requête** : on garde seulement les comptes qui ont un `PartyRelationshipGroup` de type Household et actif.

## 6. Sécurité

| Protection | Effet |
|---|---|
| `with sharing` | L'utilisateur ne voit que les enregistrements partagés avec lui |
| `WITH USER_MODE` | Salesforce vérifie les droits sur chaque objet et chaque champ (CRUD et FLS) |
| Champs jamais lus | Birthdate, Referral Source et Background Check ne sont pas dans les requêtes |
| `Is_Youth__c = TRUE` | Apex refuse une personne qui n'est pas un jeune, même si la page est mal configurée |
| Message d'erreur simple | Aucun détail technique n'est montré |

**Attention :** le composant ne montre pas les données sensibles, mais l'onglet **Details** juste en dessous affiche Birthdate et Referral Source à qui en a le droit. Ce sont les permissions qui protègent ces champs, pas le LWC. Avant de donner un accès à l'accueil, il faut créer le profil dédié décrit dans `AUDIT_REPORT.md` (décision 4).

Aujourd'hui, un utilisateur sans ces droits voit « You do not have permission to view this summary. »

## 7. Résultats des tests

### Tests Apex : 8 sur 8 réussis, 100 % du contrôleur couvert

| Test | Vérifie |
|---|---|
| `returnsCompleteSummary` | Un jeune avec toutes ses données |
| `handlesMissingData` | Un jeune sans foyer, inscription, mentor ni présence |
| `ignoresAbsencesAndFutureSessions` | Absent, Excused et séances futures exclus |
| `countsFirstAndLastDayOfTerm` | Limites de période, vacances, remise à zéro |
| `flagsInactivityAfterThreeWeeks` | Pas d'alerte à 20 jours, alerte à 21 |
| `newMatchHasThreeWeeksForFirstMeeting` | Délai pour un nouveau match |
| `refusesPersonWhoIsNotYouth` | Refus pour un adulte |
| `refusesUserWithoutPermission` | Refus pour un utilisateur sans droits |

Les tests créent leurs propres données et fixent la date du jour : ils donnent toujours le même résultat.

### Vérification à l'écran, le 7 décembre 2026

| Jeune | Foyer et guardian | Mentor | Dernière rencontre | Alerte | Dernière présence | Fall 2026 |
|---|---|---|---|---|---|---|
| Jayden | Johnson, Keisha | Mark | Dec 5 | Non | Nov 21 | 4 |
| Yasin | Aucun | Aucun | — | Non | Nov 21 | 2 |
| Sara (Elm Rd) | Elm Rd, aucun guardian | Gloria | Nov 28 | Non | — | 0 |
| Sara (Birch St) | Birch St, aucun guardian | Aucun | — | Non | Nov 14 | 1 |
| Grace | Okafor, Daniel | Aucun (Waiting since Oct 5) | — | Non | — | 0 |
| Lucas | Pham, aucun guardian | Mark | Oct 17 | **Oui** | — | 0 |

Le composant n'apparaît pas sur la fiche de Mark, qui n'est pas un jeune. D'après les données, Yassine et Andre ont aussi l'alerte.

**Bug trouvé et corrigé :** les mois s'affichaient en arabe, car le composant de date standard suit la langue régionale de l'utilisateur. Les dates sont maintenant formatées en anglais dans le JavaScript.

## 8. Déploiement

```bash
# Simuler
sf project deploy start --dry-run -x manifest/youth-summary.xml -l RunSpecifiedTests -t YouthSummaryControllerTest

# Déployer
sf project deploy start -x manifest/youth-summary.xml -l RunSpecifiedTests -t YouthSummaryControllerTest

# Relancer les tests
sf apex run test -n YouthSummaryControllerTest -c -r human -w 10

# Afficher le résumé de chaque jeune
sf apex run -f scripts/apex/checkYouthSummary.apex
```

**Ajouter une période scolaire, sans code :** Setup → Custom Metadata Types → School Term → **Manage Records** → **New**.

**Revenir à l'ancienne page :** la version d'origine est dans `docs/audit-backup/Account_Record_Page2.before.xml`.

## 9. Limites

- **Une seule page.** Le composant est visible sur ordinateur, dans Program Management. Les autres applications et le téléphone utilisent d'autres pages.
- **Dates des périodes à confirmer** avec Northgate (voir `DEMO_DATA.md`).
- **Nom du programme dans le code.** Renommer « Saturday Study Hall » demande de modifier le contrôleur.
- **Guardian = rôle dans le foyer.** Cela ne prouve pas une responsabilité juridique ni le droit de venir chercher l'enfant.
- **Un seul mentor affiché** : le match actif le plus récent.
- **Horaires Spring 2027 inchangés**, en attente de confirmation. Le calcul utilise la date de présence, pas l'heure de fin.
- **Flow non modifié.** Ses limites restent décrites dans `FLOW_GUIDE.md`.

## 10. Questions possibles en entretien

**Pourquoi un LWC et pas un rapport ?** Les informations viennent de plusieurs objets. L'équipe les voit en un seul endroit, sans chercher.

**Pourquoi une seule méthode Apex ?** Un seul appel charge tout l'écran : c'est plus simple et plus rapide.

**Pourquoi un Custom Metadata Type ?** Les dates changent chaque année. Un administrateur peut les modifier sans développeur, et elles se déploient avec le code.
