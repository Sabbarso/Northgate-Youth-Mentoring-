# Données de démonstration Northgate

Trois scripts Apex créent les rencontres de mentorat et les présences au Study Hall. **Toutes ces rencontres et présences sont fictives** : leur champ Description commence par `[DEMO]`.

## 1. Exécuter les scripts

Depuis le dossier du projet :

```bash
sf apex run -f scripts/apex/seedMentoringMeetings.apex
sf apex run -f scripts/apex/seedStudyHallAttendance.apex
sf apex run -f scripts/apex/seedStudyHallFall2026.apex
```

Respecter cet ordre : le troisième script réutilise les Benefit Assignments créés par le deuxième.

Chercher la ligne `RESULTAT` dans le journal. Les scripts peuvent être relancés sans créer de doublon.

Pour vérifier les données :

```bash
sf data query -f scripts/soql/checkDemoData.soql
sf data query -f scripts/soql/checkAttendanceFall2026.soql --json
sf data query -f scripts/soql/checkAttendanceByQuarter.soql --json
```

## 2. Comment les données sont reliées

```text
Program Enrollment          le jeune est inscrit au programme
  └─ Benefit Assignment     il a droit à un service
       └─ Benefit Disbursement    il a reçu ce service à une date
            ├─ Mentor Match       pour une rencontre de mentorat
            └─ Benefit Session    pour une présence au Study Hall
```

Une rencontre et une présence sont donc le même objet standard, `BenefitDisbursement`. Aucun objet supplémentaire n'est nécessaire.

## 3. Résultats

### Rencontres de mentorat

| Enregistrement | Jeune | Mentor | Date | Action |
|---|---|---|---|---|
| BD-000000088 | Jayden | Mark | 28/11/2026 | **Réutilisé** |
| BD-000000089 | Jayden | Mark | 05/12/2026 | Créé |
| BD-000000090 | Yassine | Gloria | 07/11/2026 | Créé |
| BD-000000091 | Sara (Elm Rd) | Gloria | 28/11/2026 | Créé |
| BD-000000092 | Andre | Gloria | 14/11/2026 | Créé |
| BD-000000093 | Lucas | Mark | 17/10/2026 | Créé |

BD-000000088 était daté du 28/10/2026, en statut Enrolled et sans match. Il est maintenant daté du 28/11/2026, en statut Completed et relié à MM-0004.

### Saturday Study Hall : Spring 2027

Trois Benefit Assignments « Homework Support » créés : BA-000000020 (Jayden), BA-000000021 (Yasin) et BA-000000022 (Sara, Birch St). Neuf présences ou absences créées, BD-000000094 à BD-000000102 :

| Jeune | Présences | Absences | Janv.–mars | Avril–juin | Dernière présence |
|---|---|---|---|---|---|
| Jayden | 09/01, 16/01, 23/01, 10/04 | — | 3 | 1 | 10/04/2027 |
| Yasin | 09/01, 23/01 | 30/01 (Absent) | 2 | 0 | 23/01/2027 |
| Sara (Birch St) | 16/01 | 23/01 (Excused) | 1 | 0 | 16/01/2027 |

Yasin et Sara ont une absence **après** leur dernière présence. C'est voulu : un code qui oublie de filtrer sur `Completed` donnera une mauvaise date.

### Saturday Study Hall : Fall 2026 (calendrier fictif)

Calendrier `[DEMO] Saturday Study Hall - Fall 2026`, avec cinq séances passées (15h–17h GMT, horaire fictif) : 19/09, 10/10, 14/11, 21/11 et 05/12. Neuf présences ou absences créées :

| Jeune | Présences | Absences | Total du term | Dernière présence |
|---|---|---|---|---|
| Jayden | 19/09, 10/10, 14/11, 21/11 | — | 4 | 21/11/2026 |
| Yasin | 10/10, 21/11 | 05/12 (Absent) | 2 | 21/11/2026 |
| Sara (Birch St) | 14/11 | 21/11 (Excused) | 1 | 14/11/2026 |

### Période retenue : le School Term

Les présences sont comptées par période scolaire, et non par trimestre civil. **Les dates ci-dessous sont des hypothèses à confirmer avec Northgate**, sauf le 9 janvier.

| Term | Début | Fin | Origine des dates |
|---|---|---|---|
| Fall 2026 | 12/09/2026 | 19/12/2026 | Début : date des inscriptions Study Hall. Fin : dernier samedi avant Noël, supposée |
| Spring 2027 | 09/01/2027 | 26/06/2027 | Début : donné par Denise au kickoff. Fin : dernière session du calendrier Salesforce |

Exemple : Jayden a 4 présences au Fall 2026. En trimestres civils, elles seraient coupées en 1 (juillet–septembre) et 3 (octobre–décembre).

## 4. Les blocs importants du code

Les scripts suivent les mêmes étapes.

1. **La liste.** Une petite classe (`Meeting` ou `Attendance`) décrit chaque ligne. Pour ajouter une rencontre, on ajoute une ligne avec une nouvelle clé.
2. **Les lectures.** Une seule requête par objet, puis les résultats sont rangés dans des `Map`. Une requête dans une boucle finirait par dépasser les limites de Salesforce : c'est le principe de la *bulkification*.
3. **Le contrôle des doublons.** Chaque enregistrement a une clé unique, par exemple `[DEMO] NG-MEET-002`. Si elle existe déjà, la ligne est ignorée.
4. **Les sécurités.** `System.assert` arrête le script si une donnée manque, ou si le match et l'inscription ne concernent pas le même jeune. Dans ce cas, rien n'est enregistré.
5. **L'enregistrement.** Un seul `insert` pour toute une liste.

## 5. Choix techniques

| Choix | Raison |
|---|---|
| Recherche par identifiant source (`NG-MM002`, `NG-E005`) | Il y a deux Sara Cohen : un nom ne suffit pas |
| Clé dans `Description` | Évite de créer un champ. **Ne pas modifier ce texte**, sinon un nouveau passage recréera la ligne |
| Statut `Completed` pour une rencontre ou une présence | La distingue de `Absent` et `Excused` |
| Rencontres à 15h GMT | Même jour au Maroc et à Cleveland |
| Présences à l'heure de début de session | L'heure de fin des sessions Spring 2027 (23:00) semble erronée |
| Aucune présence pour Mia | Elle n'a pas d'inscription dans la source |
| Aucun participant anonyme | La source ne donne ni identité ni date |

Les matchs, les inscriptions, les personnes et les sessions Spring 2027 n'ont pas été modifiés. Les anomalies connues sont conservées, par exemple les 3 matchs de Gloria et le match Lucas–Mark toujours Active.

## 6. Limites à connaître

- **Les présences Spring 2027 sont dans le futur.** Le LWC devra ignorer les dates après aujourd'hui, sinon la « dernière présence » de Jayden serait le 10/04/2027.
- **Les 25 sessions Spring 2027 durent 14 heures** : 09:00 à 23:00, heure de Casablanca. Il s'agit probablement de 11:00 PM saisi au lieu de 11:00 AM. Elles n'ont pas été modifiées : les horaires réels sont à confirmer.
- **Fuseau horaire.** L'organisation est réglée sur Casablanca. Pour Northgate, à Cleveland, ces sessions commencent à 04:00. À régler avant une vraie utilisation.
- **L'organisation d'essai expire le 6 janvier 2027.** Enregistrer la vidéo avant cette date.
- **Les compteurs standards sont vides** (`SessionsAttendedCount`, `AttendeesCount`). Le futur code devra compter les `BenefitDisbursement`.
- **Rapports au financeur** : exclure les lignes dont Description commence par `[DEMO]`.
