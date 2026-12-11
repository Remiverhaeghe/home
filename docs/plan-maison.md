# Plan de la maison

Vue d'ensemble de la maison : un plan par étage sur lequel on pose les capteurs, les clims, le poêle et les Velux, chacun à sa place réelle, avec son état en direct et ses propres réglages. Une pièce se commande aussi d'un coup.

## Exemple qui guide la conception

Un grand salon avec 4 clims, 1 poêle, 2 capteurs et 2 Velux, tous à des endroits différents. On doit pouvoir :

- voir chaque appareil à sa place dans la pièce, avec son état ;
- régler un appareil seul en le touchant sur le plan ;
- commander la pièce entière (éteindre les 4 clims, viser 20 °C, fermer les Velux) ;
- découper le salon en zones (coin canapé, coin repas) qui ont chacune leur clim et leur capteur.

## Choix

- Plan 2D par étage, vue isométrique en option (pas de moteur 3D : fluide sur le téléphone, précis pour poser les appareils).
- Pièces dessinées en rectangles avec leurs dimensions ; une pièce en L ou très grande se découpe en plusieurs rectangles (des zones).
- Longueurs en millimètres entiers, angles en degrés ; conversion seulement à l'affichage.
- Données sur le téléphone uniquement, dans `plan.json`, avec la sauvegarde et l'échange existants.
- Les appareils déjà connus de l'appli (capteurs, clims locales et Onecta, poêle, Velux) se posent sur le plan sans être recréés : le plan n'ajoute qu'une position et un lien.

## Modèle

- `Level` : un étage (numéro, nom).
- `Zone` : rectangle (x, y, largeur, hauteur) sur un étage, rattaché à une pièce.
- `Room` : nom, étage, une ou plusieurs zones. Les pièces actuelles (nom, étage, surface) deviennent des pièces du plan ; la surface se déduit des zones quand elles existent.
- `Placed` : un appareil posé : type (capteur, clim, poêle, Velux), lien vers sa source (nom du capteur, hôte ou clé Onecta de la clim, poêle, Velux), position (x, y) et zone.

- `PlanItem` : un élément dessiné pour mieux voir la pièce, sans lien avec un appareil : table rectangulaire ou ronde, chaise, canapé, lit, étagère, escalier, clim, poêle à pellets, porte, double porte, fenêtre, porte-fenêtre, baie vitrée, « Autre » (`lib/logic/plan_items.dart`, pose et réglage dans `plan_item_ops.dart`). Sa position est son centre, ramenée à la grille ; il se tourne par quarts de tour. Un meuble tombe dans une pièce ; une ouverture se colle au mur le plus proche (à moins de 25 cm) et en prend le sens. Les éléments suivent leur pièce quand on la déplace et partent avec elle quand on la supprime. Ils s'écrivent dans la clé `items` de `plan-maison.json`. La clim et le poêle dessinés ne remplacent pas les appareils pilotés : ceux-là se posent par la liste des appareils.

- `PlanBackdrop` : une image posée sous le plan pour y caler les pièces (étage, coin haut gauche, largeur en millimètres, rapport hauteur sur largeur, transparence), dans la clé `backdrop` de `plan-maison.json` ; les octets de l'image vivent à côté, dans `plan-fond.img` (`plan_backdrop.dart` et `plan_backdrop_ops.dart`).

La logique vit dans `lib/logic/` en Dart pur (aimantation, collisions, surfaces, regroupement par pièce), testée à 95 % au moins.

## Lots

| Lot | Contenu | Livrable |
|---|---|---|
| P0 | Modèle `plan.json` : étages, zones, pièces, appareils posés ; lecture, écriture, migration des pièces actuelles | Logique et stockage testés, aucun changement d'écran |
| P1 | Éditeur de plan : ajouter une pièce en rectangle, saisir ses dimensions, la placer et l'aimanter aux voisines, un onglet par étage | Plan dessiné et enregistré |
| P2 | Poser les appareils : choisir un appareil connu, le glisser à sa place ; état en direct sur le plan (marche, température, ouvert ou fermé) | Plan vivant avec les appareils existants |
| P3 | Toucher un appareil : ses propres réglages (clim : marche, mode, consigne ; Velux : ouverture ; poêle ; capteur : emplacement, seuils) | Réglage appareil par appareil |
| P4 | Commander la pièce : un geste pour éteindre toutes les clims, viser une température, fermer les Velux ; scènes mémorisées par pièce | Commande par pièce |
| P5 | Zones d'une même pièce : clim et capteur rattachés à une zone, consigne par zone | Grand salon découpé |
| P6 | Vue isométrique : étages en relief, appareils en place | Rendu 3D léger |
| P7 | Export du plan, captures du README, widget et recherche qui connaissent le plan | Finitions |

Chaque lot se teste seul avant de passer au suivant ; la fiche de pièce, le plan schématique et les commandes actuelles restent en place jusqu'à ce que le plan les remplace.

## Mesures

La puce « Mesures », à côté des étages, ouvre l'écran « Mesures » : pour chaque zone des pièces de l'étage, la largeur et la profondeur réelles en mètres (« 4,5 » ou « 4.5 »), validées par la coche ou par la touche Entrée. Les refus sont les mêmes qu'ailleurs (côté hors limites, chevauchement d'une voisine). Les appareils et meubles qui tomberaient hors de la zone sont ramenés dedans. L'aperçu du haut montre l'étage de dessus ; l'image de fond y reste en filigrane (transparence plafonnée à 40 %) et la zone touchée est surlignée.
