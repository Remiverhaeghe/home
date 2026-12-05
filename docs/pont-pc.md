# Pont vers le PC

Le bouton « Envoyer au PC » du rapport de problème (À propos) dépose le rapport directement sur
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

## Ce qui est protégé

- Home n'envoie qu'à une adresse du réseau privé (`isPrivateAddress`), jamais à Internet.
- Le récepteur refuse toute machine hors du réseau privé, exige le jeton (comparaison à temps
  constant), limite la taille à 2 Mo et nettoie le nom du fichier : aucun chemin ne sort du dossier.
- Le jeton ne s'écrit ni dans le journal ni dans le rapport.
- Le trafic part en clair (HTTP) sur le Wi-Fi de la maison : le rapport ne contient ni mesures, ni
  adresses réseau, ni clés, mais c'est une raison de ne l'utiliser que sur un réseau de confiance.
