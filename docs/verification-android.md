# Vérifications sur l'appareil

Ce qui touche à Android natif (Kotlin, manifeste, ressources) ne se contrôle pas par les tests de
l'appli : la CI compile l'APK mais ne l'exécute pas. À cocher sur un téléphone après chaque
changement du natif, avec l'APK de la CI.

## Notification du service

- [ ] La notification du service apparaît au démarrage du relevé en arrière-plan.
- [ ] « Absent » et « Retour » y sont proposés ; un appui est pris au tour suivant du service.
- [ ] Une alerte (gel, fenêtre restée ouverte) sonne selon son niveau : le critique passe en tête,
      l'information reste discrète, les heures silencieuses sont respectées.

## Widgets d'écran d'accueil

- [ ] Le widget de l'accueil affiche les derniers relevés et se met à jour après un relevé.
- [ ] Le widget d'une pièce montre la température, l'humidité et la mini-courbe de 24 h.
- [ ] Les pièces du widget se choisissent dans l'appli et le changement se voit sans réinstaller.
- [ ] Le widget du plan dessine les pièces de l'étage, colorées par température ; un toucher passe à l'étage suivant, le bouton « Home » ouvre l'appli.

## Tuile, raccourcis, commandes

- [ ] La tuile des réglages rapides bascule Absent et Retour.
- [ ] Les raccourcis d'appli (appui long sur l'icône) lancent Absent et Retour.
- [ ] Une commande déposée pendant que l'appli est fermée est prise à l'ouverture.
- [ ] Le bouton « Épingler » d'une fiche de pièce fait demander la confirmation à Android ; le raccourci
      apparaît sur l'écran d'accueil avec le nom de la pièce.
- [ ] Le raccourci ouvre la fiche de la pièce, appli fermée comme appli déjà ouverte ; une pièce
      supprimée depuis n'ouvre rien.

## Permissions et réseau

- [ ] Au premier lancement, seules les permissions utiles sont demandées (Bluetooth, réseau local,
      notifications) ; aucune permission d'Internet autre que la météo, désactivée au départ.
- [ ] Avec la météo désactivée, aucune requête ne part vers Open-Meteo (journal détaillé).
- [ ] Hors du réseau de la maison, les commandes de clim sont refusées au lieu de partir ailleurs.

## Bluetooth

- [ ] Un ThermoPro TP357 est trouvé et lu ; un Xiaomi à micrologiciel ATC apparaît par ses annonces.
- [ ] Un capteur éteint est signalé muet au bout d'une heure, pas avant.
