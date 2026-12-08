# Guide de sécurité : bénévoles de l'accueil

**En une phrase, pour l'entretien :** « Je n'ai pas caché les données sensibles dans l'écran : le bénévole n'a pas le droit de les lire, donc Salesforce ne les envoie jamais à son navigateur. »

Le besoin vient de Denise : des bénévoles de 16 ans peuvent voir l'écran d'accueil. Ils ne doivent lire ni date de naissance, ni source de référencement, ni décision judiciaire, ni Background Check.

**État au 7 décembre 2026 :** la configuration est déployée et testée avec un utilisateur **simulé**. Aucun vrai compte bénévole n'existe, faute de licence disponible.

## 1. Ce qui a été configuré

| Élément | Nom | Rôle |
|---|---|---|
| Profil | Northgate Front Desk | Base du compte. Ne donne aucun droit sur les données Northgate |
| Permission Set | `Northgate_Front_Desk` | Ajoute uniquement les lectures nécessaires |
| Groupe public | `Northgate_Front_Desk` | Désigne qui profite du partage |
| 3 règles de partage | `Front_Desk_Read_…` | Ouvrent en lecture Program, ProgramEnrollment et BenefitAssignment |

Aucun profil existant n'a été modifié.

## 2. Les quatre couches, expliquées simplement

Imagine un immeuble :

| Couche | Image | Question | Pour l'accueil |
|---|---|---|---|
| Object-Level Security | La porte de l'étage | Quels types de données ? | Lecture seule sur 10 objets |
| Field-Level Security | Les tiroirs fermés à clé | Quels champs ? | 19 champs utiles, aucun sensible |
| Sharing | Les bureaux ouverts | Quels enregistrements ? | Voir section 5 |
| Accès Apex | L'interphone | Quel code peut-il appeler ? | Seulement `YouthSummaryController` parmi nos classes |

S'ajoutent deux protections dans le code : `with sharing` et `WITH USER_MODE`.

### Pourquoi un nouveau profil était nécessaire

Un Permission Set **ajoute** des droits. Il ne peut pas en retirer.

Or un profil neuf copie les droits du profil Salesforce le plus restreint, *Minimum Access - Salesforce*. Vérification faite, celui-ci donne déjà accès aux champs Background Check. Le nouveau profil a donc été nettoyé : 77 droits sur des champs sont explicitement refusés.

### Pourquoi ne pas utiliser les permission sets de Salesforce

*AdvancedProgramManagement* et *BenefitManagementPermissionSetLicense* permettent aussi de **créer, modifier et supprimer** des personnes et des inscriptions. Le nôtre reprend seulement les deux droits d'entrée indispensables (`BenefitManagementAccess` et `GroupMembershipPsl`), avec des objets en lecture seule.

## 3. Ce que voit chaque utilisateur

Mesuré dans l'organisation, avec des utilisateurs simulés :

| Donnée | Administratrice | Bénévole | Standard User |
|---|---|---|---|
| Youth Summary | Oui | **Oui, identique** | Non mesuré |
| Birthdate | Oui | **Non** | Oui |
| Referral Source (dont information judiciaire) | Oui | **Non** | Non |
| Background Check (statut et date) | Oui | **Non** | Oui |
| Mentor Status | Oui | Non | Oui |
| Adresse postale (Person Account) | Oui | Non | Oui |
| Nom, téléphone, e-mail | Oui | Oui | Oui |

**À retenir :** ne jamais donner le profil *Standard User* à un bénévole.

## 4. Résultats des tests

**18 tests réussis sur 18** : 3 pour la sécurité, 8 pour Youth Summary, 7 pour le Flow. Le contrôleur est couvert à 100 %.

| Test de sécurité | Ce qu'il prouve |
|---|---|
| `sensitiveFieldsAreRefused` | Les 4 champs sont refusés en lecture **et** en filtre. Les détours par Contact et Mentor Match aussi |
| `accessIsReadOnly` | Aucune création, modification ni suppression sur 6 objets clés |
| `volunteerCanOpenYouthSummary` | Le résumé fonctionne, avec le foyer, l'inscription et la présence partagés |

Pourquoi tester le filtre ? Sans cette protection, on pourrait deviner une valeur avec `WHERE Referral_Source__c = '…'` sans jamais l'afficher.

**Comparaison sur les vraies données :** pour Jayden, Mia, Yassine et Grace, le bénévole simulé et l'administratrice reçoivent exactement le même résumé.

**Contrôles finaux :** les règles du Flow répondent comme prévu, les scripts de démo ne créent aucun doublon, et les cinq matchs historiques sont inchangés.

### Ce qui n'a PAS été testé

| Test | Raison |
|---|---|
| Connexion réelle d'un bénévole | Une seule licence Salesforce, déjà utilisée |
| Affichage de la page Program Management pour un bénévole | Même raison. Certains composants standards de la page pourraient afficher une erreur |
| Recherche, rapports et API avec un vrai compte | Même raison. Ces accès appliquent les mêmes droits sur les champs |
| Profils de Luis, Priya, Tom et Denise | Ils n'existent pas dans l'organisation |

## 5. Limites

- **Lecture seule.** Les bénévoles ne peuvent pas enregistrer les présences. Si Northgate veut leur confier le pointage du samedi, il faudra ajouter ce droit.
- **Toutes les fiches sont visibles.** Le partage interne des Accounts est Public Read/Write. Un bénévole peut donc ouvrir n'importe quelle personne, avec son téléphone et son e-mail, mais sans la modifier. Le passer en Private protégerait mieux, mais toucherait toute l'organisation.
- **Tous les programmes sont partagés.** Les règles couvrent toutes les inscriptions de l'organisation, y compris les données d'exemple Salesforce.
- **Texte libre, activités et fichiers.** Salesforce ne permet pas de retirer l'accès aux activités avec cette licence. Un bénévole pourrait lire une tâche, un fichier ou un message Chatter attaché à une fiche. **Ne jamais y écrire d'information judiciaire ou de restriction de récupération.**
- **Coordonnées des guardians.** Elles sont visibles dans le résumé. À faire confirmer par Denise pour des bénévoles mineurs.
- **Nouveaux champs.** À la création d'un champ sensible, vérifier que le profil Northgate Front Desk n'est pas coché.

## 6. Créer un vrai bénévole, quand une licence sera disponible

1. **Setup → Users → New User** : licence Salesforce, profil **Northgate Front Desk**.
2. Sur sa fiche, **Permission Set License Assignments** : ajouter *Program and Benefit Management* et *Group Membership*.
3. **Permission Set Assignments** : ajouter **Northgate Front Desk**, et rien d'autre.
4. **Setup → Public Groups → Northgate Front Desk** : ajouter l'utilisateur.
5. Se connecter avec ce compte, ouvrir la fiche de Jayden et vérifier que l'onglet Details ne montre aucun champ sensible.

Un compte par personne, jamais partagé, et à désactiver au départ du bénévole.

## 7. Matrice de validation du SOW

**Source :** le texte original du SOW n'est pas dans les fichiers disponibles. Cette matrice s'appuie sur les clauses citées dans le manuel de formation et dans `Northgate_Bilan_Avancement.pdf`. À relire avec le SOW original.

| Item | Exigence | Résultat | Statut |
|---|---|---|---|
| 1 | Programmes, services et inscriptions | 2 programmes, 2 benefits, 10 inscriptions | Validé |
| 1 | Séances et présences Study Hall | Calendriers, sessions et présences de démo en place | Validé |
| 1 | Prise de présence par l'écran standard | Présences créées par script, écran standard non testé | À tester |
| 1 | Rencontres de mentorat | 6 rencontres reliées à leur match | Validé |
| 2 | Refuser un mentor non Cleared | Flow actif | Validé |
| 2 | Refuser un troisième match actif | Flow actif | Validé |
| 2 | Refuser un doublon | Flow actif | Validé |
| 2 | Expiration du contrôle après deux ans | Ajoutée au Flow, **au-delà du SOW cité** | À valider par le client |
| 2c | Pas de suggestion automatique de mentor | Non développée | Respecté |
| 3 | Foyer, guardians, inscriptions, mentor, rencontres | Affichés | Validé |
| 3 | Alerte après trois semaines | Affichée à partir de 21 jours | Validé |
| 3 | Dernière présence et total de la période | Affichés ; dates des périodes à confirmer | Validé, avec hypothèse |
| 3 | Distinguer les deux Sara sans date de naissance | La rue figure dans le nom du foyer | Validé |
| 3c | Lecture seule | Aucune modification possible depuis le composant | Respecté |
| 3d | Pas de mobile ni de portail | Non développés | Respecté |
| 4 | Migration des personnes, inscriptions et matchs | 14, 10 et 5, conformes à la source | Validé |
| 4 | Migration des foyers | 7 sur 8 : Amrani manque | Partiel |
| 4 | Pas de dédoublonnage | Yassine et Yasin conservés séparément | Respecté |
| Kickoff | Rien de sensible pour les bénévoles | Testé avec un utilisateur simulé | Validé, connexion réelle à faire |

**Le point sur l'expiration est un bon sujet d'entretien :** « Le SOW demandait seulement le statut Cleared. Avec cette règle, Gloria passerait alors que son contrôle a plus de deux ans. J'ai ajouté l'expiration et je le signale, car c'est au client de valider ce changement. » Pour revenir à la règle du SOW, il suffit de retirer la condition de date dans **Is Background Check Valid?**.

## 8. Fichiers et commandes

- `profiles/Northgate Front Desk.profile-meta.xml`
- `permissionsets/Northgate_Front_Desk.permissionset-meta.xml`
- `groups/Northgate_Front_Desk.group-meta.xml`
- `sharingRules/` : Program, ProgramEnrollment, BenefitAssignment
- `classes/FrontDeskAccessTest.cls`

```bash
# Déployer
sf project deploy start -x manifest/front-desk-security.xml -l RunSpecifiedTests -t FrontDeskAccessTest

# Relancer tous les tests Northgate
sf apex run test -n FrontDeskAccessTest -n YouthSummaryControllerTest -n MentorMatchValidationTest -c -r human -w 10
```

**Ne pas récupérer le profil avec `retrieve` :** Salesforce pourrait omettre les droits refusés et le fichier local perdrait sa protection. Le fichier local est la référence.
