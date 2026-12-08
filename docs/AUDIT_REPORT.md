# Rapport d'audit : Northgate Youth Mentoring (Salesforce Nonprofit Cloud)

- **Date** : 7 décembre 2026
- **Organisation** : ensias2 (alias `Northgate`), API 68.0, Salesforce CLI 2.160.6
- **Méthode** : requêtes SOQL et Tooling API, `sobject describe`, Setup Audit Trail, comparaison avec l'export `mentor_match_sheet_2026.csv` et les fichiers d'import

## 1. Résumé exécutif

**La base est saine et la migration est fidèle à la source.** Les 14 personnes, 10 inscriptions, 5 matchs et 5 Benefit Assignments sont corrects, sans doublon technique.

**Deux erreurs ont été corrigées :**

1. Le lookup **Mentor Match n'existait pas** sur Benefit Disbursement. Ce n'était pas un problème de visibilité. Il a été créé et ajouté au formulaire.
2. Les trois membres du foyer Johnson avaient le rôle `Other`. Ils ont maintenant `Child` ou `Guardian`.

**Points ouverts, à décider (section 8) :**

- Le foyer **Amrani n'existe pas** : 7 foyers sur 8 sont présents.
- Une rencontre existe déjà (**BD-000000088**, Jayden), sans lien vers son match.
- Un lien Mia → Keisha est inactif alors que son inverse est actif.
- Les champs Background Check et Birthdate sont lisibles par trop de profils. À traiter **avant** de créer des utilisateurs bénévoles.

Aucun de ces points n'empêche de commencer le développement.

## 2. Tableau de vérification

| Élément | Attendu | Résultat réel | Statut |
|---|---|---|---|
| **Environnement** | | | |
| CLI et connexion | 2.160.6, Connected | Conforme, org par défaut `Northgate` | PASS |
| Projet SFDX | `sfdx-project.json` valide | `force-app`, API 68.0 | PASS |
| Person Accounts | Activés | Record type `PersonAccount` disponible et utilisé | PASS |
| Program and Benefit Management | Activé | Objets accessibles, permission sets `AdvancedProgramManagement` et `BenefitManagementPermissionSetLicense` assignés | PASS |
| **Programmes et services** | | | |
| Unit of Measure | Session | Présent | PASS |
| Benefit Types | Mentoring, Educational Support | Présents, unité Session | PASS |
| Programs | 2 programmes | Présents, Active | PASS |
| Benefits | 2, liés au bon programme | Associations correctes, Active | PASS |
| Date de début des programmes | Antérieure aux inscriptions | Programmes au 2026-09-01, mais 6 inscriptions One-to-One commencent avant | WARNING |
| **Personnes** | | | |
| 8 champs Account | Types prévus | Conformes ; `Source_Person_ID__c` Unique et External ID | PASS |
| 14 Person Accounts | `IsPersonAccount`, `PersonContactId` | 14 sur 14, valeurs identiques à la source | PASS |
| Rôles | Cohérents | 10 Youth, 2 Guardian, 3 Mentor (Daniel compte dans deux rôles) | PASS |
| Daniel Okafor | 1 compte, Guardian et Mentor, Pending | Conforme (NG-P012) | PASS |
| Doublons techniques | Aucun | Aucun ; les homonymes de famille sont des données de démo Salesforce | PASS |
| Deux Sara Cohen | Distinctes | NG-P006 (Elm Rd) et NG-P007 (Birch St), téléphones et dates de naissance différents | PASS |
| Adresses des Sara Cohen | À vérifier | Vides. La source ne contient que « Elm Rd » et « Birch St » dans le nom du foyer : rien n'a été complété | WARNING |
| **Foyers** | | | |
| Nombre de foyers | 8 | **7** : Amrani Household absent | WARNING |
| Party Relationship Group | Type Household, Active | Conforme pour les 7 | PASS |
| Record type des comptes foyer | `Household` (comme les données de démo) | `Org_Business_Account` pour les 7 | WARNING |
| Membres | Selon le mapping | 10 relations actives et correctes ; Yassine et Yasin sans foyer | PASS |
| Rôles du foyer Johnson | Child / Guardian | `Other` pour les trois, corrigé | CORRECTED |
| Rôles des autres foyers | Child / Guardian | Conformes | PASS |
| **Relations** | | | |
| Types Mentor–Mentee et Guardian–Child | Présents avec inverse | Présents, inverses liés | PASS |
| Sibling–Sibling | Présent | Présent, utilisé entre Jayden et Mia | PASS |
| Daniel – Grace | Guardian–Child | Présent et actif dans les deux sens | PASS |
| Keisha – Mia | Même état dans les deux sens | Keisha → Mia actif, **Mia → Keisha inactif** | WARNING |
| Redondance avec Mentor Match | Aucune | Aucune relation Mentor–Mentee créée | PASS |
| **Inscriptions** | | | |
| Program Enrollments | 7 + 3 | 7 One-to-One, 3 Study Hall, bons participants | PASS |
| Statuts | Mapping retenu | 8 In Progress, 1 Waitlisted (Grace), 1 Completed (Ruby) | PASS |
| **Mentor Match** | | | |
| Objet et 6 champs | Conformes | Conformes | PASS |
| Tab, layout, permissions | Présents | Présents ; accès en écriture : administrateur uniquement | PASS |
| 5 matchs | Mentors et jeunes corrects | Conformes ; NG-MM002 vise bien Sara Elm Rd (NG-P006) ; aucun doublon | PASS |
| Dates de début des matchs | Non fournies | Vides, conforme à la source | WARNING |
| **Benefit Assignments** | | | |
| BA-000000015 à 019 | 5, bien associés | Benefit, inscription, Parent Record, unité et participant corrects ; statut Enrolled ; aucun doublon | PASS |
| **Benefit Disbursement** | | | |
| Lookup Mentor Match | Présent et visible | Absent de l'organisation, créé | CORRECTED |
| Affichage du champ dans le formulaire New | Visible | Layout et droits vérifiés par requête ; écran non ouvert | NOT VERIFIED |
| Rencontres Northgate | Non confirmées | **1 existe** : BD-000000088 (Jayden, 28/10/2026, quantité 1, statut `Enrolled`, match vide) | WARNING |
| **Sécurité** | | | |
| Referral Source | Accès restreint | Parmi les profils, seul System Administrator y a accès. Deux permission sets système en lecture : `sfdc_slack` (assigné au seul utilisateur technique Platform Integration User) et `AncCrmIntegrationUser` (non assigné) | PASS |
| Background Check (statut et date) | Accès restreint | Lecture et modification ouvertes à une vingtaine de profils, dont Standard User et Community | WARNING |
| Birthdate | Accès restreint | Lisible par 24 profils, dont Standard User | WARNING |
| Partage Account / Contact | Restrictif pour des mineurs | Interne : Public Read/Write ; externe : Private | WARNING |
| Utilisateurs humains à licence standard | — | Un seul : l'administratrice. Aucun bénévole exposé aujourd'hui | PASS |

## 3. Corrections effectuées

### Correction 1 : lookup Mentor Match sur Benefit Disbursement

- **Problème** : le champ n'apparaissait pas dans le formulaire New Benefit Disbursement.
- **Cause** : le champ n'existait pas. La Tooling API ne listait que `Meal_Type__c`, et le Setup Audit Trail ne montre ni création ni suppression d'un tel champ. L'assistant de création n'a probablement pas été validé jusqu'au dernier **Save**.
- **Solution** :
  - création de `BenefitDisbursement.Mentor_Match__c` (lookup facultatif) ;
  - ajout au Benefit Disbursement Layout, sous Meal Type ;
  - lecture et modification accordées au seul profil System Administrator. Salesforce a ajouté automatiquement une lecture au permission set système `sfdc_slack`.
- **Fichiers** :
  - `force-app/main/default/objects/BenefitDisbursement/fields/Mentor_Match__c.field-meta.xml`
  - `force-app/main/default/layouts/BenefitDisbursement-Benefit Disbursement Layout.layout-meta.xml`
  - `manifest/fix-disbursement-mentor-match.xml`
- **Vérification** : simulation puis déploiement réussis (`0AfQH00000QYdZS0A1`) ; le champ répond en SOQL ; le layout est bien celui du profil administrateur.
- **État initial** : `docs/audit-backup/BenefitDisbursement-Layout.before.xml`

### Correction 2 : rôles du foyer Johnson

- **Problème** : Jayden, Mia et Keisha avaient le rôle `Other`.
- **Cause** : le foyer a été créé le 6 décembre à 19:29 UTC, et les valeurs Child, Guardian et Household Member ajoutées à 19:35.
- **Solution** : Jayden et Mia → `Child`, Keisha → `Guardian`, d'après la colonne Role de la source. Ce rôle décrit la place dans le foyer. Il ne confirme pas la responsabilité juridique de Keisha.
- **Fichiers modifiés** : aucun, la correction porte sur trois enregistrements.
- **Vérification** : nouvelle requête, 3 sur 3 conformes.
- **État initial** : `docs/audit-backup/johnson_household_roles.before.csv`

## 4. Anomalies métier (données sources, non modifiées)

| Anomalie | Constat dans Salesforce |
|---|---|
| Gloria dépasse la limite de 2 matchs | 3 matchs actifs. La limite de 2 ou 3 reste à décider par le board et l'assureur |
| Background Check de Gloria ancien | Cleared le 2024-03-02, soit plus de deux ans |
| Andre a 18 ans | Inscription et match toujours actifs |
| Lucas et Mark ne se voient plus | NG-MM005 toujours Active, comme dans la source |
| Daniel est candidat mentor | Background Check Pending, mais `Mentor_Status__c` = Active |
| Daniel est le père de Grace | Aucun match entre eux |
| Grace attend un mentor | Waitlisted, aucun match |
| Mia sans inscription | Aucune inscription, conforme à la source |
| Yassine et Yasin | Même téléphone et même date de naissance ; conservés séparément |
| Walk-ins anonymes | 2 lignes sources non importées, faute d'identité et de date |
| Ruby « Closed » | Traduit par Completed, à confirmer |

**À retenir pour le Flow de matching :** `Mentor_Status__c = Active` ne suffit pas à rendre un mentor éligible. Il faut aussi vérifier le statut **et** la date du Background Check, sinon Daniel et Gloria seraient proposés.

## 5. Erreurs techniques et écarts de configuration

| Écart | Statut |
|---|---|
| Lookup Mentor Match absent | Corrigé |
| Rôles du foyer Johnson | Corrigé |
| Lien Mia → Keisha inactif | Ouvert, décision 3 |
| BD-000000088 sans match | Ouvert, décision 2 |
| Record type des foyers | Ouvert, décision 5 |
| Programmes commençant après certaines inscriptions | Ouvert, décision 6 |
| Nom « Cohen Household — Birch St » avec un tiret long, « Elm Rd » avec un tiret court | Cosmétique, laissé tel quel. Ne pas rechercher les foyers par nom dans le code |

## 6. Dictionnaire technique vérifié

### Account (Person Account)

| Champ | Type | Remarque |
|---|---|---|
| `PersonContactId` | Lookup(Contact) | Sert à retrouver les inscriptions |
| `PersonBirthdate` | Date | Sensible |
| `Source_Person_ID__c` | Text(50) | Unique, External ID |
| `Is_Youth__c`, `Is_Guardian__c`, `Is_Mentor__c` | Checkbox | |
| `Mentor_Status__c` | Picklist | Active, Inactive |
| `Background_Check_Status__c` | Picklist | Pending, Cleared, Failed |
| `Background_Check_Cleared_Date__c` | Date | |
| `Referral_Source__c` | Text(100) | Très sensible : ne pas exposer dans le LWC |

### Mentor_Match__c

| Champ | Type | Relation SOQL |
|---|---|---|
| `Account__c` (Mentor) | Lookup(Account) | `Account__r` ; depuis Account : `Mentor_Matches__r` |
| `youth__c` (Youth) | Lookup(Account) | `youth__r` ; depuis Account : `Mentor_Matches1__r` |
| `status__c` | Picklist | Active, Ended |
| `Start_Date__c`, `End_Date__c` | Date | |
| `Source_Match_ID__c` | Text(20) | Unique, External ID |
| — | — | Rencontres du match : `Benefit_Disbursements__r` |

### ProgramEnrollment

| Champ | Remarque |
|---|---|
| `ContactId` | Renseigné pour Northgate ; `AccountId` est vide. Salesforce refuse les deux à la fois |
| `ProgramId` | Obligatoire, non modifiable |
| `Status` | Applied, Denied, Waitlisted, In Progress, Completed, Withdrawn |
| `IsActive`, `StartDate`, `EndDate` | |
| `Source_Enrollment_ID__c` | Text(50), Unique, External ID |
| `Source_Status__c` | Text(50) |

### BenefitAssignment

| Champ | Remarque |
|---|---|
| `EnrolleeId` | Account ou Contact ; ici un **Contact** |
| `BenefitId`, `ParentRecordId` | Obligatoires ; le parent est ici l'inscription |
| `ProgramEnrollmentId`, `UnitOfMeasureId` | Renseignés |
| `Status` | Enrolled, Active, Waitlisted, Completed, Withdrawn |

### BenefitDisbursement (rencontre)

| Champ | Remarque |
|---|---|
| `BenefitAssignmentId` | Obligatoire, non modifiable après création |
| `ActualCompletionDate` | **DateTime** obligatoire : date de la rencontre |
| `Mentor_Match__c` | Lookup(Mentor Match), relation `Mentor_Match__r` |
| `RecipientId` | Account ou Contact ; un **Account** sur BD-000000088 |
| `DisbursementStatus` | Enrolled, Completed, Excused, Absent |
| `DisbursedQuantity`, `UnitOfMeasureId`, `ProgramEnrollmentId`, `Description` | `Description` peut recevoir une note |

### Autres objets

| Objet | Champs utiles |
|---|---|
| `Program` | `Name`, `Status`, `StartDate` |
| `Benefit` | `ProgramId`, `BenefitTypeId`, `UnitId` |
| `BenefitType`, `UnitOfMeasure` | `Name` |
| `PartyRelationshipGroup` | `AccountId`, `Type`, `Status` |
| `AccountContactRelation` | `AccountId`, `ContactId`, `Roles` (multi-picklist) |
| `ContactContactRelation` | `ContactId`, `RelatedContactId`, `PartyRoleRelationId`, `IsActive` |
| `PartyRoleRelation` | `RoleName`, `RelatedRoleName` |

### Chemin d'un match vers son Benefit Assignment

`Mentor_Match__c.youth__c` → `Account.PersonContactId` → `BenefitAssignment.EnrolleeId`, filtré sur le Benefit « Individual Mentoring Session ».

## 7. Inventaire des métadonnées locales

Dans `force-app/main/default` :

| Type | Contenu |
|---|---|
| Objet | `Mentor_Match__c` (6 champs, list view All) |
| Champs Account | 8 |
| Champs ProgramEnrollment | 2 |
| Champ BenefitDisbursement | `Mentor_Match__c` |
| Tab | `Mentor_Match__c` |
| Layouts | Mentor Match, Benefit Disbursement, Benefit Assignment, Program Enrollment, Person Account (2) |

- `manifest/northgate-audit.xml` permet de refaire la récupération, sauf pour le champ ajouté, couvert par `manifest/fix-disbursement-mentor-match.xml`.
- Aucun permission set propre à Northgate n'existe dans l'organisation.
- Les droits sur les champs ne sont pas dans le code source : un déploiement dans une autre organisation demandera de les accorder.
- Les programmes, benefits et personnes sont des **données**, pas des métadonnées. Ils ne sont pas dans le projet.
- Le projet n'est pas encore un dépôt Git. Ne pas y ajouter les CSV sources, qui contiennent des données de mineurs. Ce rapport cite aussi des noms : à anonymiser avant toute publication.

## 8. Blocages et décisions nécessaires

| # | Question | Pourquoi ce n'est pas corrigé | Recommandation |
|---|---|---|---|
| 1 | Créer le foyer Amrani ? | Création de données, et doublon possible non confirmé | Le créer avec Yassine et Yasin en `Household Member`, sans lien familial entre eux : la source les place dans le même foyer |
| 2 | Que faire de BD-000000088 ? | **Réglé le 7 décembre 2026** : rencontre de démo, reliée à MM-0004 | Voir `docs/DEMO_DATA.md` |
| 3 | Activer ou désactiver Keisha – Mia ? | Responsabilité juridique non confirmée. Les liens Keisha–Jayden et Keisha–Mia existent déjà, alors que le fichier de migration prévoyait de confirmer avant de les créer | Confirmer avec Northgate, puis mettre les deux sens dans le même état |
| 4 | Comment protéger Background Check et Birthdate vis-à-vis de l'accueil ? | **Réglé le 7 décembre 2026** : profil et permission set dédiés, profils existants inchangés | Voir `docs/SECURITY_GUIDE.md`. Connexion réelle à tester quand une licence sera disponible |
| 5 | Passer les foyers au record type `Household` ? | Peut changer les pages et layouts affichés | Facultatif pour la démo ; tester d'abord sur un seul foyer |
| 6 | Avancer la date de début de One-to-One Mentoring ? | Date réelle inconnue | Demander la date à Northgate ; la plus ancienne inscription est du 2024-09-20 |

**Vérification manuelle (1 minute)** : ouvrir un Benefit Assignment, cliquer sur New Benefit Disbursement et confirmer que **Mentor Match** apparaît sous Meal Type. Recharger la page si nécessaire.
