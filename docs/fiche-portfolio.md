# Home : fiche pour le portfolio

## En deux phrases

Home est une appli Android que j'ai écrite pour suivre la température et l'humidité de ma maison en travaux : elle lit des thermo-hygromètres Bluetooth, pilote les climatisations et le poêle sur le Wi-Fi de la maison, et garde tout sur le téléphone. Atelier, mon appli de préparation de chantier, lit le même fichier d'échange pour savoir quand une pièce est assez sèche.

## Ce qui est technique

- Flutter et Dart, Android seul, sans compte ni serveur ; la météo extérieure est le seul accès Internet et elle est désactivée au départ.
- Lecture Bluetooth du ThermoPro TP357, décodage des trames dans une couche de règles pures (`lib/logic/`), testée à plus de 95 %.
- Deux processus Dart qui se parlent par des fichiers (l'appli et un service de premier plan), plus du Kotlin pour les widgets, la tuile de réglages rapides et les raccourcis, sans moteur Flutter.
- Pilotage des climatisations Daikin BRP069 et d'un poêle à pellets en HTTP sur réseau privé, avec une fausse liaison pour chaque appareil dans les tests.
- Données en JSON, écriture atomique, sauvegarde et restauration en un fichier, archive hebdomadaire.
- CI GitHub Actions : formatage, analyse, tests avec couverture, recherche de secrets, APK signé.
- Français et anglais, lecteur d'écran, contraste élevé, deux colonnes sur tablette.

## Chiffres

Recomptés dans le dépôt par `python3 tool/stats.py` : fichiers Dart, lignes, règles, fichiers de test, tests, textes traduits et seuil de couverture des règles. Les relever à la date de la candidature plutôt que de recopier ceux d'un autre jour.

## Captures

Générées par la CI sur une maison fictive (`docs/captures/`), donc toujours à jour avec l'interface et sans donnée réelle.

## Ce que je peux défendre en entretien

- Pourquoi les règles sont séparées de l'interface et comment les tests s'en servent (`docs/architecture.md`).
- Pourquoi deux processus partagent des fichiers plutôt que de la mémoire, et comment une demande du widget arrive jusqu'au plan (`docs/decisions.md`).
- Ce qui n'est volontairement pas fait : pas de cloud, pas de reconstitution de mesures manquantes, pas de coefficient inventé pour l'inertie.
