# Dimensions des pièces pour Atelier

Home range, sur demande (écran des pièces, « Dimensions pour Atelier »), un fichier `home-pieces.json`
avec la surface et la hauteur sous plafond saisies pour chaque pièce. Rien n'est envoyé : le fichier est
rangé là où tu le choisis, et c'est à l'autre appli de le lire. Atelier ne sait pas encore le faire.

```json
{
  "version": 1,
  "source": "home",
  "pieces": [
    { "nom": "Salon", "niveau": 0, "surface_mm2": 25500000, "hauteur_mm": 2500 }
  ]
}
```

- `version` vaut 1.
- `niveau` : -1 sous-sol, 0 rez-de-chaussée, 1 et 2 étages, 3 combles ; absent quand l'étage n'est pas dit
  ou que les capteurs de la pièce n'ont pas le même.
- `surface_mm2` et `hauteur_mm` sont des entiers, absents quand la valeur n'est pas saisie. Une pièce qui
  n'a ni l'une ni l'autre n'est pas écrite, le dehors non plus.
- Plusieurs capteurs dans la même pièce (casse et espaces ignorés) : la première valeur saisie est gardée.
