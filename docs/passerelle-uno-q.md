# Passerelle des capteurs sur l'Arduino UNO Q

Le téléphone ne lit les ThermoPro qu'à portée de Bluetooth : dès qu'il quitte la maison, les courbes ont des trous (pointillés), comblés seulement en partie par l'historique des capteurs (6 minutes toutes les 50 pour un TP357S). La passerelle reste à la maison et relève les capteurs toutes les 5 minutes ; Home reprend ses relevés quand le téléphone est sur le Wi-Fi de la maison, et les range à leur place dans les courbes.

## Ce qu'il faut

- Une Arduino UNO Q (partie Linux, Debian, Wi-Fi et Bluetooth intégrés), branchée en permanence, à portée des capteurs. Toute machine Linux avec Bluetooth convient aussi.
- Le programme `tool/uno_q/passerelle_capteurs.py` et la bibliothèque `bleak`.

## Installation sur la carte

Dans un terminal de la carte (SSH ou terminal d'Arduino App Lab) :

```sh
mkdir -p ~/passerelle && cd ~/passerelle
# copier ici passerelle_capteurs.py et passerelle-capteurs.service depuis tool/uno_q
python3 -m venv env
env/bin/pip install bleak
env/bin/python passerelle_capteurs.py --dossier ~/passerelle
```

Le premier lancement affiche l'adresse, le port (8357) et le jeton à saisir dans Home. Le jeton est gardé dans `~/passerelle/jeton.txt`, lisible par le seul utilisateur. Une fois l'essai réussi (Ctrl+C pour arrêter), installer le service pour qu'elle démarre avec la carte :

```sh
sudo cp passerelle-capteurs.service /etc/systemd/system/
sudo systemctl enable --now passerelle-capteurs
journalctl -u passerelle-capteurs -f   # pour voir les tours
```

Le service suppose l'utilisateur `arduino` ; changer `User` et les chemins s'il en a un autre.

## Dans Home

Menu, Réglages, « Passerelle de la maison » : adresse de la carte, port et jeton, puis « Tester ». Ensuite, à chaque retour dans l'appli et à chaque tour du relevé en arrière-plan, Home demande les relevés pris depuis la dernière reprise (une semaine au plus la première fois), les range sans doublon et note la reprise dans le journal détaillé (`passerelle`).

## Journaux envoyés au PC

La passerelle tient son journal dans `~/passerelle/journal.log` (1 Mo, deux anciens gardés). Chaque soir à partir de 21 h, si le PC de la maison est réglé, elle y dépose ce journal et l'état des capteurs, dans `D:\diagnostics\diagnostics\passerelle`, avec le récepteur de Home (`tool/recevoir_diagnostic.py`). Le réglage tient dans `~/passerelle/pont-pc.json`, le même que dans Home :

```json
{"host": "192.168.1.20", "port": 8765, "token": "jeton affiché par le récepteur"}
```

Adresse du réseau privé seulement ; le jeton n'est jamais écrit dans le journal. Sans ce fichier, rien ne part.

## Sécurité

- La passerelle ne répond qu'aux adresses du réseau privé et exige le jeton (`Authorization: Bearer …`, comparé en temps constant).
- Home ne l'appelle qu'à une adresse du réseau privé (`isPrivateAddress`), en HTTP, par `lib/net/gateway_link.dart` ; le jeton reste dans `passerelle.json`, jamais journalisé ni sauvegardé.
- La carte ne garde que 60 jours de relevés, et ne sait rien d'autre de la maison que les noms des capteurs.

## Limites

- Les capteurs doivent être à portée de la carte : la placer au centre de la maison, ou en ajouter une seconde plus tard.
- Pendant qu'elle est connectée à un capteur, le téléphone ne peut pas l'être : les deux se partagent les capteurs, un tour manqué de temps en temps est normal.

## Savoir si elle se tait

À chaque reprise, Home interroge aussi `/etat` : un capteur est « entendu » quand son dernier relevé sur la passerelle date de moins de trois heures. Réglages → Passerelle montre le résultat du dernier tour (« 3 capteur(s) entendu(s) sur 4 », en rouge s'il en manque). Quand aucun capteur n'est entendu, ou que la passerelle n'en connaît aucun, le bloc « À surveiller » de l'accueil affiche « Passerelle muette » : carte éteinte, Bluetooth bloqué ou capteurs hors de portée. L'état est celui de la dernière reprise ; il ne bouge pas tant que le téléphone n'est pas sur le Wi-Fi de la maison.
