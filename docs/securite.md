# Sécurité, permissions et réseau

Relevé de ce que l'appli demande et de ce qu'elle envoie, d'après le manifeste Android et le code de `lib/net/`.

## Permissions Android

| Permission | Pourquoi |
|---|---|
| `INTERNET` | Parler aux climatisations, au poêle et aux relais en HTTP sur le réseau de la maison, et lire la météo extérieure si elle est activée |
| `ACCESS_LOCAL_NETWORK` | Accès au réseau local demandé par les versions récentes d'Android |
| `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` (`BLUETOOTH`, `BLUETOOTH_ADMIN` jusqu'à Android 11) | Lire les thermo-hygromètres TP357 |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_CONNECTED_DEVICE` | Relevé des capteurs et plan de chauffe appli fermée, avec sa notification |
| `POST_NOTIFICATIONS` | Alertes (gel, humidité, capteur muet, poêle arrêté) et résumé du matin |

`ACCESS_NETWORK_STATE` est retirée explicitement. Aucune permission de localisation, de contacts, de micro, d'appareil photo ni de stockage large.

## Ce qui sort du téléphone

- Climatisations, poêle, relais : uniquement vers une adresse privée. `isPrivateAddress` refuse toute autre adresse à l'enregistrement et avant chaque requête (`lib/net/daikin_link.dart`). La recherche des clims par diffusion UDP ignore les réponses hors réseau privé.
- Météo extérieure : désactivée au départ. Activée, elle appelle le seul serveur Open-Meteo et ne lui envoie que les coordonnées de la maison (`lib/net/weather_link.dart`), pour deux demandes : les relevés des derniers jours et les prévisions des trois prochains jours. Les dernières prévisions sont rangées dans `previsions.json` pour le bilan du soir (elles ne sont pas dans la sauvegarde et un fichier de plus de 12 heures est ignoré) ; le service d'arrière-plan ne contacte pas Open-Meteo lui-même.
- Passerelle de la maison (`docs/passerelle-uno-q.md`) : lecture seule, en HTTP, vers une adresse privée vérifiée avant chaque demande (`lib/net/gateway_link.dart`), avec un jeton en en-tête ; la passerelle elle-même ne répond qu'au réseau privé et compare le jeton en temps constant. Réponse limitée à 8 Mo, relevés hors bornes ou de capteurs inconnus ignorés.
- Aucun compte, aucun serveur à soi, aucun traceur, aucun envoi automatique du journal d'erreurs.

## Secrets

- Le mot de passe du poêle et les identifiants des relais sont saisis dans l'appli et rangés dans les fichiers de données du téléphone. Ils ne sont jamais dans le dépôt.
- Raccourci d'une pièce : `PinRoomActivity` est exportée pour recevoir `home-pin:///<nom>` de l'appli. Une autre appli peut donc lui envoyer ce lien ; Android demande alors à l'utilisateur de confirmer l'ajout, et le raccourci ne fait qu'ouvrir une fiche de pièce de Home. Elle n'envoie rien sur Internet (`url_launcher` ne fait ici que lancer l'activité locale).
- Android ne sauvegarde pas le dossier de l'appli (`allowBackup="false"`) : `onecta.json`, `pont-pc.json` et `passerelle.json` ne partent pas chez Google ; ces fichiers ne sont ni dans la sauvegarde ni dans les envois au PC (liste fermée de `backupFileNames`).
- La sauvegarde exportée contient ces identifiants en clair. L'écran Sauvegarde le dit, le fichier est à garder en lieu sûr et à ne pas partager.
- « Enregistrer une sauvegarde chiffrée » protège le fichier par un mot de passe (PBKDF2-SHA256 à 120 000 tours, AES-256-GCM, `lib/logic/backup_crypto.dart`). Le mot de passe n'est rangé nulle part : perdu, la sauvegarde est perdue. L'archive automatique hebdomadaire est en clair par défaut, dans le dossier privé de l'appli ; avec « Chiffrer avec une clé de récupération », elle est chiffrée pour une clé publique (X25519, HKDF-SHA256, AES-256-GCM, `lib/logic/archive_crypto.dart`) : l'appli ne garde que la clé publique, la clé de récupération est montrée une seule fois et sa perte rend les archives chiffrées illisibles.
- Le journal d'erreurs ne reprend ni adresses, ni identifiants, ni relevés.

## Dépendances

Les dépendances directes sont celles de `pubspec.yaml`. Dependabot propose les mises à jour et la CI contrôle les secrets du dépôt.
