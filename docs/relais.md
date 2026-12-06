# Garage et Velux par relais Wi-Fi

Le boîtier ne renvoie aucun état : Home envoie un appui, comme le ferait la télécommande ou le
bouton mural. Rien ne sort de la maison, l'adresse du boîtier doit être celle d'un réseau privé.

## État estimé

Home déduit la position de la porte ou du Velux de ses propres appuis : un appui sur un bouton
« bascule » inverse la dernière position connue, « ouvrir » et « fermer » la fixent. La ligne
d'état indique la position et la confiance : confirmée, estimée ou douteuse (trois appuis sans
confirmation, ou plus de 24 h depuis la dernière). Les boutons « C'est ouvert » et « C'est fermé »
corrigent l'estimation. Deux boutons directionnels d'un même Velux partagent une position grâce au
champ « Ouverture commandée ». L'historique reste sur le téléphone (`relais-etat.json`).

## Matériel pris en charge

Un boîtier Shelly à contact sec, sur le réseau Wi-Fi de la maison :

| Boîtier | Réglage dans Home | Requête envoyée |
|---|---|---|
| Shelly Plus 1, Plus 2PM, Pro… | Shelly Plus ou Pro | `GET /rpc/Switch.Set?id=<sortie>&on=true&toggle_after=<s>` |
| Shelly 1, 2.5 | Shelly 1 ou 2.5 (ancien) | `GET /relay/<sortie>?turn=on&timer=<s>` |

La sortie retombe toute seule après la durée choisie (1 seconde par défaut, 10 au plus) : un appui,
pas un interrupteur resté collé.

## Branchement

- **Porte de garage** : le contact du relais se met en parallèle du bouton mural du moteur (entrée
  « bouton » ou « pas à pas »), jamais sur le secteur. Le boîtier s'alimente à part. Sans connaître
  la marque du moteur, repérer sur sa carte l'entrée du bouton filaire avant d'acheter.
- **Velux à radio simple** : pas de passerelle possible (elle ne parle qu'aux modèles io-homecontrol).
  Il faut un relais par action (ouvrir, fermer, arrêter) en parallèle des contacts de la
  télécommande, ce qui demande d'ouvrir la télécommande. À faire seulement si l'on est à l'aise
  avec l'électronique ; sinon, garder la télécommande.

## Velux io-homecontrol avec une carte Arduino

Sans passerelle KLF 200, la télécommande reste le seul moyen d'envoyer l'ordre : on la fait
appuyer par la carte. Le croquis `tool/arduino/velux_relais/velux_relais.ino` répond comme un
Shelly 1 d'ancienne génération (`GET /relay/<sortie>?turn=on&timer=<s>`), donc Home le pilote avec
le réglage « Shelly 1 ou 2.5 (ancien) », sans rien d'autre à configurer.

- **Carte** : il faut du Wi-Fi (ESP32, Nano ESP32, UNO R4 WiFi). Une UNO classique n'en a pas. Sur l'Arduino Nano ESP32, les broches `2`, `3` et `4` du croquis sont les repères D2, D3 et D4 de la carte ; carte à choisir dans l'IDE : « Arduino Nano ESP32 ».
- **Montage** : un optocoupleur (PC817 ou équivalent) par touche. La patte de la LED passe par une
  résistance de 330 Ω entre la broche de la carte et la masse ; le transistor de l'optocoupleur se
  soude sur les deux contacts de la touche, sur la carte de la télécommande. L'optocoupleur isole :
  la carte et la pile de la télécommande ne partagent ni masse ni tension. Si la touche ne répond
  pas, inverser les deux pattes du transistor.
- **Sorties** : dans le croquis, la liste `PINS` donne les broches ; la sortie 0 est la première.
  Une télécommande à trois touches (monter, arrêt, descendre) donne trois sorties, donc trois
  boutons Home sur la même adresse, avec les sorties 0, 1 et 2.
- **Wi-Fi** : copier `secrets.example.h` en `secrets.h` et y mettre le réseau. `secrets.h` n'est
  jamais versionné. La carte s'alimente par USB, à proximité de la télécommande, avec une bonne
  réception Wi-Fi.
- **Limites** : Home ne sait pas si la fenêtre est ouverte ou fermée, un appui reste un appui. À
  régler d'abord sur une seule touche, en vérifiant au multimètre que les deux contacts se
  ferment bien. Ouvrir la télécommande peut faire perdre la garantie.

Un bouton Home = une sortie d'un boîtier. Une porte, ou un Velux avec ouvrir, fermer et arrêter,
donne donc un à trois boutons.

## Sécurité

- La porte de garage demande toujours confirmation, avec rappel de vérifier qu'il n'y a personne
  dessous.
- Un second appui sur le même bouton dans les 5 secondes est ignoré (double toucher).
- Le boîtier ne doit pas être ouvert sur Internet : pas de redirection de port, pas de cloud inutile.
- Home ne sait pas si la porte est ouverte ou fermée : un appui reste un appui.

## Pendant une absence

Chaque bouton a un réglage « Quand la maison est en absence », au choix de l'utilisateur :

| Choix | Effet |
|---|---|
| Ne rien faire | Par défaut : Home ne touche à rien. |
| Me prévenir s'il est ouvert | Une alerte « Ouvert pendant l'absence », une seule par absence et par ouverture. |
| Le fermer s'il est ouvert | Une impulsion de fermeture, seulement si la position estimée est ouverte et sûre (confirmée ou estimée), si le bouton ferme (« fermer » ou bascule) et si ce n'est pas la porte de garage. |

La porte de garage ne se ferme jamais seule : elle n'offre que « rien » et « prévenir ». Une position
douteuse ne ferme jamais, la tâche devient un avertissement : une bascule enverrait peut-être
l'ordre inverse. L'absence est celle du mode vacances ou du bouton « Absent ». Le contrôle se fait
à chaque tour, appli ouverte comme en arrière-plan. La lecture seule empêche la fermeture : l'ouverture
est alors signalée.
