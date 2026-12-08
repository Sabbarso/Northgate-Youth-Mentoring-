# Guide du Flow « Mentor Match Validation »

| | |
|---|---|
| **API Name** | `Mentor_Match_Validation` |
| **Type** | Record-Triggered Flow, Before Save (Fast Field Updates) |
| **Objet** | `Mentor_Match__c` |
| **Statut** | Actif, version 1 (7 décembre 2026) |

## 1. Objectif métier

Northgate confie des mineurs à des bénévoles. Le Flow refuse un match **actif** dans quatre cas :

1. La personne choisie n'est pas un mentor actif.
2. Son Background Check n'est pas Cleared, ou date de plus de deux ans.
3. Ce mentor et ce jeune ont déjà un match actif ensemble.
4. Le mentor a déjà deux matchs actifs.

**En une phrase, pour l'entretien :** « Avant d'enregistrer un match actif, le Flow vérifie le mentor, son contrôle d'antécédents, les doublons et la limite de deux jeunes. Si une règle n'est pas respectée, il bloque et explique pourquoi. »

## 2. Fonctionnement

```mermaid
flowchart TD
    A[Match créé ou modifié] --> B{Actif, et nouveau ou<br/>statut, mentor ou jeune modifié ?}
    B -- Non --> Z[Enregistrement sans contrôle]
    B -- Oui --> C[Get Mentor]
    C --> D{Is Active Mentor?}
    D -- Non --> E1[Erreur : pas un mentor actif]
    D -- Oui --> F{Is Background Check Valid?}
    F -- Non --> E2[Erreur : contrôle invalide ou expiré]
    F -- Oui --> G[Get Duplicate Match]
    G --> H{Is Duplicate?}
    H -- Oui --> E3[Erreur : doublon]
    H -- Non --> I[Get Other Active Matches]
    I --> J[Count Active Matches]
    J --> K{Is Limit Reached?}
    K -- Oui --> E4[Erreur : déjà deux matchs]
    K -- Non --> S[Match enregistré]
```

Pour voir le diagramme dans VS Code, utiliser une extension Mermaid ; GitHub l'affiche directement.

## 3. Chaque élément expliqué

| Élément | Type | Rôle |
|---|---|---|
| **Start** | Déclencheur | Lance le Flow si le match est Active **et** qu'il est nouveau, ou que son statut, son mentor ou son jeune a changé |
| **Get Mentor** | Get Records | Lit le compte choisi dans le champ Mentor (`Account__c`) |
| **Is Active Mentor?** | Decision | `Is_Mentor__c` coché et `Mentor_Status__c` = Active |
| **Is Background Check Valid?** | Decision | Statut Cleared et date de moins de deux ans. Une date vide est refusée |
| **Get Duplicate Match** | Get Records | Cherche un autre match actif avec le même mentor et le même jeune |
| **Is Duplicate?** | Decision | Si un match est trouvé, c'est un doublon |
| **Get Other Active Matches** | Get Records | Liste les autres matchs actifs du mentor |
| **Count Active Matches** | Assignment | Compte cette liste dans `varActiveMatchCount` |
| **Is Limit Reached?** | Decision | À partir de 2 autres matchs, celui-ci serait le troisième |
| **Error: …** (4 éléments) | Custom Error | Bloque l'enregistrement et affiche le message sous le champ Mentor |

La formule `forOldestValidDate` calcule « aujourd'hui moins 24 mois ». Une date de contrôle plus ancienne est expirée.

### Trois détails à savoir expliquer

- **Pourquoi la clôture n'est jamais bloquée.** Un match clôturé a le statut Ended. Le Start n'accepte que le statut Active : le Flow ne se lance donc pas.
- **Pourquoi les anciens matchs de Gloria restent modifiables.** Changer une date ne touche ni le statut, ni le mentor, ni le jeune. Le Flow ne se lance pas.
- **Pourquoi `Id ≠ $Record.Id`.** Lors d'une modification, le match existe déjà dans la base. Sans ce filtre, il serait compté avec les autres.

Le doublon est vérifié **avant** la limite : avec un mentor déjà complet, le message reste ainsi précis.

## 4. Pourquoi un Flow plutôt qu'un Apex Trigger ?

| Flow | Apex Trigger |
|---|---|
| Visible et modifiable par un administrateur | Demande un développeur |
| Suffisant pour quatre règles simples | Utile pour une logique complexe ou de gros volumes |
| Messages d'erreur intégrés (Custom Error) | Même résultat avec `addError()` |

Une *Validation Rule* ne suffirait pas : elle ne peut pas compter les autres matchs du mentor.

Le type **Before Save** convient, car le Flow contrôle le match avant son enregistrement et ne modifie aucun autre objet.

## 5. Résultats des tests

### Tests automatiques : 7 sur 7 réussis, 12 éléments du Flow sur 12 parcourus

Classe `MentorMatchValidationTest`. Ses données fictives sont supprimées automatiquement par Salesforce.

| Test | Résultat attendu et obtenu |
|---|---|
| Deux matchs valides | Acceptés |
| Troisième match actif | Refusé |
| Doublon mentor–jeune | Refusé |
| Non-mentor, mentor inactif, mentor vide | Refusés |
| Contrôle Pending, sans date, ou de plus de deux ans | Refusés |
| Contrôle expiré après la création | Modification et clôture acceptées, réouverture refusée |
| Changement de jeune sur un match existant | Accepté : le match ne se compte pas lui-même |

### Vérification sur les vraies données, puis annulation

| Essai | Résultat |
|---|---|
| Mark + Grace | Refusé : déjà deux matchs actifs |
| Mark + Jayden | Refusé : doublon |
| Daniel + Grace | Refusé : contrôle Pending |
| Keisha + Grace | Refusé : pas un mentor |
| Modifier puis clôturer les 5 matchs historiques | Accepté |
| Mark + Grace après ces clôtures | Accepté |

Après annulation, les cinq matchs sont toujours Active, avec leur date de modification d'origine. Aucun match de test n'est resté.

### Relancer les tests

```bash
sf apex run test -n MentorMatchValidationTest -r human -w 10
sf apex run -f scripts/apex/checkMentorMatchFlow.apex
```

## 6. Limites

- **Aucun mentor n'est disponible aujourd'hui.** Gloria a un contrôle expiré et trois matchs, Mark a deux matchs, Daniel est Pending. Grace ne peut donc pas encore recevoir de mentor.
- **Lien de parenté non vérifié.** Daniel est bloqué parce que son contrôle est Pending, **pas** parce qu'il est le père de Grace. Une fois son contrôle validé, le Flow accepterait ce match. C'est la première amélioration à prévoir.
- **Imports en masse.** Des matchs créés dans le même lot ne se voient pas entre eux. Un import de trois matchs pour un même mentor pourrait passer.
- **Réimport dans une autre organisation.** Les matchs de Gloria y seraient refusés. Il faudrait les importer avant d'activer le Flow.
- **Jeune non contrôlé.** Le Flow ne vérifie ni son âge, ni son inscription, ni que le champ Youth est rempli.
- **Pas de surveillance continue.** Si un contrôle expire, les matchs existants restent actifs.
- **Limite fixe de deux.** Northgate doit encore décider si les mentors seniors peuvent en avoir trois. Il suffira de modifier **Is Limit Reached?**.

## 7. Voir le Flow dans Flow Builder

1. Dans Salesforce, cliquer sur la roue dentée, puis **Setup**.
2. Dans Quick Find, taper `Flows` et ouvrir **Flows**.
3. Cliquer sur **Mentor Match Validation**.
4. Cliquer sur un élément pour lire ses conditions. Les descriptions sont remplies.

Ou, depuis le terminal : `sf org open -p /lightning/setup/Flows/home`

**Pour la démo :** onglet **Mentor Matches** → **New** → Mentor : Mark Feldman, Youth : Grace Okafor, Status : Active → **Save**. Le message « This mentor already has two active matches. » s'affiche et rien n'est enregistré.

## 8. Fichiers

- `force-app/main/default/flows/Mentor_Match_Validation.flow-meta.xml`
- `force-app/main/default/classes/MentorMatchValidationTest.cls`
- `scripts/apex/checkMentorMatchFlow.apex`
- `manifest/mentor-match-flow.xml`, pour redéployer :

```bash
sf project deploy start -x manifest/mentor-match-flow.xml -l RunSpecifiedTests -t MentorMatchValidationTest
```
