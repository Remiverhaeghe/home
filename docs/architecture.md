# Architecture

Home est une appli Flutter pour Android. Les règles sont en Dart pur, l'état et les fichiers sont séparés de l'affichage, et tout ce qui touche le réseau ou le Bluetooth passe par une interface que les tests remplacent par une fausse.

## Couches

| Dossier | Rôle | Dépend de |
|---|---|---|
| `lib/logic/` | Règles pures, sans Flutter : décodage des trames TP357, confort et moisissure, plan de chauffe, alertes, heures de marche, sauvegarde, format d'échange | rien d'autre que Dart |
| `lib/state/` | Un contrôleur par domaine (capteurs, clims, plan, poêle, relais, météo, maison, notes, apparence), `ChangeNotifier` | `logic`, `storage`, `net` |
| `lib/storage/` | Une paire par fichier de données : version en mémoire pour les tests, version fichier qui écrit un `.tmp` puis le renomme | `logic` |
| `lib/net/` | Climatisations, poêle, relais, météo : HTTP sur réseau privé, une classe de lien par appareil | `logic` |
| `lib/ble/` | Lien Bluetooth du TP357, derrière une interface | `logic` |
| `lib/background/` | Service de premier plan : relevé des capteurs, plan de chauffe, poêle, alertes ; `runners/` (tâches périodiques : archive, bilans, historique, plan, quotas) et `notify/` (alertes et actions de notification) | `logic`, `storage`, `net`, `ble` |
| `lib/ui/` | Écrans et sections, sans règle métier | `state`, `logic` |
| `lib/l10n/` | Tous les textes (`app_fr.arb`), aucun texte en dur dans un widget | |

## Données

Tout reste sur le téléphone, dans des fichiers JSON du dossier de l'appli. Les capteurs sont rangés dans le format d'échange lu aussi par Atelier (`docs/echange-climat.md`). La liste des fichiers qui entrent dans la sauvegarde est `backupFileNames` dans `lib/logic/backup.dart`.

Deux processus Dart écrivent : l'appli et le service d'arrière-plan. Ils ne se partagent pas la mémoire. Le service ajoute des lignes à `releves_en_attente.jsonl` que l'appli reprend, et les fichiers de données s'écrivent de façon atomique (un `.tmp` renommé).

## Fichiers partagés entre l'appli et le service

L'appli et le service d'arrière-plan sont deux processus : ils se parlent seulement par des fichiers du dossier de l'appli. Le code Kotlin (widget, tuile, raccourcis) y lit et y écrit aussi, sans moteur Dart.

| Fichier | Écrit par | Lu par | Contenu |
|---|---|---|---|
| `suivi.json` | appli | service | capteurs que le service doit relever |
| `releves_en_attente.jsonl` | service | appli | mesures prises appli fermée, rangées à l'ouverture |
| `appli_ouverte.txt` | appli | service | dernier signe de vie : le plan reste à l'appli pendant 7 minutes |
| `widget.json` | service | widgets Kotlin | pièces, mini-courbes et alertes affichées sur l'écran d'accueil |
| `widget_pieces.json` | appli | service | pièces choisies pour le widget |
| `commandes_natives.jsonl` | Kotlin, notification | service ou appli | demandes « absent » et « retour » (voir `lib/storage/native_inbox.dart`) |
| `vacances.json` | appli ou service | tuile Kotlin | absence en cours, lue pour l'état de la tuile |
| `sante-releves.json` | service | appli | réussite de chaque tour par capteur |
| `reglages-arriere-plan.json` | appli | service | réglages du relevé (résumés, bilans, historique planifié, heures silencieuses, rythme, mode, dossier d'échange), un par clé ; reprend au premier usage les anciens petits fichiers du même nom (`lib/storage/settings_group.dart`) |
| `journal-detail.txt` | les deux | appli | journal détaillé, filtrable |
| `home-releves-<id>.json`, `home-alertes-<id>.jsonl` | téléphone relais | autre téléphone | dossier d'échange synchronisé (voir `docs/decisions.md`) |

Les écritures de données passent par un `.tmp` renommé. Une demande native est prise par renommage (`.pris`) avant lecture : une demande déposée pendant la lecture attend le tour suivant.

## Tests

- `test/logic/` : règles, sans Flutter, couverture de 95 % au moins sur `lib/logic/` contrôlée par la CI.
- `test/state/` et `test/storage/` : contrôleurs avec les fausses liaisons et les fichiers dans un dossier temporaire.
- `test/ui/` : écrans avec les contrôleurs en mémoire.
- `test/captures/` : écrans sur une maison fictive, d'où viennent les captures du README (workflow `captures.yml`).

## Pour ajouter un appareil ou une règle

1. La règle ou le décodage va dans `lib/logic/`, avec ses tests.
2. Le lien réseau ou Bluetooth va dans `lib/net/` ou `lib/ble/`, derrière une interface, avec une fausse dans `test/support/`.
3. Le fichier de données reçoit sa paire de stockage, et son nom entre dans `backupFileNames` s'il doit être sauvegardé.
4. Les textes vont dans `lib/l10n/app_fr.arb`.

## Éviter les conflits entre lots

- Changelog : un fragment par lot dans `changelog.d/`, assemblé par `python3 tool/changelog.py` ; `CHANGELOG.md` n'est modifié qu'à l'assemblage.
- Textes : les nouvelles clés de `lib/l10n/app_fr.arb` se rangent près des clés du même écran, une clé par ligne.
- Écrans : une section ou un dialogue dans son propre fichier plutôt qu'une classe de plus dans un écran déjà long.
- Fusion : dans l'ordre d'ouverture des pull requests, de la plus ancienne à la plus récente.

