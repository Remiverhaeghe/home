# Pont vers le PC

Les boutons « Envoyer au PC » et « Tout envoyer au PC » du rapport de problème (À propos) dépose le rapport directement sur
un ordinateur du réseau de la maison, sans passer par un envoi manuel. Le même récepteur peut
servir à d'autres applis : chacune se range dans un dossier à son nom.

## Sur le PC

Python 3 suffit, aucune dépendance :

```
python3 tool/recevoir_diagnostic.py --dossier ~/diagnostics
```

Le récepteur affiche son adresse, son port (8765 par défaut) et un jeton tiré au hasard. Il range
chaque fichier reçu dans `<dossier>/home/`. Le jeton se fixe avec `--jeton` ou la variable
`HOME_JETON` pour ne pas le changer à chaque lancement. Sous Windows, accepter la demande du
pare-feu pour les réseaux privés au premier lancement.

## Dans l'appli

À propos, « Envoyer au PC » : au premier envoi, l'appli demande l'adresse, le port et le jeton
affichés par le récepteur, puis les garde (`pont-pc.json`, privé, hors sauvegarde et échanges).
« Régler le PC » les change.

## Tout envoyer

« Tout envoyer au PC » dépose d'un coup, avec la date dans le nom pour ne rien écraser :

- le rapport de problème ;
- la sauvegarde complète (`home-sauvegarde-aaaammjj.json`, même format que la sauvegarde
  manuelle : relevés, sondes, santé, pièces, relais, carnet, réglages) ;
- le fichier d'échange des capteurs (`home-capteurs-…json`) et les dimensions des pièces
  (`home-pieces-…json`) que lisent les autres applis ;
- les journaux présents : erreurs, détail, réglages changés, historique des alertes, temps de
  réponse, commandes natives.

Le dépôt s'arrête au premier refus.

Depuis l'écran de diagnostic d'un TP357, « Envoyer les trames au PC » dépose toutes les trames brutes reçues (pas seulement les 300 affichées) dans `home-tp357-<période>-aaaammjj-hhmmss.txt` : un en-tête (capteur, période, nombre, date) puis une ligne hexadécimale par trame, de quoi décoder la pile ou l'historique sur le PC. Les identifiants du cloud Daikin (`onecta.json`) et le jeton du
pont (`pont-pc.json`) ne partent jamais : ils ne figurent dans aucune de ces listes.

## Résumer les dépôts

`python3 tool/resumer_depots.py ~/diagnostics/home` lit le dernier fichier de chaque genre et
affiche : relevés par capteur (nombre, premier et dernier jour), contenu de la sauvegarde, fin des
journaux, et pour les trames du TP357 leur nombre par octet d'opération. Tests :
`cd tool && python3 -m unittest test_resumer_depots`.

## Ce qui est protégé

- Home n'envoie qu'à une adresse du réseau privé (`isPrivateAddress`), jamais à Internet.
- Le récepteur refuse toute machine hors du réseau privé, exige le jeton (comparaison à temps
  constant), limite chaque fichier à 25 Mo et nettoie le nom du fichier : aucun chemin ne sort du dossier.
- Le jeton ne s'écrit ni dans le journal ni dans le rapport.
- Le trafic part en clair (HTTP) sur le Wi-Fi de la maison. Le rapport seul ne contient ni mesures
  ni adresses réseau, mais « Tout envoyer » emporte la sauvegarde (mesures, adresses des relais et
  des climatisations) : à ne faire que sur un réseau de confiance.

## Envoi de nuit

Dans le réglage du pont, « Envoi automatique chaque nuit » fait déposer la sauvegarde et les journaux une fois par jour, à partir de 3 h, par le service de relevé. Le PC doit être allumé et le récepteur lancé ; sinon le tour suivant réessaie, et le journal détaillé (rubrique « pont ») donne le motif. Les fichiers portent la date du jour et ne s'écrasent pas.

## Dans l'autre sens : le PC vers le téléphone

Le récepteur sert aussi les fichiers posés dans `<dossier>/<appli>/a-envoyer/` (par exemple
`D:\diagnostics\diagnostics\jalon\a-envoyer`) : `GET /boite?appli=jalon` donne la liste (nom et taille),
`GET /boite/fichier?appli=jalon&nom=…` un fichier de cette liste, jamais un autre chemin. Même
réseau privé, même jeton, 25 Mo par fichier ; les sous-dossiers sont lus (le nom donné est le chemin dans
la boîte, par exemple `Impots/2026/avis.pdf`, et le fichier garde son sous-dossier dans l'historique) ; les
fichiers et dossiers cachés et les liens symboliques sont ignorés.

Quand l'appli a rangé un fichier, elle le dit par `POST /boite/traite?appli=jalon&nom=…` : le fichier
passe dans `<dossier>/<appli>/historique/AAAA-MM-JJ/`. Rien n'est effacé et un fichier du même nom
n'est jamais écrasé (le suivant prend « (2) »). Seul un fichier de la liste peut bouger.
