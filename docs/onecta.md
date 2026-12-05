# Daikin Onecta

Pour les modules qui refusent l'accès local (403, micrologiciel récent), Home pilote les climatisations par le cloud de Daikin, comme l'appli Onecta. Les ordres passent par Internet : Daikin met une à deux minutes à les refléter.

## Créer l'application Daikin

1. Sur le portail développeur de Daikin Europe, créer une application avec l'adresse de redirection `fr.remiverhaeghe.home://oauth`.
2. Noter l'identifiant client et le secret client. Si le secret a été partagé, en générer un nouveau.
3. Dans Home : Chauffage, Climatisations, icône du nuage (ou Ajouter, Avec mon compte Daikin Onecta), Identifiants. Saisir les deux valeurs, puis Se connecter : le navigateur s'ouvre sur la page de Daikin, et Home reprend la main au retour.

## Où vont les données

- `onecta.json`, dans le dossier privé de l'appli : identifiant, secret, jetons, requêtes du jour. Il n'est ni dans la sauvegarde, ni dans un échange, ni dans le journal.
- Seuls `idp.onecta.daikineurope.com` et `api.onecta.daikineurope.com` sont appelés, en HTTPS.
- « Se déconnecter » efface les jetons ; « Oublier le compte » efface aussi l'identifiant et le secret.

## Limites

- 200 requêtes par jour et par application. Chaque lecture, commande ou renouvellement de jeton en compte une. Les lectures s'arrêtent à 170, les commandes à 195. Le dernier état lu est gardé dans `onecta.json` et affiché sans appel. Une lecture n'a lieu qu'à l'ouverture de l'écran quand l'état a plus de l'écart réglé (15, 30, 60 ou 120 minutes, 60 par défaut), ou sur le bouton « Relire l'état ». Une commande change l'affichage sur place, sans relecture.
- Daikin espace les marche/arrêt d'au moins dix minutes : un ordre trop proche peut être ignoré.
- Les unités sont lues dans `climateControl` : marche, mode (auto, sec, froid, chaud, ventilation), consigne du mode en cours, températures de la pièce et dehors.
- La mise à jour du micrologiciel n'est pas faite par Home : Daikin la pousse par son cloud, sans retour arrière.

## À vérifier sur le téléphone

Le format des réponses est lu avec prudence (un champ absent donne une valeur inconnue), mais n'a pas été essayé sur un compte réel : le journal détaillé note le code de chaque requête sous le sujet `onecta`.

Appli fermée, le service d'arrière-plan relit le compte toutes les deux heures au plus, et seulement si une clim était allumée au dernier état connu (douze requêtes par jour au plus).

## Heures de marche et coût

Les clims Onecta sont comptées dans le rapport de chauffage comme les clims locales : puissance moyenne et prix du kWh se saisissent dans les réglages du rapport. Home ne lit le cloud qu'à l'ouverture de l'écran et après une commande ; la marche entre deux relevés « allumée » est comptée jusqu'à trois heures d'écart. C'est une estimation, plus fiable quand les commandes passent par Home.

## Même écran que les clims du réseau

Les clims du compte s'affichent sous celles du réseau de la maison, avec la même carte : marche, les cinq modes, consigne, « Allumer à … », températures, et choix du capteur de la pièce. Le capteur choisi pour une clim du compte est gardé dans `onecta.json` et sert au plan à la place de la sonde propre de la clim. Une clim du compte ne se retire pas de la liste : on se déconnecte ou on oublie le compte, dans la feuille du nuage (identifiants, connexion, écart de lecture, consigne du bouton, requêtes du jour).
