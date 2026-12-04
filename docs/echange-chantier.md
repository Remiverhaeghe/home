# Échange des dépenses de chantier avec Atelier

Home suit les dépenses par pièce, Atelier suit le chantier. Pour ne pas saisir deux fois, les deux applis s'échangent un fichier JSON, `home-chantier.json` côté Home. Rien ne passe par Internet : l'export s'enregistre, l'import ouvre un fichier choisi.

## Format `chantier-depenses`, version 1

```json
{
  "format": "chantier-depenses",
  "version": 1,
  "source": "home",
  "exportedAt": "2026-11-29T21:00:00.000",
  "plannedByRoom": {"Salon": 700},
  "expenses": [
    {"id": "home:1", "date": "2026-11-20", "room": "Salon", "label": "Parquet", "amount": 600, "kind": "materials"}
  ]
}
```

- `source` : `home` ou `atelier`.
- `plannedByRoom` : budget prévu par pièce, écrit par Home seulement. Atelier écrit à la place `planned`, un total, que Home ignore.
- `expenses` : `id` stable et non vide, `date` au format `AAAA-MM-JJ`, `label` non vide, `amount` numérique supérieur à zéro. `room` et `kind` sont facultatifs (`materials`, `labour`, `other`).

## Courses par pièce (Atelier vers Home)

Le fichier d'Atelier peut porter `shopping`, la liste de courses de chaque pièce :

```json
"shopping": [
  {"room": "Salon", "lines": [
    {"id": "atelier:Salon:parquetPacks", "label": "Paquets de parquet", "quantity": 7, "unitPrice": 30.5}
  ]}
]
```

- `id` : `atelier:<pièce>:<article>`, le même à chaque envoi. Home met la ligne à jour (quantité, prix) au lieu de la doubler et garde son état « acheté ».
- `unitPrice` n'est présent que si le prix est saisi dans Atelier : Home n'en invente aucun et signale « des prix manquent » dans le reste à acheter.
- Une ligne qui n'est plus dans le fichier disparaît de Home, sauf si elle est déjà cochée.
- Sans clé `shopping`, la liste de Home ne change pas. Home n'écrit jamais `shopping`.
- Une pièce s'affiche sur sa fiche quand son nom dans Atelier est le même que dans Home.
- La liste est rangée dans `courses-chantier.json`, hors de la sauvegarde JSON.

## Chauffage du mois (Home vers Atelier)

Quand l'heure de marche des clims et leur coût sont réglés dans Home (puissance de chaque clim et prix du kWh), l'export ajoute le chauffage du dernier mois entier comme une dépense ordinaire :

```json
{"id": "home:chauffage:2026-10", "date": "2026-10-31", "room": "Chauffage", "label": "Chauffage octobre 2026 (estimation, 6 h de marche)", "amount": 1.1, "kind": "other"}
```

- C'est une estimation (heures de marche relevées × puissance × prix), pas une facture : le libellé le dit.
- L'identifiant est celui du mois : réexporter ne double pas, et Atelier ne reprend pas deux fois le même mois.
- Sans heures de marche, sans puissance d'une clim qui a tourné ou sans prix du kWh, la dépense n'est pas écrite : aucun coût n'est inventé.
- Atelier n'a rien à changer : il la reprend comme les autres dépenses (« Chauffage : Chauffage octobre 2026… »).

## Règles

- Une dépense se reconnaît à son `id` : reprendre deux fois le même fichier n'ajoute rien.
- Les `id` de Home commencent par `home:`. Home préfixe par `atelier:` ceux qu'il reçoit d'Atelier, et Atelier garde `home:` sur ce qu'il reçoit de Home.
- Chaque côté n'exporte que ce qu'il a saisi : une dépense reprise de l'autre côté n'est pas renvoyée, ce qui évite les allers-retours.
- Une dépense d'Atelier sans pièce arrive dans Home sous la pièce « Atelier ». Atelier reprend celles de Home avec le libellé « pièce : libellé ».
- Le budget prévu d'une pièce déjà réglée dans Home n'est jamais remplacé.
- Une ligne invalide est ignorée seule ; un fichier d'un autre format ou d'une autre version est refusé en entier.

## Où dans Home

Écran des pièces, section « Chantier avec Atelier » : Exporter, Importer. Les courses reprises apparaissent sur la fiche de chaque pièce, sous les dépenses.
