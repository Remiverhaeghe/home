# Envoi de l'entretien à Jalon

Jalon tient les échéances et l'entretien de la maison. Pour ne pas saisir deux fois les rappels d'entretien de Home, l'écran « Rappels d'entretien » écrit un fichier JSON, `home-entretien.json`, que Jalon relit (« Ajouter l'entretien d'un fichier Home ou Atelier » dans son écran Sauvegarde). Rien ne passe par Internet.

## Format `jalon-echeances`, version 1

```json
{
  "format": "jalon-echeances",
  "version": 1,
  "source": "home",
  "exportedAt": "2026-12-10",
  "items": [
    {"id": "home:filtres-clim", "family": "upkeep", "name": "Filtres clim", "everyMonths": 3, "last": "2026-11-02"}
  ]
}
```

- `id` : `home:` suivi du nom en minuscules, sans accent, tirets entre les mots. Il est stable, donc relire le fichier ne crée pas de doublon dans Jalon.
- `everyMonths` : la périodicité en jours divisée par 30,4375, arrondie, d'un mois au moins.
- `last` : le jour du dernier entretien.
- Les rappels d'usage du poêle (en heures de marche) ne sont pas exportés : ils n'ont pas de date.
- Le format est décrit côté Jalon dans `docs/echange-jalon.md`.
