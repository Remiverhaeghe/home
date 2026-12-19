# Décisions

## 2026-11-27 : les capteurs sont rangés au format d'échange d'Atelier

Contexte : Atelier lit déjà un fichier d'échange JSON (version 1) pour les relevés de plusieurs capteurs, et Home doit pouvoir lui en fournir.
Décision : Home garde ses capteurs dans ce même format (`capteurs.json`), sans base de données propre.
Écarté : SQLite, plus rapide sur de gros historiques mais qui oblige à écrire un export vers Atelier. À revoir si un capteur dépasse quelques dizaines de milliers de relevés.

## 2026-11-27 : Home ne commande pas les modes sec et ventilation

Contexte : dans ces modes l'appareil n'a pas de consigne (`stemp` vaut `M` ou `--`) et `set_control_info` exige les six paramètres, ce que les outils existants ne documentent pas.
Décision : Home commande marche/arrêt, auto, froid, chaud et la consigne ; sec et ventilation s'affichent mais se règlent à la télécommande, jusqu'à vérification sur l'appareil.
Écarté : envoyer `M` ou `--` en retour, au risque d'une réponse `PARAM NG` ou d'un réglage inattendu.

## 2026-11-27 : le relevé en arrière-plan passe par un fichier

Contexte : le service Android tourne dans un autre processus Dart que l'appli, sans mémoire partagée.
Décision : le service ajoute des lignes à `releves_en_attente.jsonl` ; l'appli les reprend à l'ouverture et à chaque retour, et les range dans ses capteurs. Le fichier est renommé avant lecture pour ne rien perdre.
Écarté : deux processus qui écrivent `capteurs.json`, avec le risque de s'écraser mutuellement.

## 2026-11-27 : une connexion courte à chaque tour plutôt qu'une connexion permanente

Contexte : le TP357 n'accepte qu'une connexion à la fois, et l'appli du fabricant en a besoin.
Décision : toutes les 5 minutes, le service se connecte, attend la première mesure et se déconnecte.
Écarté : rester connecté, qui use la pile et bloque l'appli ThermoPro.

## 2026-11-27 : Home vise un écran mural qui fait office de centrale

Contexte : pas de NAS, et le souhait d'un écran dans la pièce principale avec une vue 3D de la maison.
Décision : une tablette toujours allumée fera tourner les relevés et les automatismes. Les autres téléphones montrent et commandent les mêmes appareils sur le réseau de la maison.
À préciser : le matériel (tablette Android), et la façon dont les téléphones partagent l'état de la tablette, sans serveur.

## 2026-11-27 : un seul thème, sombre

Contexte : l'appli se regarde surtout le soir, sur un téléphone posé ou un écran mural.
Décision : une palette ardoise unique, sans bascule clair/sombre.
Écarté : suivre le réglage du téléphone, qui double les couleurs à entretenir pour un gain faible.

## 2026-11-27 : le service Bluetooth du TP357 est lu sur le capteur

Contexte : les outils libres qui parlent au TP357 donnent les caractéristiques (`…2b10`, `…2b11`) mais pas le service qui les contient.
Décision : Home découvre les services du capteur et prend celui qui porte la caractéristique, au lieu d'écrire un identifiant de service deviné.
Écarté : fixer un identifiant de service tiré d'un autre modèle ThermoPro, faux si le micrologiciel diffère.

## 2026-11-27 : le lot 2 ne décode pas les dates de l'historique

Contexte : les trames d'historique ne portent pas de date lisible dans les outils existants, et je n'ai pas le capteur sous la main pour trancher.
Décision : le lot 2 lit seulement la mesure en direct et affiche les trames brutes de l'historique ; les dates se décodent au lot 3 avec une capture réelle.
Écarté : deviner un pas de temps fixe, qui placerait des relevés faux dans les courbes.

## 2026-11-27 : réseau local seulement, pour les climatisations

Contexte : les relevés de la maison sont des données privées, mais les climatisations Daikin se pilotent par le Wi-Fi.
Décision : l'appli déclare la permission réseau pour parler aux modules en HTTP sur le réseau de la maison. Le code vérifie chaque adresse (`isPrivateAddress`) avant toute requête : rien ne part vers Internet.
Écarté : le compte Daikin Onecta, qui passerait par les serveurs du fabricant. À reconsidérer si un module ne propose pas d'API locale.

## 2026-11-27 : tout tourne sur le téléphone

Contexte : pas de NAS pour le moment, et les relevés de la maison sont privés.
Décision : aucune partie serveur. Les capteurs se liront en Bluetooth depuis le téléphone, l'historique reste dans `capteurs.json`, et l'échange avec Atelier passe par un fichier partagé depuis le téléphone.
Écarté : un service sur le NAS qui collecterait les relevés en continu. À reconsidérer si un NAS arrive, avec le même fichier d'échange comme format.

## 2026-11-27 : météo extérieure, seule sortie vers Internet

Contexte : comparer les pièces avec l'extérieur (écart, amortissement du bâtiment) demande des relevés de température et d'humidité du dehors, que ni les capteurs ni les climatisations ne donnent toujours.
Décision : un interrupteur, désactivé au départ, autorise la récupération auprès d'Open-Meteo, sans compte ni clé. Seules les coordonnées de la maison partent, vers ce seul serveur ; les relevés sont gardés 400 jours sur le téléphone, une récupération par heure au plus.
Écarté : un service météo à compte (clé à stocker, quotas), et l'estimation de l'extérieur par les climatisations, qui n'existe pas sur tous les modules. À reconsidérer si une sonde extérieure Bluetooth est posée.


## 2026-11-29 : un petit serveur à la maison pour lire les relevés à distance

Contexte : le Bluetooth ne porte pas hors de la maison, et un téléphone qui sort ne relève plus rien. Le NAS existe maintenant, ce que l'entrée du 2026-11-27 réservait.
Décision : un téléphone ou une tablette resté à la maison garde le service de relevé et dépose après chaque tour le fichier d'échange JSON sur un service du NAS ; le téléphone de Rémi le relit de partout. Le service ne vit pas dans ce dépôt (Python sans dépendance, dépôt à part, déployé selon `docs/securite.md` du NAS). Accès par le VPN de la maison, aucun port ouvert sur Internet, jeton long par appareil (empreinte côté serveur, secret dans `flutter_secure_storage`). L'appli garde `isPrivateAddress` : l'adresse du NAS doit être privée, ce qui reste vrai en VPN.
Écarté : un dossier synchronisé (Drive, Syncthing) qui passe par des tiers, et le partage à la main, trop fragile. À reconsidérer si le VPN n'est pas en place.

## 2026-11-29 : mode « relais » et référence de température, en suspens

Contexte : pas de NAS pour le moment, mais le reste peut se préparer. Hors de la maison, ni les capteurs Bluetooth ni les climatisations et le poêle (Wi-Fi local) ne sont joignables depuis le téléphone.
Décision : un réglage « Normal » ou « Relais » dans « À propos » (le mot reste à confirmer), la règle `roomReference` (capteur récent, sinon clim, sinon poêle, au plus 15 minutes) et l'interface `HomeServerLink` avec une seule implémentation suspendue qui n'accède à rien. Le rattrapage des trous au retour attend le décodage des dates de l'historique.
Écarté : brancher tout de suite un client HTTPS que rien ne permettrait de tester. À reconsidérer quand le NAS et le VPN existent.

## 2026-11-29 : accès aux clims et au poêle hors de la maison, à préparer

Contexte : Rémi joint ses clims et son poêle hors de la maison par les applis des fabricants et veut le même service dans Home, en lecture et en commande.
Constats : l'API cloud Daikin Onecta demande une application enregistrée sur le portail développeur Daikin (identifiant et secret client), une redirection OAuth en HTTPS qui n'est pas `localhost`, et limite chaque application à 200 requêtes par jour (relevé conseillé toutes les 15 minutes, au moins 10 minutes entre deux marche/arrêt). Pour le poêle Ecoforest, aucune API cloud publique n'a été trouvée : les intégrations connues sont locales. L'accès distant de son appli reste à décrire avant d'écrire du code.
Décision : rien n'est écrit tant que ces points ne sont pas levés. Piste moins coûteuse à comparer : un VPN vers la box, qui laisserait Home parler en local à tout (clims, poêle, relais, plus tard le NAS) avec la même vérification d'adresse privée.
Écarté pour l'instant : un client cloud Daikin sans identifiants de développeur, et un client Ecoforest écrit sans documentation.

## 2026-11-29 : relais sans serveur par un dossier synchronisé

Contexte : pas de NAS ni de VPN, mais un téléphone resté à la maison relève déjà les capteurs et les alertes.
Décision : le relais écrit `home-releves-<id>.json` et `home-alertes-<id>.jsonl` dans un dossier choisi à la main ; un outil de synchronisation le porte à l'autre téléphone, qui relit les fichiers des autres appareils (jamais le sien) avec l'import habituel, sans doublon. Aucune dépendance ajoutée : `dart:io` et l'accès à tous les fichiers d'Android (`MANAGE_EXTERNAL_STORAGE`).
Écarté : un plugin d'accès aux dossiers d'Android (SAF), plus lourd et non vérifiable en CI ; un client réseau, qui demande un serveur.
Limite : non vérifié sur un vrai téléphone ; un refus d'accès est écrit dans le journal sous « echange » avec son code.

## 2026-11-29 : suite du bilan chauffage, ce qui est mesuré et ce qui ne l'est pas

Contexte : six ajouts au bilan chauffage (heure de départ, facture réelle, week-end, fin de mois, lectures de chauffage, score de confort).
Décision : l'heure de départ n'utilise que le temps de chauffe mesuré dans la pièce, sans coefficient de météo inventé. Le journal des heures de marche ne note que les jours où la clim a marché : un jour sans marche et un jour sans lecture se ressemblent. Home ne peut donc pas compter des « jours sans lecture » ; il signale seulement une clim dont la dernière lecture date de plus de douze heures. La facture se compare au coût des clims seules : au-delà du double, Home dit que le reste de la maison pèse plus. Le mode week-end passe par les décisions de date du calendrier de la maison, déjà lues par le planning.
Écarté : reconstituer la marche manquante d'après la courbe de température (une supposition présentée comme un relevé) ; un coefficient d'inertie selon le froid extérieur, sans mesure pour le fonder.

## 2026-11-29 : étalonnage et archivage des capteurs

Contexte : deux capteurs côte à côte peuvent lire des températures différentes, et un capteur dont la pile est plate reste dans la liste.
Décision : l'étalonnage apparie les relevés pris à moins de cinq minutes l'un de l'autre et prend l'écart médian ; il ne conseille un décalage que si l'écart interquartile reste sous 0,3 °C, sinon les capteurs ne sont pas dans les mêmes conditions. Le décalage va dans l'emplacement du capteur (`offset`), que les comparaisons de pièce lisent déjà ; les relevés bruts ne sont jamais modifiés. Archiver un capteur muet depuis sept jours enregistre d'abord ses relevés dans un fichier d'échange, puis le retire ; si le fichier n'est pas enregistré, il reste.
Écarté : corriger les relevés eux-mêmes (on ne pourrait plus revenir en arrière) ; masquer un capteur sans le retirer (une liste de capteurs cachés à gérer dans tous les écrans).

## 2026-11-29 : recherche, aide et anglais complet

Contexte : l'écran des capteurs concentre un menu long, et seule une partie des textes existait en anglais.
Décision : la recherche porte sur ce que l'appli connaît déjà (noms de capteurs et entrées du menu), comparés sans accents ni majuscules ; elle n'indexe pas les relevés. L'aide est un texte fixe par écran, rangé dans l'arb comme le reste. Les deux colonnes ne dépendent que de la largeur disponible (720 px), pas du type d'appareil. L'anglais reprend toutes les clés du français, avec les mêmes paramètres ; les heures s'écrivent « 7:00 » et non « 7 h ».
Écarté : un moteur de recherche plein texte (une dépendance pour quelques dizaines d'entrées) ; une aide en ligne (l'appli reste hors ligne).
Limite : lecteur d'écran vérifié par les contrôles de zone de toucher et de libellé de Flutter, pas sur TalkBack ; les courbes n'ont pas encore de description détaillée.

## 2026-11-29 : actions natives Android par une boîte aux lettres

Contexte : le widget, la tuile de réglages rapides et les raccourcis d'appli tournent sans moteur Dart ; la notification du service est la seule à en avoir un.
Décision : le code Kotlin note la demande (« away » ou « back ») dans `commandes_natives.jsonl` ; le plan la prend au tour du service (appli fermée) ou l'appli à son ouverture. Seule la dernière demande compte. « Absent » dure jusqu'au lendemain 18 h, avec une heure de remontée avant, et « Retour » l'annule. Les boutons de la notification écrivent la même demande puis lancent le plan tout de suite. Le widget d'une pièce montre la première pièce de « Pièces du widget » : choisir une pièce par widget demanderait une activité de configuration.
Écarté : un canal de méthode vers Flutter (il faudrait démarrer le moteur Dart pour chaque appui) ; une durée d'absence choisie à chaque appui (le geste doit tenir en un toucher, le scénario « Départ » du plan reste pour une date précise).
Limite : le code natif est compilé et ses règles testées en CI, pas encore essayé sur un téléphone ; l'effet d'un appui sur le widget, la tuile ou un raccourci attend le prochain tour du service (cinq minutes au plus), et sans suivi des capteurs activé, l'ouverture de l'appli.

## 2026-11-29 : délai par test et test de mutation, ce qui a été essayé

Contexte : un `testWidgets` qui attend un fichier hors `runAsync` ne finit jamais et fait tomber toute la tâche « Tests » au délai de 15 minutes, sans ligne d'échec.
Décision : le délai par test n'est pas posé dans la CI. Essai fait en CI sur une branche jetable : `flutter test --timeout=20s` n'interrompt pas un `testWidgets` bloqué, le processus a tourné jusqu'à l'arrêt forcé à 240 s. Le garde-fou reste le délai de la tâche et la règle d'écriture des tests (fichiers réels dans `runAsync`, contrôleurs de saisie dans un `StatefulWidget`). Le test de mutation n'est pas mis en place : l'outil n'est pas installable sans réseau ici et rien n'a été mesuré.
Écarté : un `timeout:` sur chaque `testWidgets` (des centaines de tests à modifier pour un effet non démontré).
Limite : un nouveau test qui se bloque coûte toujours un quart d'heure de CI avant d'être repéré.

## 2026-11-29 : code d'accès, lecture seule et fichiers abîmés

Contexte : la maison se commande depuis l'appli (clims, portes, poêle) et un téléphone peut être prêté ; un fichier de relevés illisible était remplacé par une liste vide, puis écrasé à la sauvegarde suivante.
Décision : un code de 4 à 8 chiffres, gardé sous forme d'empreinte SHA-256 salée (5 000 passages), avec une attente qui double après trois essais ratés (30 s, plafond 15 min) ; l'appli se reverrouille après 30 s hors de l'écran, pas avant, pour ne pas l'imposer au retour d'un sélecteur de fichier. La lecture seule refuse les commandes manuelles (clim, relais, allumage et consigne du poêle) mais laisse le plan appliquer ses réglages et laisse éteindre le poêle. Un fichier de relevés illisible est renommé en `.abime`. Le journal des réglages note quoi et quand, jamais les valeurs. Le poids des données se juge sur le total (20 Mo), faute d'API de place libre en Dart pur.
Écarté : `local_auth` (il demande une activité Flutter dans un `MainActivity.kt` qui n'est pas versionné) ; un code obligatoire pour la lecture seule ; mettre de côté tous les fichiers abîmés (seul celui des relevés a une valeur qui ne se reconstruit pas).
Limite : le code protège l'appli, pas le widget de l'écran d'accueil, la tuile ni les raccourcis, qui agissent sans l'ouvrir ; l'empreinte garde un code court contre l'essai à la main, pas contre quelqu'un qui aurait copié le fichier du téléphone. Les autres fichiers abîmés (maison, plan) repartent toujours de zéro sans copie.

## 2026-11-29 : saisons gardées en plus des 90 jours de marche

Contexte : l'appli ne garde que 90 jours d'heures de marche, ce qui ne permet pas de comparer deux hivers.
Décision : à chaque ouverture du bilan, la saison en cours (1er octobre au 30 avril) est résumée dans `saisons.json` (jours couverts, heures de clim et de poêle, coût) ; elle n'est remplacée que si le nouveau résumé couvre au moins autant de jours. La comparaison montre les deux saisons avec leurs jours relevés. Le coût d'un degré reprend les 7 % par degré du bilan, la dérive de montée compare les 30 derniers jours aux 30 d'avant (au moins trois montées de chaque côté, alerte à 25 % de lenteur), et le rendement d'équilibre est le prix du kWh électrique divisé par celui du kWh de pellets, sans coefficient de rendement supposé.
Écarté : garder tous les jours de marche (le fichier grossit pour une comparaison par saison) ; annoncer une économie en euros pour la montée lente (la cause n'est pas connue : le texte conseille de vérifier le filtre et les ouvertures).
Limite : une saison de plus de 90 jours est résumée sur ses 90 derniers jours seulement, ce que l'écran dit ; la première saison n'a rien à comparer ; les ouvertures de fenêtre sont repérées par la chute de température du plan, un courant d'air passager compte.

## 2026-11-29 : air, pile et capteurs Xiaomi sans mesure inventée

Contexte : les capteurs ThermoPro n'envoient pas leur niveau de pile dans la trame lue par l'appli ; l'air se juge par la température et l'humidité seulement.
Décision : la pile faible n'est pas mesurée, elle est soupçonnée quand le rythme des relevés des deux derniers jours tombe sous la moitié de celui des sept jours d'avant (au moins 24 relevés par jour avant), et le texte cite aussi la distance et le téléphone resté loin. Point de rosée et humidité absolue suivent la formule de Magnus ; les tranches d'humidité (30, 60, 70 %) sont des repères, le haut étant le seuil d'alerte par défaut. Un emplacement est dit suspect à 10 °C d'amplitude médiane par jour (au moins trois jours de 12 relevés). L'étalonnage de référence prend la saisie dans l'unité affichée et pose le décalage brut, au dixième, jusqu'à 10 °C. La trame Xiaomi (micrologiciel libre ATC1441, 13 octets) est décodée dans `lib/logic/xiaomi_atc.dart`.
Écarté : un « indice de qualité d'air » unique (rien ne mesure les polluants, seulement l'humidité) ; brancher les Xiaomi au Bluetooth sans capteur pour vérifier le format.
Limite : le décodeur Xiaomi est testé sur des trames construites à la main d'après la documentation du projet libre, jamais sur un capteur ; la détection de pile faible confond une pile qui faiblit avec un téléphone resté loin, ce que le texte dit.

## 2026-11-29 : fiche pièce, plan schématique et pièces calmes

Contexte : Home ne connaît ni la forme ni la place des pièces, seulement leur nom, leur étage, une surface et une hauteur saisies, et la température de leurs capteurs ; aucun capteur de présence.
Décision : le plan des étages est schématique, une case par pièce dont le côté est la racine de la surface (12 m² quand elle manque, dit à l'écran), sans place relative. Une pièce est « calme » quand, sur au moins quatre journées de six relevés ou plus dans les sept derniers jours, l'amplitude moyenne par jour reste sous 1 °C et 6 points d'humidité ; le texte dit « peut-être inoccupée ». Les notes de chantier sont les notes de la maison avec un champ `room` facultatif, pas un second fichier. Le carnet d'entretien est un fichier à part (`carnet-entretien.json`, 300 entrées au plus) : le rappel garde sa date, le carnet garde l'histoire. Le fichier pour Atelier est du JSON versionné en millimètres, rangé sur demande.
Écarté : saisir des positions de pièces à la main (un éditeur de plan pour une information que rien ne contrôle) ; déduire l'occupation d'une pièce de l'humidité ou du CO2 (non mesuré) ; envoyer les dimensions à Atelier directement (aucune permission réseau, et Atelier n'a pas de lecteur).
Limite : une pièce bien régulée et vide donne la même courbe plate qu'une pièce chauffée en continu et occupée, d'où l'indice et non la détection ; Atelier ne lit pas encore `home-pieces.json`.


## 2026-11-29 : liste personnalisable, historique des commandes, nouveautés et mode invité

Contexte : la liste des capteurs était figée, rien ne gardait la trace des commandes envoyées, la lecture seule se quittait d'un geste, et le thème système et les tailles de texte existaient déjà.
Décision : tri, filtre et favoris se rangent dans `liste.json`. L'historique des commandes est un fichier partagé par l'appli et le service d'arrière-plan : on relit le fichier avant chaque ajout, 200 entrées au plus, les erreurs d'écriture sont avalées pour ne jamais bloquer une commande. Le `CHANGELOG.md` n'a pas de numéros de version : les nouveautés se repèrent par l'empreinte de chaque ligne, et au premier lancement tout est marqué vu. Le mode invité est la lecture seule, avec le code demandé pour en sortir ; le menu n'est pas réduit. Le thème horaire est clair de 7 h à 20 h.
Écarté : un mode invité avec menu réduit (deux niveaux d'accès à maintenir pour un gain faible) ; des tailles de texte en plus (déjà présentes, évolution 499 abandonnée) ; une version dans le changelog pour les nouveautés.
Limite : l'historique n'est qu'un journal local, rien ne l'empêche d'être effacé avec les données ; les horaires du thème ne suivent pas le lever du soleil.

## 2026-11-29 : tests de dépôt contre trois erreurs déjà vues

Contexte : en une après-midi de CI, deux clés de texte `quiet*` en double ont fait afficher « Pièces calmes » sur l'écran des heures silencieuses, et deux `setState` recevant un Future ont planté. Aucun outil ne les voit : `jsonDecode` garde la dernière clé, l'analyseur accepte `setState(() => _x = charge())`.
Décision : `test/hygiene/` lit les fichiers `.arb` ligne à ligne (doublons, parité fr et en) et cherche dans `lib/` les `setState` asynchrones ou qui affectent le résultat d'un appel nommé `load`, `read`, `fetch`, `refresh`, `entries`, `find` ou `get`.
Écarté : une règle d'analyse personnalisée (dépendance à ajouter pour deux motifs) ; une interdiction de tous les `setState` à corps expression (trop de cas sûrs).
Limite : le test de `setState` repose sur le nom de l'appel, il ne voit pas un Future renvoyé par une méthode nommée autrement.

## 2026-11-29 : capteurs Xiaomi, capteur déplacé et vieux relevés

Contexte : le décodeur de trames Xiaomi n'était relié à rien ; un capteur déplacé de pièce fausse les courbes sans que rien ne le dise ; les relevés s'accumulent sans limite.
Décision : les Xiaomi se lisent par leurs annonces (service 0x181A), sans connexion, pendant « Actualiser » et en parallèle des ThermoPro ; le capteur est rangé sous `Xiaomi` et les trois derniers octets de son adresse. Un capteur est « peut-être déplacé » quand chacun de ses deux derniers jours s'écarte d'au moins 3 °C et 12 points d'humidité de la moyenne des quatorze jours d'avant, dans le même sens, avec au moins sept jours de référence de six relevés. Les relevés de plus de deux ans s'archivent en CSV compressé avant tout retrait. Combler un trou passe par l'import CSV existant, qui remplace les relevés de même date.
Écarté : connecter les Xiaomi (le micrologiciel libre annonce déjà tout) ; un retrait automatique des vieux relevés (on archive d'abord, sur demande) ; un second écran pour réparer les trous.
Limite : la lecture des annonces suit la documentation du projet libre ATC1441, sans capteur pour la vérifier ; le « déplacé » confond un déplacement avec une absence prolongée ou un chauffage coupé, et le texte le dit.

## 2026-11-29 : fin de mois estimée et commande de pellets

Contexte : l'écran du chauffage ne projetait la fin du mois que pour la clim et seulement avec un budget ; le stock de pellets n'alertait qu'à trois jours.
Décision : la dépense du mois est la somme de la clim et du poêle depuis le 1er, étendue linéairement au dernier jour (au moins un jour compté) ; une valeur manquante sort de la somme, deux manquantes suppriment la ligne ; sous cinq jours écoulés, le texte dit que l'estimation est très grossière. Le rappel de commande part sous 21 jours d'autonomie, au rythme des sept derniers jours, le temps d'une livraison.
Écarté : « chauffer plus tôt demain » (demande des prévisions météo, donc un nouvel accès réseau que Rémi n'a pas validé) ; un comparatif hiver contre hiver (les deux hivers existent déjà dans le bilan de saison) ; une projection corrigée des degrés-jours (trop peu d'historique pour la caler).
Limite : le froid de la fin du mois change tout et n'est pas prévu ; le stock de pellets compté depuis la dernière saisie se trompe si des sacs ont été ajoutés sans la ressaisir.

## 2026-11-29 : soleil pour le thème, indicateurs de l'accueil

Contexte : le thème horaire changeait à heure fixe, même en été quand la nuit tombe à 22 h ; l'accueil ne montrait que la liste.
Décision : le thème « Horaire » suit le lever et le coucher du soleil à la maison quand son lieu est saisi (formule simplifiée de la NOAA, calculée sur le téléphone, aucun accès réseau), sinon 20 h et 7 h ; les jours sans lever ni coucher retombent sur les heures fixes. Les indicateurs de l'accueil sont au plus quatre, rangés dans `liste.json` avec le reste de l'affichage de la liste, calculés sur les relevés de moins de six heures, dehors exclu des pièces. Effacer l'historique des commandes demande confirmation et écrit le fichier avant de vider l'écran.
Écarté : un thème « Soleil » à part (cinq choix ne tiennent pas sur la ligne) ; un raccourci d'écran d'accueil vers une pièce (natif Android, impossible à vérifier ici) ; des indicateurs de coût ou de pellets (ils ont leur écran).
Limite : la formule du soleil est juste à quelques minutes près ; un changement de lieu ne replanifie le minuteur du thème qu'au prochain changement.

## 2026-11-29 : séchage d'une chape et limites du chantier

Contexte : Rémi fait des travaux ; une chape ou un enduit se couvre quand il est sec, et Home ne mesure que l'air.
Décision : sur la fiche d'une pièce, « Suivre le séchage » range la pièce et la date dans `sechage.json`. La tendance se lit sur les trois derniers jours complets du suivi (au moins six relevés par jour, quatre jours en tout) : une variation de 1 point par jour ou plus, vers le bas, le haut ou rien. Le texte dit toujours que l'air n'est pas le matériau. Le carnet d'entretien, oublié de la sauvegarde au lot J, y entre avec `sechage.json`.
Écarté : dire « sec » ou « prêt à carreler » (seul un hygromètre de matériau le sait) ; des photos sur les notes de pièce (il faut ajouter une dépendance de sélecteur d'images et une permission, à décider) ; faire lire `home-pieces.json` par Atelier depuis ce dépôt (c'est un autre dépôt, avec son propre lot).
Limite : une pièce aérée ou chauffée fait baisser l'humidité de l'air sans que la chape sèche davantage.

## 2026-11-29 : prévisions météo et conseils

Contexte : Rémi a accepté l'accès à la météo pour « chauffer plus tôt demain ».
Décision : une seconde demande au même serveur Open-Meteo, mêmes coordonnées seules, trois jours d'heures à venir, faite avec la récupération des relevés et seulement si la météo est autorisée. Les prévisions restent en mémoire. Chaque conseil est un calcul de `lib/logic/forecast_advice.dart` aux hypothèses écrites : 10 minutes d'avance par degré d'écart avec le froid habituel de la nuit (entre 15 et 60 minutes, à partir de 3 °C d'écart), gel au minimum de 0 °C ou moins, chaleur à 30 °C ou plus, aération entre 8 h et 21 h si l'air dehors est au moins 1 g/m³ plus sec, poêle à 0,9 de rendement contre une clim au rendement supposé selon la température, fin de mois corrigée par le rapport des degrés-jours (base 18 °C) prévus et déjà vus, borné entre 0,3 et 3.
Écarté : commander un appareil à partir d'une prévision (Home conseille seulement) ; ranger les prévisions sur le téléphone (elles se périment en quelques heures).
Limite : les rendements sont des ordres de grandeur, pas ceux de la clim de la maison ; une prévision à trois jours se trompe.

## 2026-11-29 : rapport mensuel, fenêtre ouverte, journal de chantier

Contexte : dernier groupe de la série ; le bilan PDF existait déjà pour les quatorze derniers jours.
Décision : le rapport du mois reprend l'écrivain de PDF sans dépendance et couvre le dernier mois entier (une ligne par pièce, notes du mois). Une fenêtre est soupçonnée quand une pièce perd 1,5 °C ou plus en 20 minutes et reste sous le niveau d'avant la chute plus de 30 minutes ; la remontée à 0,5 °C du niveau d'avant termine l'épisode. Le journal de chantier réunit les notes rattachées à une pièce et les débuts de séchage, du plus ancien au plus récent.
Écarté : une seconde comparaison de deux pièces sur une courbe (la comparaison de deux capteurs, jour par jour, existe déjà) ; la dépense de chauffage dans le rapport du mois (l'écran des pièces ne connaît ni les clims ni le poêle) ; un test de couverture du natif Android (Kotlin et manifeste ne se vérifient pas sans l'appareil).
Limite : une porte ouverte sur le froid ou une clim qui s'arrête donnent la même courbe qu'une fenêtre, et le texte le dit.

## 2026-11-29 : fenêtre restée ouverte notifiée, mini des 24 h

Contexte : l'alerte « fenêtre ouverte ? » existait pour la chute brusque, sans tenir compte de la durée.
Décision : une seconde alerte, `windowLeftOpen`, part quand un épisode de `openWindows` est en cours sur les trois dernières heures (chute rapide puis plus de 30 minutes sous le niveau d'avant). Niveau « important » par défaut, réglable avec les autres. L'indicateur d'accueil « Mini des 24 h » prend le plus bas des prévisions des 24 prochaines heures.
Écarté : le résumé du soir avec les conseils de demain (les prévisions restent en mémoire, le service d'arrière-plan ne les voit pas ; les ranger demanderait un fichier de plus et un accès réseau du service) ; un réglage automatique de l'heure de départ du chauffage (Home conseille, il ne commande pas sur une prévision).

## 2026-11-29 : rapports PDF au choix et journal en PDF

Contexte : le rapport du mois était fixé sur le mois dernier ; le journal de chantier ne sortait qu'en texte.
Décision : le rapport propose les douze derniers mois entiers, le journal a son PDF, les deux sur le même flux de texte (retour à la ligne vers 95 caractères, saut de page en bas).
Écarté : la dépense de chauffage dans le rapport et un rapport de saison. Les heures de marche des clims et du poêle se comptent sur les N derniers jours jusqu'à maintenant : un mois passé demande de les calculer sur une plage, ce qui change `AcRuns` et `PelletRuns`. À faire à part, avec ses tests.

## 2026-11-29 : chronologie du chantier, rappel de séchage, fiche de pièce en PDF

Contexte : notes et séchage vivaient sur la fiche de pièce, loin de la chronologie ; le séchage ne rappelait rien.
Décision : la chronologie reprend `buildSiteJournal` (une sorte « Chantier »). Le rappel de séchage est une entrée du carnet d'entretien existant (nom `Séchage <pièce> : aller voir si c'est prêt`, 7, 14 ou 30 jours au choix, remplacée si elle existe déjà), donc il passe par les mêmes alertes et heures silencieuses. La fiche de pièce a son PDF sur le même flux de texte que le rapport.
Écarté : une durée de séchage proposée par Home (elle dépend de l'épaisseur et du matériau, que Home ne connaît pas) ; la photo sur les notes (dépendance et permission à valider).

## 2026-11-29 : structure des PDF et vérifications natives

Contexte : trois exports PDF de plus partagent l'assemblage du bilan ; le natif Android ne se teste pas ici.
Décision : un test unique parcourt chaque générateur avec beaucoup de texte et vérifie références, longueurs et nombre de pages. `docs/verification-android.md` liste ce qui se coche sur l'appareil (notification, widgets, tuile, raccourcis, permissions, Bluetooth).
Écarté : des seuils de conseil réglables de plus (rien n'indique qu'ils gênent) ; un test qui ouvre chaque entrée du menu (il demande tous les contrôleurs de l'appli, et les tests de parcours couvrent déjà les écrans principaux).

## 2026-11-29 : chauffage sur une plage de dates

Contexte : les heures de marche se comptaient seulement sur les N derniers jours jusqu'à maintenant.
Décision : `RunLog`, `PelletRuns` et `AcRuns` savent compter du jour A (compris) au jour B (exclu), avec les mêmes règles d'heures creuses. La dépense d'un mois n'est donnée que si le mois est fini et tient dans les 90 jours gardés : sinon la ligne manque du rapport, plutôt qu'un chiffre trop bas. Le bilan des saisons en PDF reprend `saisons.json` tel quel, sans recalcul.
Écarté : garder plus de 90 jours de marche (le fichier grossit, et les saisons gardées couvrent déjà la comparaison) ; un rapport de saison recalculé mois par mois (les mois de plus de 90 jours n'existent plus).

## 2026-11-29 : prévisions rangées pour le bilan du soir

Contexte : les prévisions restaient en mémoire, donc le service d'arrière-plan ne pouvait pas en parler dans ses notifications.
Décision : l'appli range les dernières prévisions dans `previsions.json` à chaque récupération (écriture sans fichier à moitié écrit, échec d'écriture sans conséquence). Le bilan du soir les lit : au-delà de 12 heures elles sont ignorées. Il ajoute « Demain : » avec le gel annoncé (c'est aussi l'alerte de la veille), la journée chaude et la nuit plus froide que d'habitude. Le service ne contacte toujours pas Open-Meteo : sans l'appli ouverte depuis plus de 12 heures, pas de conseil.
Écarté : une notification de gel à part (le bilan du soir la porte déjà, à l'heure réglée par Rémi) ; ajouter `previsions.json` à la sauvegarde (une prévision restaurée serait fausse) ; des seuils de fenêtre ouverte réglables (aucun signe que l'alerte gêne).
Limite : sans bilan du soir activé, aucun conseil n'est envoyé en notification.

## 2026-11-29 : budget de chantier par pièce

Contexte : les notes et le séchage disent ce qui a été fait dans une pièce, pas ce que ça a coûté.
Décision : des dépenses saisies à la main (objet, montant en euros, jour), rangées dans `budget-chantier.json` et dans la sauvegarde, avec un total par pièce sur la fiche et dans son PDF. Home ne connaît aucun prix : rien n'est estimé. Un montant nul, négatif ou illisible est refusé, une ligne abîmée du fichier est ignorée.
Écarté : un budget global de la maison (les totaux par pièce suffisent pour un devis) ; des catégories (plus de saisie pour peu de gain).

## 2026-11-29 : état des sauvegardes et restauration partielle

Contexte : rien ne disait depuis quand aucune sauvegarde n'avait été faite, et la restauration remplaçait tout.
Décision : la date de la dernière sauvegarde est rangée dans `derniere-sauvegarde.txt`, volontairement hors de la sauvegarde (elle décrirait l'appareil, pas les données). L'écran avertit après 30 jours ou sans sauvegarde, et liste les fichiers dont le contenu n'est pas du JSON. La restauration affiche les fichiers de la sauvegarde, tous cochés, et ne remplace que ceux qui restent cochés ; chaque fichier remplacé garde sa copie `.avant`.
Écarté : une notification de rappel (l'avertissement se voit dans l'écran où l'on agit, sans permission de plus) ; réparer un fichier illisible tout seul (on ne devine pas ce qu'il contenait).

## 2026-11-29 : budget prévu, nature et export du budget de chantier

Contexte : le budget de chantier ne montrait que ce qui était dépensé.
Décision : le même fichier `budget-chantier.json` (version 1) porte maintenant un budget prévu par pièce et la nature de chaque dépense (matériaux, main d'œuvre, autre) ; un fichier de l'ancien format se relit, ses dépenses sont « autre ». Les totaux par nature ne s'affichent que si plusieurs natures sont utilisées. L'export CSV (point-virgule, virgule décimale) couvre toutes les pièces. Le rapport PDF du mois reprend les dépenses datées du mois, par pièce.
Écarté : un budget prévu global (le reste se lit pièce par pièce) ; une nature obligatoire (la saisie reste rapide, « autre » par défaut).

## 2026-11-29 : rafraîchir la nuit et comparer les saisons

Contexte : les conseils de ventilation ne parlaient que d'humidité ; la comparaison de saisons existante ne porte que sur la dépense de chauffage.
Décision : le conseil de rafraîchissement vise une pièce à 24 °C ou plus et une heure entre 21 h et 7 h où l'air extérieur prévu est d'au moins 3 °C plus frais ; il ignore l'humidité et le vent. La comparaison de saisons d'une pièce se calcule sur les relevés gardés (jours d'au moins 12 relevés), du 1er octobre à hier contre la même durée un an avant, avec au moins 7 jours de chaque côté ; sans relevés de l'an dernier (archivés), rien ne s'affiche.
Écarté : lire `saisons.json` pour la comparaison (il garde la dépense et les heures, pas les températures par pièce) ; des seuils de fenêtre ouverte réglables (le réglage doit atteindre le service d'arrière-plan et les cinq appelants de `evaluateAlerts`, pour une alerte qui n'a pas gêné jusqu'ici).

## 2026-11-29 : parcours de la dépense de chantier, raccourci de pièce reporté

Contexte : les parcours de bout en bout couvraient la recherche, la visite guidée et le menu des pièces, pas la saisie sur une fiche.
Décision : un parcours ouvre l'appli entière, passe par le menu des pièces, la fiche du salon, saisit une dépense et revient à la liste. Le raccourci vers une pièce épinglée reste reporté : il demande un canal Flutter vers `ShortcutManager` et une ouverture directe de la fiche, que la CI ne vérifie pas (elle compile l'APK sans l'exécuter).
Écarté : écrire le code natif sans pouvoir l'essayer (une erreur casserait l'APK de toute la chaîne de branches).

## 2026-11-29 : budget de la maison et rappel de sauvegarde du dimanche

Contexte : le budget se lisait pièce par pièce, et l'avertissement de sauvegarde n'existait que dans l'écran dédié.
Décision : l'écran des pièces porte un total de la maison, somme des dépenses et des budgets prévus des pièces ; sans budget prévu, il ne donne que le dépensé. Le bilan du soir du dimanche reprend l'avertissement de sauvegarde, lu dans `derniere-sauvegarde.txt` par le service d'arrière-plan ; les autres soirs, rien, pour ne pas répéter.
Écarté : un budget global saisi à part (il se contredirait avec la somme des pièces) ; un rappel chaque soir (il serait vite ignoré).

## 2026-11-29 : raccourci d'une pièce épinglée

Contexte : le natif ne versionne pas `MainActivity` (recréée par `flutter create`), donc pas de canal Flutter vers Android pour demander l'épinglage.
Décision : l'appli envoie `home-pin:///<nom>` avec `url_launcher` ; l'activité native `PinRoomActivity` demande l'épinglage à Android, qui fait confirmer l'utilisateur. Le raccourci ouvre `home:///piece/<nom>` ; Flutter donne ce lien comme route de démarrage, lue à part (`initialRoute` reste « / ») et via `didPushRouteInformation` quand l'appli est ouverte. Une pièce inconnue n'ouvre rien.
Écarté : un canal natif écrit dans `MainActivity` (fichier recréé à chaque `flutter create`) ; un raccourci statique par pièce (la liste des pièces change).
Limite : `PinRoomActivity` est exportée pour recevoir le lien : une autre appli peut déclencher la même demande, que seule la confirmation de l'utilisateur fait aboutir. La CI compile l'APK mais n'exécute pas ce chemin : voir `docs/verification-android.md`.

## 2026-11-29 : dépenses de chantier échangées avec Atelier

Contexte : Atelier gère déjà le chantier (dépenses, tickets) ; refaire la même chose dans Home aurait créé deux sources.
Décision : un fichier JSON commun `chantier-depenses` v1, identifiants stables, préfixe `home:` / `atelier:` selon l'origine, et chaque côté n'exporte que ce qu'il a saisi. Reprendre un fichier deux fois n'ajoute rien. Les dépenses sans pièce arrivent sous « Atelier ». Le budget prévu par pièce reste à Home.
Écarté : une synchronisation réseau (données sur le téléphone seulement) ; une base partagée (les deux applis sont indépendantes) ; renvoyer tout ce qu'on connaît (boucle d'écho).

## 2026-11-29 : accueil, capteurs et réglages en onglets

Contexte : l'appli s'ouvrait sur la liste des capteurs, la météo était introuvable, et « À propos » mélangeait la description (version, rapport) et des réglages.
Décision : barre du bas à trois onglets, démarrage sur l'accueil. Les réglages (service, échange, accès, journaux) vont dans l'onglet Réglages, construit à la première visite ; « À propos » s'y ouvre et ne garde que la description. Les capteurs gardent leur écran et leur menu « Plus » tels quels : les déplacer vers l'accueil et d'autres onglets se fait par lots.
Écarté : un écran de démarrage au choix dans cette étape (l'accueil suffit, à reprendre si besoin) ; tout refaire d'un coup (trop de tests de parcours à rejouer en une fois).

## 2026-11-29 : accueil réglable, saint du jour et soleil sans réseau

Contexte : l'accueil montrait deux blocs fixes ; Rémi veut choisir son contenu et y voir le soleil et le saint du jour.
Décision : l'accueil est une liste de blocs (météo, soleil, saint, maison) que l'utilisateur montre, cache et réordonne ; le choix est dans `accueil.json`, repris par la sauvegarde. Le soleil se calcule avec `sun_times.dart` (déjà utilisé par le thème horaire) sur la position de la maison, sans réseau ; le schéma se redessine chaque minute. Le saint du jour vient d'un tableau fixe du calendrier catholique en France (`saints_data.dart`) ; Pâques est calculé par l'algorithme de Meeus, les fêtes mobiles s'en déduisent.
Écarté : un service en ligne pour le saint ou le soleil (données sur le téléphone seulement) ; glisser-déposer pour l'ordre (des flèches se testent mieux et se manient d'une main).

## 2026-11-29 : seuils de fenêtre dans un fichier à part

Contexte : la détection d'une fenêtre ouverte avait trois seuils fixes ; Rémi veut les régler.
Décision : `fenetres.json` et un contrôleur à part, pas dans les réglages du plan (cinq copies de ces réglages à garder d'accord). Les écrans lisent les seuils en vigueur (`activeWindowRules`), le service d'arrière-plan relit le fichier à chaque tour. Valeurs hors bornes : retour à la valeur de départ.
Écarté : un réglage par pièce (aucun besoin exprimé) ; entrer dans `PlanSettings` (touche cinq appelants pour un réglage sans lien avec le plan).

## 2026-11-29 : blocs supplémentaires de l'accueil, à la demande

Contexte : l'accueil réglable pouvait montrer plus que météo, soleil, saint et chiffres de la maison.
Décision : quatre blocs de plus (alertes, poêle, budget du chantier, pièces) branchés sur les contrôleurs existants, sans nouvelle donnée ni nouveau calcul. Ils ne sont pas montrés au départ : l'accueil reste léger et chacun ajoute ce qu'il veut. Une pastille de pièce passe par la même demande que le raccourci épinglé (`RoomRequest`), donc la fiche s'ouvre par-dessus l'accueil.
Écarté : tout montrer d'office (accueil long à parcourir) ; la climatisation dans le bloc poêle (état multiple par appareil, à traiter à part).

## 2026-11-29 : photo sur les notes, appareil photo du système

Contexte : Rémi veut garder une photo avec une note de chantier (mur ouvert, tableau électrique).
Décision : `image_picker` en mode appareil photo, qui passe par l'application photo du système : aucune permission à déclarer, donc rien de plus dans le manifeste. La photo est copiée sous un nom à nous (`note-<horodatage>.jpg`) dans `photos/`, l'original temporaire est retiré. Le nom seul est rangé dans `notes.json` et ne peut pas sortir du dossier (`isPhotoName`). Une photo abandonnée ou une note supprimée efface le fichier.
Écarté : la galerie (il faudrait lire les photos de l'utilisateur) ; mettre les images dans la sauvegarde JSON (fichier trop lourd, à reprendre en archive si besoin).

## 2026-11-29 : onglets Pièces et Chauffage, démarrage au choix

Contexte : les pièces et le chauffage restaient cachés dans le menu « Plus » des capteurs ; Rémi veut les atteindre d'un toucher et choisir l'écran d'ouverture.
Décision : deux onglets de plus, présents seulement si l'appli a de quoi les remplir (maison, ou clim ou poêle), construits à la première visite. Le menu « Plus » garde ses entrées, rien n'est déplacé. L'onglet Chauffage est un point d'entrée vers les écrans existants (clims, poêle, pilotage), pas un nouvel écran de réglages. Le choix de démarrage vit dans `accueil.json` avec les blocs, donc repris par la sauvegarde ; un onglet absent ramène à l'accueil. L'ordre des onglets sert aussi d'index (`StartScreen`), ce qui garde `startTab: 1` = capteurs pour les tests existants.
Écarté : retirer les entrées du menu « Plus » (deux chemins valent mieux qu'un tant que l'usage n'est pas tranché) ; un réglage de démarrage dans l'onglet Réglages (le choix suit le réglage de l'accueil, déjà ouvert par l'icône d'options).

## 2026-11-29 : dérive d'un capteur jugée sur l'écart avec un voisin

Contexte : un capteur qui se décalait lentement (pile, boîtier) ne déclenchait aucune alerte, ni muet ni figé.
Décision : dans une pièce qui a au moins deux capteurs, l'écart de chacun avec le premier (par nom) est mesuré sur les 3 derniers jours puis sur les 4 jours d'avant ; un changement de 1 °C ou de 8 points d'humidité signale une dérive. Il faut 12 paires de relevés (à moins de 10 minutes l'une de l'autre) dans chaque période, sinon pas de verdict. C'est une alerte comme les autres (clé `capteur|drift`, niveau information, réglable), évaluée par `evaluateAlerts` avec la pièce de chaque capteur.
Écarté : comparer à la météo ou à une valeur absolue (rien ne dit laquelle des deux mesures est juste) ; juger un capteur seul dans sa pièce (pas de référence). Si c'est le premier capteur qui dérive, les autres sont signalés contre lui : le message nomme le voisin pour que l'on sache lequel vérifier.

## 2026-11-29 : rappel d'entretien selon les heures de marche du poêle

Contexte : un poêle à pellets s'encrasse avec l'usage, pas avec le calendrier : un cendrier se vide après tant d'heures de marche, qu'on chauffe tout l'hiver ou presque pas.
Décision : un rappel gagne une option `heures` (à la place de `jours`) dans `rappels.json`, comptée sur le journal de marche existant (`marche-poele.json`). L'échéance se calcule depuis le lendemain du jour de l'entretien, car le journal range la marche par jour et non par heure ; on sous-compte donc au plus une journée. Le service d'arrière-plan lit le même journal pour l'alerte, qui reste une alerte d'entretien comme les autres. Sans journal de marche, un rappel d'usage n'est jamais échu.
Écarté : un type de rappel à part avec son fichier (deux listes, deux écrans pour une même idée) ; compter les pellets consommés (le débit est une saisie de l'utilisateur, les heures sont mesurées). Le journal ne garde que 90 jours : un intervalle de plus de 90 jours de marche ne se mesure pas, ce qui couvre les entretiens d'un poêle (quelques dizaines d'heures).

## 2026-11-29 : bilan annuel, chauffage partiel assumé

Contexte : le rapport PDF s'arrêtait au mois ; Rémi veut une vue de l'année (pièces, chantier, chauffage).
Décision : un bilan par année civile, calculé comme le rapport mensuel directement sur les relevés (mêmes pièces, mêmes notes) avec le mois le plus chaud et le plus froid de chaque pièce. Le chauffage est la somme des mois que `monthHeating` sait chiffrer ; comme l'appli ne garde que 90 jours de marche, le PDF écrit « N mois sur 12 chiffrés » plutôt qu'un total trop bas présenté comme complet. Le bouton vit dans son propre fichier (`rooms_year_pdf_button.dart`) pour ne pas alourdir l'écran des pièces ; on choisit l'année en cours ou l'une des trois d'avant.
Écarté : allonger le journal de marche au-delà de 90 jours dans ce lot (changement de format du fichier, à décider à part) ; reprendre les saisons de chauffe gardées (autre découpage, déjà dans son propre PDF).

## 2026-11-29 : devis joint à une dépense, sans ouvrir de fichier ni demander de permission

Contexte : le devis d'un artisan (PDF) se perd dans les mails ; Rémi veut le retrouver avec la dépense.
Décision : le sélecteur de fichiers du système (déjà utilisé pour les imports) donne le fichier, copié sous un nom à nous (`devis-<horodatage>.pdf|jpg|png`) dans `devis/` ; seul ce nom est rangé dans `budget-chantier.json` et il ne peut pas sortir du dossier (`isQuoteName`). Ouvrir un PDF demanderait une visionneuse et un fournisseur de fichiers : on propose plutôt d'enregistrer une copie là où le téléphone sait l'ouvrir. Dix méga-octets au plus, trois types acceptés. Le devis s'efface avec sa dépense ou si la saisie est annulée.
Écarté : afficher les PDF dans l'appli (dépendance de plus) ; mettre le nom du devis dans l'échange avec Atelier (le fichier n'existe pas de l'autre côté) ; compresser ou numériser (hors sujet).

## 2026-11-29 : simulation d'un arrêt du chauffage, projection linéaire assumée

Contexte : savoir combien de temps tient la chaleur d'une pièce, par exemple avant de couper la nuit ou en partant.
Décision : projection linéaire avec la vitesse de refroidissement moyenne déjà mesurée par `coolingRate` (relevés des 30 derniers jours, épisodes où la pièce ne fait que descendre), sur le capteur de la pièce qui a le plus de relevés : des capteurs mêlés feraient remonter la courbe et fausseraient la vitesse. Pas de projection sans relevé de moins de 90 minutes ni sans baisse mesurée ; au-delà de 48 h on écrit « plus de deux jours ». La note sous le résultat donne la vitesse utilisée et dit que le froid dehors, le vent ou le soleil la changent.
Écarté : un modèle exponentiel avec la température extérieure (il faudrait en estimer deux paramètres sur peu de données, pour une précision qu'on ne saurait pas vérifier) ; une simulation du réchauffement (la puissance du chauffage n'est pas connue).


## 2026-11-30 : courses par pièce, calculées par Atelier et seulement lues par Home

Contexte : Atelier sait quelles quantités chaque pièce demande ; Home sait ce qui est déjà acheté.
Décision : Atelier ajoute `shopping` à son fichier d'échange avec des identifiants `atelier:<pièce>:<article>`. Home met à jour par identifiant et garde l'état « acheté ». La liste vit dans son propre fichier, pas dans le budget.
Écarté : que Home recalcule les quantités (il ne connaît ni les pièces en détail ni les prix) ; mêler les courses aux dépenses (une course n'est pas encore une dépense).

## 2026-11-30 : diagnostiquer un module qui répond 403 avant de coder la clé

Contexte : la recherche trouve les clims mais l'ajout échoue en 403 sur `/common/basic_info`. Les sources publiques décrivent le protocole des modules à clé (HTTPS, jeton) sans que le modèle de Rémi soit connu, et le journal ne disait rien de plus que le code.
Décision : noter dans le journal ce que le module répond (en-têtes utiles, début de réponse masqué, ports 80 et 443 par simple connexion, code de `/dsiot/multireq`), et nommer le 403 pour l'utilisateur. Rien d'autre n'est envoyé qu'au module.
Écarté : coder tout de suite l'HTTPS à clé (certificat auto-signé à accepter, clé à saisir, enregistrement non vérifié, et la règle « HTTP sur réseau privé » du projet à changer) sans savoir si le module est de ce type ou a l'API récente.

## 2026-11-30 : piloter les clims par le cloud Onecta quand le local est fermé

Contexte : les modules BRP069B4x de Rémi, en micrologiciel 4_2_303, répondent 403 sur l'ancienne API et sur `/dsiot/multireq`, et seul le port 80 est ouvert. Il n'y a pas de clé à saisir côté module.
Décision : un second chemin, l'API cloud Onecta de Daikin, en OAuth2 (code d'autorisation) avec l'application que l'utilisateur crée lui-même sur le portail développeur. L'identifiant et le secret se saisissent dans l'appli et restent dans `onecta.json`, privé, hors sauvegarde et hors échange. Retour de connexion par `fr.remiverhaeghe.home://oauth`, accepté seulement s'il porte le `state` gardé sur le disque. Seuls les deux serveurs Daikin Europe sont appelés. Le quota de 200 requêtes par jour est compté : lecture à la demande, 15 minutes d'écart, arrêt des lectures à 170 et des commandes à 195.
Écarté : sonder le local en boucle (impasse constatée) ; un identifiant et un secret intégrés à l'appli (ils seraient publics et partagés) ; une lecture périodique en arrière-plan (elle viderait le quota) ; la mise à jour du micrologiciel depuis Home (Daikin la pousse par son cloud, sans retour arrière).

## 2026-12-03 : état Onecta gardé sur le disque, écart de lecture à 60 minutes

Contexte : le quota de 200 requêtes par jour inquiète Rémi à terme, avec des lectures et des commandes tous les jours ; 15 minutes d'écart permettaient jusqu'à une lecture par ouverture de l'écran.
Décision : le dernier état lu est rangé dans `onecta.json` et montré tout de suite ; l'écart avant une lecture automatique se règle (15, 30, 60, 120 minutes), 60 par défaut ; le bouton « Relire l'état » force. Le compteur continue de couper les lectures à 170 et les commandes à 195.
Écarté : une lecture périodique en arrière-plan (elle viderait le quota seule) ; ne plus compter le renouvellement du jeton (son décompte chez Daikin n'est pas établi, on reste prudent).

## 2026-12-03 : sondes Onecta rangées à chaque lecture, commandes sans redite

Contexte : chaque lecture Onecta coûte une requête du quota ; la température de pièce qu'elle ramène était jetée. Allumer une clim à 21 °C en mode chauffage coûtait trois commandes même quand le mode ou la consigne étaient déjà bons.
Décision : une lecture réussie rappelle `onRead`, qui range la température de pièce de chaque unité en ligne dans `sondes.json` (identifiant `onecta:<appareil>/<unité>`), sans requête de plus. `OnectaController.apply` compare à l'état connu et n'envoie que la marche, le mode ou la consigne qui diffèrent, et s'arrête à la première commande refusée.
Écarté : une lecture dédiée aux sondes (elle consommerait le quota pour rien) ; regrouper plusieurs caractéristiques dans une requête (l'API Onecta n'en offre pas).
## 2026-12-03 : conditions dehors lues dans une seconde requête, gardées en mémoire

Contexte : le bloc Dehors ne montrait que température et humidité, tirées de l'archive horaire.
Décision : une requête `current` + `daily` vers le même serveur Open-Meteo, avec les seules coordonnées de la maison, faite avec la récupération horaire. Les conditions restent en mémoire (elles se périment vite) ; en cas d'échec, les dernières restent et l'archive n'est pas touchée. L'écart avec dedans compare les humidités absolues, seules comparables entre deux températures, avec un seuil d'1 g/m³ sous lequel l'aération ne change rien.
Écarté : agrandir l'archive horaire avec ces champs (elle sert aux courbes et au CSV, qui n'en ont pas besoin) ; un conseil d'aération chiffré (le projet en a déjà un, plus complet, dans les alertes).
## 2026-12-03 : fermer l'écoute du capteur dans tous les cas

Contexte : le journal du 3 décembre montrait des tours ratés d'affilée sur trois capteurs (131 à 135) pendant que l'actualisation à l'ouverture de l'appli les lisait, et la même ligne de connexion répétée 25 fois. `live(id).first.timeout(d)` ne ferme pas l'écoute quand le délai passe : la connexion reste ouverte, et un TP357 n'en accepte qu'une.
Décision : `firstWithin` écoute, attend la première valeur et ferme l'écoute dans tous les cas (valeur, erreur, fin, délai) ; la recherche passe par `collectWithin`, bornée en durée totale (`Stream.timeout` ne mesure que le silence entre deux valeurs). Le journal regroupe les lignes identiques consécutives. C'est une cause probable, pas démontrée : le journal des prochains jours dira si les tours manqués d'affilée disparaissent.
Écarté : espacer les essais ou allonger les délais sans toucher à la fuite (cela masquerait le défaut).

## 2026-12-03 : préchauffage mesuré dans le plan (lot BE)

Le plan chauffait à la plage de confort, la pièce n'était donc chaude qu'après. `evaluatePlan` passe maintenant au confort dès que l'heure de chauffe de `heatingStart` est atteinte (temps de montée médian mesuré dans la pièce, au plus 3 h). Sans montée mesurée, le planning est suivi tel quel : aucune avance inventée. Pas de réglage : l'avance se déduit des relevés. Écarté : un interrupteur de plus, et une avance fixe par pièce.

## 2026-12-03 : boutons de notification par la boîte aux lettres native

Contexte : Rémi oublie d'éteindre les clims quand une fenêtre reste ouverte ; la notification de l'alerte ne propose rien.
Décision : les notifications d'alerte reçoivent un bouton selon leur type (`alertButtons`). Le geste passe par le même chemin que le bouton « Absent » du service : une ligne dans `commandes_natives.jsonl`, lue au tour suivant du plan (au plus quelques minutes) ou à l'ouverture de l'appli. « Éteindre les clims » relit d'abord les clims locales puis éteint celles qui marchent, et coupe celles du compte Onecta allumées d'après le dernier état connu. « Me rappeler d'aérer » règle seulement le rappel de fin d'aération, sans ouvrir les Velux (ce serait une requête réseau de plus dans un isolat sans appli).
Écarté : exécuter la commande dans la réponse du bouton (un isolat sans contrôleurs, sans verrou de lecture seule ni journal des commandes) ; un bouton pour chaque alerte (le gel ou un capteur muet n'ont pas de geste utile).

## 2026-12-03 : lecture Onecta en arrière-plan, bornée à deux heures et aux clims allumées

Contexte : le cloud Onecta n'était lu qu'à l'ouverture de l'écran ; appli fermée, les heures de marche des clims restaient inconnues (estimation à trois heures de tolérance).
Décision : le service d'arrière-plan appelle `OnectaController.refreshIfActive` à chaque tour du plan. Elle ne lit que si le dernier état connu montre une clim en ligne allumée, et au plus toutes les deux heures : douze requêtes par jour au plus, loin des 170 qui arrêtent les lectures. Une clim allumée par un autre moyen (appli Daikin, télécommande) n'est donc vue qu'à la prochaine ouverture de l'écran.
Écarté : une lecture à chaque tour (96 requêtes par jour par tranche de 15 minutes) ; une lecture même sans clim allumée (elle ne sert à rien tant que rien ne marche).

## 2026-12-03 : écart clim / capteurs de la pièce calculé sur sept jours

Contexte : le thermostat d'une clim réagit à sa propre sonde, placée près de la bouche de soufflage ; Rémi voulait savoir de combien elle s'écarte de l'air de la pièce.
Décision : `climOffsets` compare chaque sonde de clim rangée dans une pièce aux capteurs de cette pièce (hors capteurs près d'une source de chaleur) avec `meanGap`, la fonction de la dérive des capteurs, sur 7 jours et au moins 12 paires de relevés proches ; le décalage saisi pour chaque position est pris en compte. Rien n'est affiché sous 0,5 °C. Le compteur de requêtes Onecta passe dans le journal détaillé plutôt que dans un nouveau paramètre du rapport de problème, qui reprend déjà ce journal.
Écarté : une alerte automatique (le biais d'une clim est normal et varie avec le mode) ; un paramètre de plus à travers trois écrans pour le rapport.
## 2026-12-03 : heures de marche des clims Onecta, estimées avec trois heures de tolérance

Contexte : Rémi veut connaître le temps de marche des clims pour chiffrer leur coût. Le suivi existant compte la marche entre deux lectures de 15 minutes au plus ; le cloud Onecta n'est lu qu'à l'ouverture de l'écran (quota de 200 requêtes par jour), jamais en boucle.
Décision : les clims Onecta rejoignent `AcRuns` sous l'identifiant `onecta:<appareil>/<unité>`, via `AcController.recordCloud`, à chaque lecture et après chaque commande acceptée. L'écart toléré passe à trois heures pour elles (`onectaRunGap`). `reportUnits` ajoute ces unités aux clims locales pour les rapports et les coûts ; les commandes et lectures restent sur `units`. Les heures sont une estimation : une clim allumée à deux relevés consécutifs est supposée avoir marché entre les deux.
Écarté : une lecture périodique pour mesurer plus finement (elle viderait le quota) ; chercher la consommation réelle chez Daikin (non établi pour ce compte : à vérifier sur les données réelles du compte avant de l'utiliser).
## 2026-12-03 : effort de lecture réduit pour un capteur muet

Contexte : le journal montrait 240 s de connexion sur 300 s, tous les 5 minutes, pour des capteurs muets depuis des heures. Cela use la batterie du téléphone et multiplie les occasions de collision avec la lecture de l'appli.
Décision : à partir de 3 tours manqués d'affilée, un capteur n'a plus qu'un essai de 20 s et pas de reprise rapide ; le premier tour réussi rend la patience complète. L'état du Bluetooth est noté au début de chaque tour.
Écarté : lire l'historique mémorisé dans le capteur pour combler les trous (le protocole du TP357S n'est pas décodé : seule la mesure en direct est lue) ; suspendre le service quand l'appli est ouverte (la collision n'a été vue qu'une fois dans ce journal, et le fichier de verrou à deux sens demanderait plus de code que le risque ne vaut).
## 2026-12-03 : un onglet Menu à tuiles à la place du menu « Plus » et de l'onglet Réglages

Contexte : 26 écrans vivaient dans une liste déroulante au bout de la barre des capteurs, difficile à parcourir, en plus d'une barre du bas à cinq onglets dont Réglages.
Décision : le cinquième onglet devient « Menu » : une page de tuiles par famille avec une recherche accent-insensible (celle de `searchMatches`). Les Réglages sont la première tuile. Les entrées gardent leur construction dans `SensorsScreen` (elles dépendent de ses contrôleurs), qui expose `menuHub`. Le raccourci de la barre des capteurs ouvre le même menu, sans la tuile Réglages. `StartScreen.settings` garde sa position (4) et désigne désormais le Menu, pour ne pas casser le réglage de démarrage déjà rangé.
Écarté : un tiroir latéral (un geste de plus sur la plupart des écrans, et la même liste longue) ; déplacer les entrées hors de `SensorsScreen` (refonte plus large, sans gain pour l'utilisateur).

## 2026-12-03 : heures creuses du plan, avance bornée à une heure (lot BE)

Le plan réutilise la plage d'heures creuses déjà réglée avec le coût du chauffage (`marche-clims.json`), sans second réglage. Quand elle se termine au plus une heure avant l'heure de chauffe calculée, la clim chauffe pendant les minutes qui précèdent cette fin : la pièce est chaude à la fin de la plage, au tarif réduit. Au-delà d'une heure, rien ne change : la pièce perdrait en attendant plus que le tarif ne fait gagner. Écarté : un second réglage de plage, qui aurait pu différer du premier.

## 2026-12-03 : le plan pilote aussi les clims du cloud Daikin (lot BE)

Une clim Onecta est vue comme une clim locale : son adresse dans les pièces du plan est son identifiant de sonde (`onecta:appareil/unité`), sa température de pièce vient du journal des sondes, et `evaluatePlan` décide comme pour le réseau de la maison (planning, hors-gel, coups de chaud, préchauffage, heures creuses). Les décisions repartent en commandes Onecta par `OnectaController.apply`, qui n'envoie que ce qui change et respecte le plafond de 200 requêtes par jour. Le plan ne commande que les clims qui ont une pièce réglée, et pas de fenêtre ouverte ni de règles de seuil : elles demandent une mesure rapprochée que le cloud ne donne pas. Une mesure de plus de 2 h 30 ne compte pas. Écarté : relire le cloud à chaque passage, qui viderait le quota.

## 2026-12-03 : scénarios télétravail demain et invités (lot BE)

Deux scénarios s'ajoutent aux puces de Plan sans nouvelle notion : « Télétravail demain » bascule le calendrier du lendemain (même réglage que « Télétravail aujourd'hui »), et « Invités ce soir » pose un coup de chaud « invités » (déjà connu) sur les pièces cochées, au confort au moins, jusqu'à 23 h 30 (deux heures au minimum). Le planning reprend ensuite tout seul. Écarté : « absent ce soir », que le départ avec retour le lendemain couvre déjà.
## 2026-12-04 : le diagnostic du froid ne dit que ce que les relevés prouvent

Contexte : la fiche d'un capteur montrait des chiffres, pas une explication.
Décision : `whyCold` ne retient une cause que si une mesure la fonde (chute en cours, dehors à moins de 8 °C de la pièce, refroidissement 1,5 fois plus rapide que la moyenne des autres pièces, chauffe médiane d'au moins 90 min). Sans cause nette, la section le dit et renvoie au réglage du chauffage. Aucune consigne ni état de clim n'entre dans le calcul : la section vit sur la fiche du capteur, qui ne les a pas.
Écarté : deviner un chauffage éteint sans le savoir ; brancher le plan et les clims sur la fiche (couplage lourd pour un gain incertain).
## 2026-12-07 : alerte moisissure calculée sur 7 jours, éteinte dès que la pièce sèche

Contexte : l'alerte d'humidité ne dit que l'instant ; le risque de moisissure vient de la durée.
Décision : `AlertKind.mold` réutilise `moldRiskHours` (24 h) et `comfortHours` sur 7 jours. Elle s'éteint quand la dernière mesure repasse 5 points sous le seuil, sinon elle resterait affichée une semaine après l'aération. Niveau information, capteurs extérieurs exclus.
Écarté : un seuil de durée réglable (aucun besoin exprimé) ; garder l'alerte pendant tout l'historique (bruit).

## 2026-12-04 : chercher la pile du TP357 avant de l'afficher

Les outils libres sur lesquels repose le décodage du TP357 ne documentent pas de niveau de pile, et rien dans Home ne dit où il se trouve. Plutôt que d'afficher un chiffre deviné, le journal détaillé note maintenant les services du capteur (dont le « Battery Service » standard) et les octets de chaque trame. Dès que le journal montre où est la pile, on la décode et on l'affiche sur la carte. Écarté : lire un octet au hasard, qui afficherait un faux niveau.
## 2026-12-04 : un capteur muet n'est signalé qu'une fois par demi-journée

Un capteur en limite de portée parle puis se tait : chaque silence d'une heure suivant un relevé était une nouvelle alerte, donc une notification avec son. Une alerte « capteur muet » déjà signalée pour un capteur ne l'est plus pendant 12 heures, même si le capteur a parlé entre-temps. L'alerte reste visible dans l'appli ; seule la notification est retenue. Écarté : allonger le seuil d'une heure, qui retarderait aussi un vrai capteur à plat.
## 2026-12-04 : un seul écran Climatisations pour le réseau et le compte Daikin

Il y avait deux entrées, « Climatisations » (modules du réseau de la maison, ajoutés par adresse) et « Compte Daikin Onecta », et on ne pouvait pas ajouter une clim du compte depuis la première. L'écran Climatisations montre maintenant les clims de la maison puis celles du compte, et « Ajouter » propose deux voies : par adresse, ou avec le compte Daikin. L'entrée « Compte Daikin Onecta » du menu Chauffage disparaît ; l'écran du compte (identifiants, connexion, quota) s'ouvre depuis cet écran. Écarté : fusionner aussi les cartes : une clim du cloud n'a ni le même état ni les mêmes commandes qu'un module local.
## 2026-12-03 : le chauffage du mois part vers Atelier comme une dépense (lot BE)

Atelier doit pouvoir compter le chauffage dans le coût d'un chantier. Plutôt que d'ajouter un bloc au format et du code des deux côtés, Home écrit le chauffage du dernier mois entier comme une dépense `home:chauffage:AAAA-MM` (autre, pièce « Chauffage », libellé « estimation » avec les heures de marche). Elle se reprend comme toute dépense, une seule fois par mois. Pas de coût sans puissance et prix saisis. Écarté : un bloc `heating` dédié, qu'Atelier aurait dû apprendre à lire et afficher ; on y reviendra si le détail par clim est voulu.

## 2026-12-03 : la sauvegarde couvre les réglages du service (lot BE)

L'archive automatique de la semaine existait déjà (quatre gardées, relue après écriture) et couvrait la maison, les sondes et les réglages du plan. Elle oubliait les fichiers du service d'arrière-plan et quelques réglages : capteurs suivis, niveaux d'alerte, rappels, réglages d'aération, saisons, courses du chantier. Ils entrent dans `backupFileNames`, donc dans l'archive et la restauration. `onecta.json` (identifiant, secret, jetons) et `verrou.json` restent dehors, un test le garantit.
## 2026-12-04 : menu rangé par usage, en cinq familles

Contexte : « Maison et analyses » mêlait des écrans de maison et des rapports, « Outils et journaux » rassemblait des réglages d'affichage, de l'aide et du diagnostic.
Décision : Maison (pièces, widget, maison, calendrier, chantier, entretien), Chauffage et commandes (pilotage d'abord, clims, poêle, garage, Velux, historique des commandes), Analyses et conseils (prévisions, comparaison, chronologie, santé du relevé), Données et sauvegardes, Appli et affichage (affichage mural, affichage, rappels, visite, test, à propos). La recherche reprend les mêmes entrées : seul le rangement change.
Écarté : garder les quatre familles et trier dedans (la liste « Maison » restait un fourre-tout) ; une rangée de favoris (à reprendre après la fusion des écrans proches).
## 2026-12-04 : la tendance de l'accueil vit dans le bloc maison, sans nouveau bloc

Contexte : l'accueil donnait l'instant, pas le sens de l'évolution.
Décision : une ligne sous les chiffres de la maison, calculée par `houseWeekTrend` (moyenne des capteurs d'intérieur sur 7 jours, écart avec les 7 jours d'avant, via `periodChanges`). Pas de bloc de plus : elle suit le bloc maison, qui est déjà montré par défaut. Les relevés d'une pièce bien équipée pèsent plus que ceux d'une pièce à un seul capteur ; la ligne est un repère, pas une mesure de la maison.
Écarté : une moyenne par pièce avant de moyenner la maison (plus juste, mais plus de code pour une ligne d'accueil).
## 2026-12-04 : rapport hebdomadaire en PDF, du lundi au dimanche, sans choix de semaine

Contexte : le rapport mensuel existait, rien pour le rythme d'une semaine.
Décision : `buildWeeklyReport` couvre la dernière semaine terminée (le lundi, celle qui vient de finir) et ajoute l'écart de température moyenne avec la semaine d'avant, ce que le rapport mensuel ne donne pas. Un seul bouton, pas de boîte de choix : on veut presque toujours la dernière. Le chauffage et les dépenses restent dans le rapport mensuel, les clims ne gardant que quelques semaines de marche.
Écarté : généraliser `MonthlyReport` à une période quelconque (le rapport mensuel a ses tests et ses champs propres, la fusion aurait déplacé du code sans rien apporter).
## 2026-12-04 : bloc Climatisations de l'accueil sans pièce ni température

Contexte : l'accueil montrait le poêle mais pas les clims, alors qu'elles chauffent aussi.
Décision : un bloc `DashBlock.ac`, éteint au départ comme les autres blocs optionnels, qui lit les derniers réglages déjà tenus par `AcController` (aucune requête de plus, le quota Onecta n'est pas touché). Il liste les clims locales ; les unités du cloud n'y figurent pas encore.
Écarté : une lecture à l'ouverture de l'accueil (elle ralentirait l'écran et user le Wi-Fi des modules).

## 2026-12-04 : économiser les requêtes Onecta après commande et lecture

Contexte : 200 requêtes par jour ; Daikin met une à deux minutes à refléter une commande, une relecture immédiate rend l'ancien état.
Décision : `refreshWait` (2 min après une lecture, 3 min après une commande). La lecture, même forcée, est refusée dans les 3 min d'une commande ; le bouton manuel prévient au lieu d'envoyer. L'API Onecta n'a qu'une caractéristique par requête `PATCH` : « marche + mode + consigne » ne peut pas se regrouper, `apply` n'envoie déjà que ce qui diffère.
Écarté : désactiver le bouton (il ne se réactiverait pas sans rafraîchissement de l'écran).
## 2026-12-04 : même regroupement des appuis pour les clims locales et le mur

Contexte : chaque appui sur − ou + écrivait la consigne dans la clim, ce qui l'agite pour rien et fait clignoter l'affichage.
Décision : un widget commun `DebouncedSetpoint` (valeur montrée tout de suite, envoi 1,5 s après le dernier appui ou à la fermeture), utilisé par la carte de clim et l'écran mural. Onecta garde sa ligne propre, avec ses bornes et son pas par unité.
Écarté : fusionner les deux dans un seul widget, les bornes Onecta n'existent pas côté local.
## 2026-12-04 : consigne Onecta envoyée une fois après les appuis

Contexte : chaque appui de 0,5 °C envoyait une requête, et le compte Onecta est limité à 200 requêtes par jour.
Décision : `OnectaSetpointRow` garde la valeur visée en local et l'envoie deux secondes après le dernier appui, ou à la fermeture de l'écran. L'état connu n'est mis à jour qu'à l'envoi.
Écarté : un bouton « Appliquer » (un geste de plus à chaque réglage) ; un saut de 1 °C (perd la finesse du demi-degré).
## 2026-12-04 : moins de texte sur les cartes et le plan

Contexte : Rémi trouve l'appli chargée en texte.
Décision : on retire ce qui est déjà dit ailleurs (étage répété dans chaque carte alors que la section le porte) et on raccourcit les libellés, sans toucher aux fonctions.
Écarté : supprimer le conseil de buée, utile pour agir.
## 2026-12-04 : écrans proches réunis par onglets, sans réécrire leurs corps

Contexte : le menu comptait vingt entrées dont plusieurs parlaient du même sujet (commandes et chronologie, santé du relevé et entretien, garage et Velux).
Décision : `TabbedScreen` réunit des écrans existants sous une seule entrée. Chaque écran reçoit `embedded` et passe par `screenFrame` : sans barre à lui, ses actions (export, effacement) s'affichent en rangée au-dessus de son contenu. Les pièces du widget deviennent un bouton de l'écran Pièces, le seul à les concerner. Le bouton « apps » de l'écran Capteurs disparaît dans l'appli (`menuButton: false`), l'onglet Menu étant à un toucher ; l'écran seul le garde pour les tests.
Écarté : fusionner les corps des écrans (réécriture sans gain visible) ; retirer le bouton aussi de l'écran seul (il casserait les tests qui entrent par lui).
## 2026-12-04 : l'accueil par défaut donne l'état avant le décor

Contexte : l'accueil montrait la météo, le soleil et le saint, mais pas les alertes ni les clims, alors que c'est ce qu'on ouvre l'appli pour savoir.
Décision : deux blocs de plus, « Bandeau d'état » (`DashBlock.status`, alertes, clims allumées, poêle, tendance) et « Pièces froides » (`DashBlock.cold`, avec la cause de `whyCold` et un lien vers la fiche). Ordre de départ : état, météo, alertes, clims, maison, pièces froides, soleil, saint. Un réglage d'accueil déjà enregistré garde ses blocs : le nouvel ordre ne vaut que pour une installation neuve ou le bouton de remise à zéro.
Écarté : imposer le nouvel ordre aux réglages existants (l'utilisateur l'a peut-être choisi) ; compter les clims du cloud Onecta dans le bandeau (leur état ne se relit que sur demande, pour ne pas user le quota).

## 2026-12-04 : un seul menu pour les exports PDF des pièces

Contexte : quatre boutons PDF s'empilaient dans la barre de l'écran des pièces et tronquaient son titre.
Décision : un `PopupMenuButton` (clé `rooms-exports`) dont les entrées gardent les clés des anciens boutons. Les boutons de la semaine et de l'année deviennent des fonctions (`exportWeekPdf`, `exportYearPdf`) appelées par le menu ; leurs fichiers sont renommés en conséquence.
Écarté : garder les boutons en réduisant leurs icônes (la barre resterait chargée).
## 2026-12-04 : lecture Onecta d'arrière-plan espacée la nuit

Contexte : la lecture d'arrière-plan ne part déjà que si une clim est allumée, au plus toutes les deux heures ; la nuit, personne ne règle rien.
Décision : écart doublé entre 23 h et 6 h (heure locale), sans toucher à l'intervalle choisi dans l'appli ni à la lecture à l'ouverture de l'écran, qui doit rester fraîche.
Écarté : couper toute lecture la nuit (le plan perdrait l'état d'une clim restée allumée).
## 2026-12-04 : plan Onecta branché sur le service d'arrière-plan

Contexte : `tickOnecta` ne tournait que quand l'appli était ouverte ; les PR du plan Onecta, des heures creuses et des scénarios, empilées, avaient été fusionnées dans des branches intermédiaires et n'avaient pas rejoint `main`.
Décision : `PlanRunner` appelle `tickOnecta` après le plan des clims locales, avec le journal des sondes qu'il vient de remplir. Les requêtes passent par `OnectaController.apply`, donc par le budget du jour et les pauses après commande.
Écarté : un second planificateur séparé pour Onecta (deux horloges à garder cohérentes).

## 2026-12-04 : niveau de pile des TP357S, d'abord lire l'annonce

Contexte : le journal des capteurs montre l'absence du service de pile standard et un dernier octet de trame constant (`2c`) sur les quatre capteurs, donc pas un niveau de pile. Les décodeurs libres des ThermoPro (ESPHome `thermopro_ble`) lisent la pile dans les deux bits bas de l'octet qui suit l'humidité de l'annonce, par paliers 0, 50 et 100 %.
Décision : ne rien afficher tant que l'annonce d'un TP357S n'a pas été vue. Le journal détaillé écrit maintenant les octets annoncés ; le décodage et l'affichage viendront avec ces octets réels.
Écarté : décoder l'octet final de la trame de mesure (constant, rien ne dit que c'est la pile).
## 2026-12-04 : usages du coup de chaud selon la pièce, heure par roues

Contexte : le bouton « Douche, bain, lessive » s'affichait sur toutes les pièces, et le cadran d'horloge de Material est peu pratique pour régler une plage.
Décision : `isBathroom` reconnaît une salle de bain ou d'eau d'après son nom ; douche, bain et lessive n'y sont proposés que là, invité et enfant malade ailleurs. Le choix d'heure passe par deux roues (`chooseTimeWheel`, pas de cinq minutes).
Écarté : une case « salle d'eau » à cocher par pièce (le nom suffit pour l'instant, à revoir quand le plan de la maison portera le type des pièces).
## 2026-12-04 : plan de la maison en 2D par étage, vue isométrique ensuite

Contexte : Rémi veut une vue globale de la maison où poser capteurs, clims, poêle et Velux, et gérer chaque pièce, y compris un grand salon qui en contient plusieurs de chaque.
Décision : plan 2D par étage (pièces en rectangles, dimensions en millimètres), appareils existants posés par lien et position, vue isométrique en option plus tard. Spécification et lots P0 à P7 dans `docs/plan-maison.md`.
Écarté : une vraie 3D (lourde, longue à tester, peu utile pour poser des appareils) ; des murs tracés point par point (saisie trop longue) ; un plan importé en fond (pas de dimensions exploitables).

## 2026-12-04 : plan enregistré à part, tiré des pièces saisies

Contexte : les pièces existent déjà dans `maison.json` (`House.places`), le plan doit les reprendre sans les casser.
Décision : `plan-maison.json` est un fichier séparé ; tant qu'il n'existe pas, le plan se déduit des pièces saisies (`planFromHouse`) et ne s'écrit qu'à la première modification. La pièce est le nom partagé avec les capteurs ; la zone et la pièce d'un appareil se déduisent de sa position.
Écarté : fusionner le plan dans `maison.json` (migration risquée, fichier déjà lu par d'autres écrans) ; stocker la pièce dans chaque appareil (position et pièce pourraient diverger).

## 2026-12-04 : appareils du plan retrouvés par référence, jamais copiés

Contexte : le plan pose des appareils qui vivent déjà dans d'autres contrôleurs (capteurs, clims, poêle, relais).
Décision : le plan ne garde que type, référence et position (`PlacedDevice`) ; nom et état se relisent à chaque dessin dans les contrôleurs (`planDeviceInfos`). Un appareil dont la source a disparu reste visible, grisé, jusqu'à ce qu'on le retire. Les relais à impulsion (Velux, garage) n'ont pas d'état à montrer.
Écarté : copier nom et état dans `plan-maison.json` (périmé dès la première mesure) ; supprimer en silence l'appareil dont la source a disparu (perte de la position sans prévenir).

## 2026-12-04 : le plan commande par les contrôleurs existants

Contexte : le plan doit régler des appareils que les écrans actuels savent déjà piloter.
Décision : `PlanCommands` n'appelle que `AcController`, `OnectaController`, `PelletController` et `RelayController` ; budget Onecta, lecture seule, pauses entre deux appuis et confirmation d'un Velux ou du garage restent ceux des écrans d'origine. Une consigne passe par `DebouncedSetpoint` (un seul envoi par série d'appuis).
Écarté : un second chemin de commande propre au plan (deux règles de sécurité à garder identiques).

## 2026-12-04 : commandes de groupe prudentes

Contexte : un grand salon porte quatre clims, un poêle et deux Velux ; commander la pièce d'un coup ne doit rien déclencher de surprenant.
Décision : « Tout allumer » et la consigne commune ne visent que les clims à l'état connu ; « Tout éteindre » arrête aussi le poêle en marche ; les boutons Velux et garage ne sont jamais actionnés en groupe (pas de retour d'état, confirmation un par un). Un groupe s'envoie appareil après appareil, et le nombre de refus est affiché.
Écarté : allumer le poêle avec la pièce (un allumage ne se fait pas par surprise) ; envoyer en parallèle (le budget Onecta et les pauses de chaque contrôleur se contournent).

## 2026-12-04 : isométrie dessinée à la main, étages empilés

Contexte : Rémi voulait une vision « 3D » de la maison, le choix du plan 2D par étage laissait l'isométrique en option.
Décision : projection isométrique calculée dans `lib/logic/plan_iso.dart` (testée) et dessinée par un `CustomPainter` ; les étages sont empilés verticalement sans se recouvrir, murs bas pour voir l'intérieur, toucher d'une pièce retrouvé par inversion de la projection.
Écarté : un moteur 3D (dépendance lourde, aucun gain pour poser et régler des appareils) ; superposer les étages avec une vraie hauteur (l'étage haut cache le bas).

## 2026-12-04 : export du plan en image, pas en PDF

Contexte : lot P7 du plan, export et partage.
Décision : l'export est une image PNG de ce qui est affiché (étage à plat ou vue isométrique), prise sur le fond de l'écran par un `RepaintBoundary` et enregistrée par le même sélecteur de fichier que les autres exports. Le plan lui-même est déjà dans la sauvegarde (`plan-maison.json`).
Écarté : un PDF (il faudrait redessiner le plan avec une seconde chaîne de dessin à garder identique) ; un widget d'écran d'accueil sur le plan, reporté (P8) car il demande du code natif qui ne se vérifie que sur téléphone.

## 2026-12-04 : une liste de lieux qui propose sans imposer

Contexte : le nom de pièce est un texte libre (capteurs, plan) ; « Salon » et « salon » ou « Séjour » séparent des appareils de la même pièce.
Décision : une liste de lieux paramétrable (`lieux.json`, départ de douze pièces courantes) alimente les suggestions des deux saisies de pièce. Un nom absent reste permis et rejoint la liste ; le nom pris est celui de la liste, à la casse près. Renommer un lieu dans la liste le change sur les capteurs et sur le plan. Retirer un lieu ne touche ni capteurs ni pièces.
Écarté : n'accepter que les valeurs de la liste (bloque la saisie d'une pièce qui manque) ; stocker la liste dans `maison.json` (fichier lu par d'autres écrans, migration inutile).

## 2026-12-04 : la température d'une pièce du plan est la moyenne de ses capteurs

Contexte : le plan montre où sont les appareils, pas comment la maison se comporte ; la température se lit capteur par capteur.
Décision : un bouton colore chaque pièce d'après la moyenne des capteurs et des relevés Onecta posés dedans (`roomTemperatures`), sur une échelle fixe de 14 à 28 °C, du bleu à l'ambre. La valeur s'affiche sous le nom. Une pièce sans mesure garde sa couleur normale. Les clims locales ne comptent pas : leur relevé est celui de l'unité intérieure.
Écarté : une échelle calée sur les valeurs du moment (deux pièces proches paraîtraient opposées) ; une couleur par capteur (illisible dès qu'une pièce en compte plusieurs).
## 2026-12-04 : réponse Onecta affichée avant la confirmation

Contexte : entre l'appui et l'affichage, 5 à 10 secondes (jeton éventuel, connexion TLS neuve à chaque appel, puis l'aller-retour vers le cloud Daikin).
Décision : l'état affiché change au moment de l'appui et revient en arrière si Daikin refuse ; un seul client HTTP est gardé, connexion ouverte une minute. Le journal détaillé note déjà la durée de chaque appel (`commande … code 200 en N ms`) pour séparer le temps de Daikin du reste.
Écarté : relire l'état juste après la commande (Daikin met une à deux minutes à le refléter et la relecture coûte une requête du quota).

## 2026-12-04 : les scènes d'une pièce vivent dans la pièce

Contexte : les commandes de groupe règlent une pièce d'un coup, mais il faut les refaire à chaque fois (« Nuit », « Confort »).
Décision : une scène est un nom, marche ou arrêt et une consigne facultative, rangée dans `PlanRoom.scenes` donc dans `plan-maison.json` (renommer ou déplacer la pièce la garde, la sauvegarde l'inclut déjà). Six au plus par pièce ; même nom à la casse près = remplacement. Jouer une scène passe par `PlanCommands` : budget Onecta, lecture seule et verrou d'appui restent respectés.
Écarté : un fichier de scènes à part (renommage de pièce à propager, une sauvegarde de plus) ; des scènes avec Velux ou garage (un appui sans état ne se rejoue pas à l'aveugle).
## 2026-12-04 : un seul bouton pour les couleurs du plan

Contexte : la couleur de température du plan est en place ; l'humidité se lit de la même façon.
Décision : le bouton de couleur fait défiler température, humidité, aucune couleur, avec une échelle fixe par mode (14 à 28 °C, 30 à 70 %) et la même règle de moyenne par pièce (`roomHumidities`).
Écarté : un second bouton (la barre du haut est déjà pleine) ; une couleur combinée des deux mesures (illisible).
## 2026-12-04 : les textes à température passent le nombre déjà mis en forme

Contexte : le réglage °C ou °F existe, mais des textes traduits portaient « °C » dans le gabarit, donc ne pouvaient pas suivre.
Décision : le gabarit reçoit la valeur avec son unité (`Units.temp` ou `Units.tempCompact`, sans décimale inutile). Un écart (baisse, décalage) passe par `deltaFromCelsius`, sans le décalage de 32. On convertit par lots, les textes les plus visibles d'abord.
Écarté : un second gabarit par unité (deux fois plus de clés à tenir en français et en anglais).

## 2026-12-04 : le plan en miniature prend ses températures des capteurs rangés

Contexte : l'accueil devait montrer les pièces d'un coup d'œil ; le plan complet calcule la température d'une pièce d'après les appareils posés dessus, ce qui demande tous les contrôleurs.
Décision : la miniature lit la température de chaque pièce dans les capteurs rangés dans cette pièce (`roomStatuses`), comme le bloc des pièces et la carte des pièces froides. Le toucher ouvre le plan complet par `SensorsScreen.openHousePlan`, qui garde le branchement des appareils au même endroit que l'entrée du menu.
Écarté : reconstruire `PlanDeviceInfo` pour l'accueil (même résultat, trois fois plus de câblage).
## 2026-12-04 : capteurs, clims et poêle dans un seul onglet Appareils

Contexte : la barre du bas séparait Capteurs et Chauffage, et le menu gardait le reste ; trouver où régler une pièce demandait de savoir dans quel onglet chercher.
Décision : l'onglet Capteurs devient Appareils : les entrées vers les clims, le poêle et le pilotage se posent en tête de la liste des capteurs (`HeatingEntries`), sans second écran ni barre d'onglets imbriquée. L'onglet Chauffage disparaît ; Pièces devient Maison. Un réglage de démarrage « chauffage » déjà enregistré ouvre les appareils. Le menu sera réduit dans un lot suivant, avec les analyses déplacées là où elles servent.
Écarté : un onglet à deux pages (deux barres d'outils superposées, actions de recherche et de filtre à répartir) ; garder Chauffage et dupliquer les capteurs dedans.

## 2026-12-04 : les actions rapides de l'accueil réutilisent les commandes du plan

Contexte : Départ, Retour et Tout éteindre existaient sur l'écran Pilotage et sur le plan, pas à l'accueil.
Décision : un bloc d'accueil les reprend. Départ et Retour passent par des fonctions partagées (`leaveHome`, `backHome`, aussi appelées par l'écran Pilotage) ; Tout éteindre et les scènes passent par `PlanCommands`, donc budget Onecta, lecture seule et verrou d'appui restent respectés. Chaque bouton n'apparaît que si de quoi l'exécuter est branché.
Écarté : copier la section des scénarios du Pilotage (deux écrans à garder identiques) ; Velux et garage dans les actions rapides (un appui sans état ne se rejoue pas à l'aveugle).

## 2026-12-04 : « En marche » remplace le bloc Climatisations dans l'accueil de départ

Contexte : le bloc Climatisations listait toutes les clims, allumées ou non, sans rien permettre de régler, et ne disait rien du poêle.
Décision : un bloc `running` ne montre que ce qui chauffe (clims LAN, Onecta, poêle) avec la pièce et la consigne, réglable en − / + par `PlanCommands.setpoint` (pas de l'appareil, bornes des scènes, budget Onecta et lecture seule respectés). Le bloc Climatisations reste au choix dans le réglage.
Écarté : régler aussi l'allumage depuis ce bloc (Tout éteindre existe déjà dans les actions rapides) ; un second jeu de commandes propre à l'accueil.

## 2026-12-04 : « À surveiller » prend la place des alertes dans l'accueil de départ

Contexte : le bloc Alertes occupait une carte entière pour écrire « aucune alerte » la plupart du temps.
Décision : un bloc `attention` reprend les mêmes alertes, les plus graves d'abord (gel, puis humidité et capteur muet, puis conseils), repérées par une pastille, et disparaît quand il n'y en a pas. Le bloc Alertes reste au choix. Les piles faibles n'y sont pas : l'appli ne lit pas encore la batterie des capteurs.
Écarté : afficher les piles d'après une valeur supposée ; faire disparaître aussi le bloc Alertes (qui garde son message d'absence pour qui le veut).

## 2026-12-04 : le menu garde l'essentiel, le reste vit dans son onglet

Contexte : le menu empilait cinq familles d'écrans ; trouver où régler une pièce ou lire une analyse demandait de le parcourir.
Décision : avec les onglets, le menu ne garde que les réglages, les données et sauvegardes et l'appli (visite, essai, à propos). Prévisions, comparaison, chronologie et entretien des capteurs sont en tête de l'onglet Appareils ; les écrans de la maison (maison, lieux, plan, calendrier, journal du chantier) en tête de l'onglet Maison. La recherche continue de tout trouver. Sans onglets (écran des capteurs seul), le menu garde toutes ses familles.
Écarté : un second menu « Plus » (même défaut, un cran plus loin) ; supprimer des écrans.

## 2026-12-04 : les journaux ont un seul écran

Contexte : le journal des erreurs et le rapport vivaient dans À propos, les journaux de réglages et détaillé dans Réglages, les commandes dans la chronologie, les alertes sous les heures calmes ; le rapport de problème reprend déjà les erreurs et le détail, d'où des fichiers qui se recoupent.
Décision : un écran Journaux à onglets (erreurs avec le rapport, réglages, détail, commandes, alertes), ouvert depuis le menu, Réglages et À propos. Chaque onglet réutilise la vue existante, un onglet sans source n'apparaît pas. La chronologie de la maison garde son écran, sans l'onglet des commandes.
Écarté : fusionner les fichiers exportés (le rapport en est déjà la somme) ; retirer l'accès par les heures calmes (l'historique des alertes y garde son lien).
## 2026-12-04 : le ciel du schéma du soleil a ses propres couleurs

Contexte : le schéma du lever et du coucher reprenait les couleurs du thème (trait gris, disque de la teinte d'accent), peu parlant.
Décision : le schéma dessine un ciel aux couleurs fixes, identiques en thème clair et sombre (bleu le jour, orangé près du lever et du coucher, bleu nuit avec étoiles et lune), un soleil avec halo et rayons et un sol. Les heures et la durée du jour restent en texte sous le dessin, lisible par un lecteur d'écran.
Écarté : des couleurs du thème (le ciel ne se lit plus comme un ciel) ; une image fixe (ne suit pas l'heure).

## 2026-12-04 : un relevé interrompu est un épisode, pas N capteurs en erreur

Contexte : quand le Bluetooth ou le service s'arrête, chaque capteur suivi écrivait sa propre ligne au troisième tour manqué puis toutes les heures ; le journal se remplissait de lignes identiques sans dire pourquoi, et rien ne prévenait.
Décision : si tous les capteurs suivis sont muets au même tour, le service compte un épisode (début au dernier relevé réussi), écrit une ligne au troisième tour puis toutes les heures avec la durée et la cause probable déduite de l'état du Bluetooth et de l'exemption d'économie de batterie, une ligne à la reprise, et notifie après 2 h puis toutes les 6 h. Si seuls certains capteurs sont muets, une seule ligne les liste. La cause est une probabilité, pas un diagnostic : le texte dit « probable ».
Écarté : une notification dès le premier tour manqué (bruit pour un capteur hors de portée une minute) ; garder une ligne par capteur (illisible).

## 2026-12-04 : allumer une clim depuis l'accueil se fait à 21 °C

Contexte : le bloc « En marche » règle la consigne des appareils allumés, mais allumer une clim demandait d'ouvrir son écran, puis régler la consigne.
Décision : sous le bloc, une ligne par clim éteinte (locale ou Onecta) avec « Allumer à 21 °C » : mise en marche puis consigne par les mêmes commandes que le plan, donc budget Onecta et pauses inclus. La consigne de 21 °C est celle des scènes « chaud » du plan, pas un réglage de plus. Le poêle n'y figure pas : son allumage est lent et passe par son écran.
Écarté : un sélecteur de température dans le bloc (plus de gestes que d'écran de clim) ; reprendre la dernière consigne de la clim (souvent froide, hors saison).

## 2026-12-04 : l'écart de sonde est une information, pas une alerte

Contexte : la sonde d'une clim est près du plafond ; elle lit souvent plus chaud que la pièce et la clim coupe avant que la pièce ne soit à la consigne.
Décision : le bloc « En marche » écrit l'écart sous une clim allumée quand il atteint 3 °C (valeur de départ, `probeGapThreshold`), en comparant la sonde à la moyenne des capteurs de la même pièce (celle de la clim, par son capteur lié). Pas de notification : l'écart est constant et ne se corrige pas d'un geste.
Écarté : une alerte (bruit permanent pour une clim mal placée) ; corriger la consigne automatiquement (le réglage d'un décalage revient à l'utilisateur).

## 2026-12-04 : les conseils du jour sont calculés, pas écrits, par la logique

Contexte : le bilan du soir écrit déjà des phrases de conseil en français dans la logique (`tomorrowAdvice`), pratique pour une notification mais pas traduisible pour l'écran.
Décision : l'accueil a son propre calcul, `dayAdvice`, qui renvoie des conseils structurés (genre, jour, valeur) que l'écran met en phrases traduites et dans l'unité choisie. Il reprend les fonctions de l'écran des prévisions (`frostAhead`, `hotDaysAhead`, `preheatAdvice`), donc les mêmes seuils. Le bloc disparaît sans conseil. Il n'est pas ajouté aux accueils déjà personnalisés : les blocs sont rangés par nom, l'utilisateur l'active dans le réglage.
Écarté : réutiliser `tomorrowAdvice` (phrases en français figées, demain seulement) ; l'imposer en tête à tout le monde (un accueil réglé à la main ne bouge pas).

## 2026-12-04 : une scène d'étage, c'est le nom commun des scènes de pièce

Contexte : les scènes se rangent par pièce ; éteindre ou régler tout un étage demande de les lancer une à une.
Décision : quand au moins deux pièces d'un même étage ont une scène du même nom (sans tenir compte de la casse), l'accueil propose « Étage N · nom », qui joue la scène de chacune de ces pièces avec ses propres réglages (consigne comprise). Pas de nouveau réglage, pas de nouveau fichier : le plan existant suffit.
Écarté : des scènes d'étage stockées à part (une seconde liste à tenir à jour avec celle des pièces) ; imposer les mêmes réglages à toutes les pièces (une chambre et une cuisine n'ont pas la même consigne).

## 2026-12-04 : une scène à heure fixe se rattrape deux heures, pas plus

Contexte : le plan n'avait que des scènes lancées à la main ; allumer une clim avant le lever demandait de s'en souvenir. Le service de relevé passe toutes les 5 minutes (parfois moins souvent selon l'économie de batterie) et le téléphone peut être éteint.
Décision : la scène reçoit une heure facultative (minutes depuis minuit) et se joue une fois par jour dès cette heure, par l'appli ouverte ou, appli fermée, par le service. Le jour de la dernière exécution de chaque scène est noté dans `scenes-heure.json` avant qu'elle soit jouée : une commande qui échoue n'est pas rejouée en boucle. Elle se rattrape jusqu'à 2 h après l'heure ; au-delà elle est sautée pour la journée.
Écarté : des jours de semaine par scène (le calendrier du plan couvre déjà les jours de repos, à relier plus tard) ; rejouer jusqu'à réussite (allumer une clim à 14 h pour une scène de 6 h 30 surprend).

## 2026-12-04 : la tablette murale montre ce qui chauffe, pas le plan

Contexte : la tablette montrait une tuile par pièce avec les clims locales ; le poêle et les clims Onecta n'y apparaissaient pas, on ne voyait donc pas tout ce qui chauffe.
Décision : un bandeau en bas liste les appareils allumés (clims locales, Onecta, poêle) avec leur consigne, calculé par `runningHeaters` comme l'accueil. Le plan de la maison n'est pas affiché sur la tablette : l'écran est déjà plein avec les tuiles et leurs gros boutons, et le plan demande de la précision de toucher que le mur ne donne pas.
Écarté : embarquer l'écran du plan (trop dense en paysage pour une lecture à distance) ; des commandes dans le bandeau (les tuiles gardent les gros boutons).

## 2026-12-04 : les notifications relisent l'apparence dans son fichier

Contexte : le résumé du matin et les bilans écrivaient toujours « °C » et l'heure sur 24 h, même quand l'utilisateur avait choisi °F ou 12 h. Le service de relevé n'a pas de contexte d'écran, donc pas d'`UnitsScope`.
Décision : les fonctions de texte (`buildDaySummary`, `buildEveningSummary`, `buildWeeklySummary`, `tomorrowAdvice`) prennent des `Units` facultatives (°C et 24 h par défaut, comme avant) ; les exécutants du service les construisent avec `backgroundUnits`, qui relit `apparence.json`. Le texte des notifications reste en français : seuls les chiffres suivent les unités et la langue des nombres.
Écarté : dupliquer la conversion dans chaque fonction (c'est `Units` qui en est responsable) ; traduire les phrases ici (une phrase écrite en logique ne se traduit pas sans refaire ces fonctions, voir le lot « anglais complet »).

## 2026-12-04 : on retire les lots que l'utilisateur n'utilise pas

Contexte : la feuille de route gardait le lot des modules Daikin BRP072C à clé, les prises connectées et des lignes sur la latence Onecta, pour du matériel que le propriétaire n'a pas.
Décision : ces lignes sont retirées. Le diagnostic des modules à clé (code 403 et réponse du module) reste, il ne coûte rien.
Écarté : garder les lots « au cas où » (une feuille de route chargée de choses sans utilité cache les vraies priorités).

## 2026-12-04 : palier de pile décodé dans le journal, avant tout affichage

Contexte : le TP357S n'expose pas le service de pile standard ; les outils libres (ESPHome, Theengs) lisent un palier dans les données du fabricant de l'annonce, pour le TP357 d'origine.
Décision : `parseAdvertisementBattery` lit les deux bits de poids faible de l'octet 4 (faible, moyen, plein) et la ligne d'annonce du journal détaillé l'écrit à côté des octets bruts. Rien n'est affiché ni notifié tant que le décodage n'est pas confirmé sur un TP357S réel. Le diagnostic des trames brutes est ouvert au TP357S, pour décoder son historique d'après des trames réelles.
Écarté : afficher un niveau de pile non vérifié (une fausse alerte « pile faible » est pire que pas d'alerte) ; écrire un décodage d'historique TP357S sans trame.

## 2026-12-04 : Velux io-homecontrol par une carte Arduino, pas par la passerelle KLF 200

Contexte : les Velux ne se pilotent que par leurs télécommandes. La passerelle KLF 200 est arrêtée, son protocole binaire n'a pas pu être vérifié et rien ne permet de le tester ici.
Décision : une carte Wi-Fi à optocoupleurs appuie sur les touches de la télécommande. Le croquis imite l'interface HTTP d'un Shelly 1 d'ancienne génération, que Home sait déjà piloter : aucun code d'appli à écrire, aucune confirmation de position.
Écarté : un lien KLF 200 écrit sans la spécification ni la passerelle ; le cloud Velux Active (rien sur Internet) ; un relais mécanique sur la télécommande (alimentée en 3 V, l'optocoupleur isole mieux).

## 2026-12-04 : la CI garde les dépendances Gradle et refait une tentative

Contexte : la construction de l'APK a échoué une fois sur un « 429 Too Many Requests » de Maven Central, sans rapport avec le code.
Décision : cache des dépendances Gradle (clé sur `pubspec.lock` et `build.gradle.kts`) et une seconde tentative de la construction après 30 s.
Écarté : relancer à la main à chaque refus (le propriétaire ne fait que relire et fusionner) ; plus de deux tentatives (un vrai défaut de construction doit rester visible vite).

## 2026-12-04 : les phrases de notification vivent en Dart pur, par langue

Contexte : le service de relevé n'a pas de contexte d'écran, donc pas d'`AppLocalizations` ; les notifications restaient en français même avec l'appli en anglais.
Décision : `notice_texts.dart` porte les phrases en deux classes (`FrenchNoticeTexts`, `EnglishNoticeTexts`) choisies par `NoticeTexts.of(langue)`, la langue venant des `Units` que le service construit déjà d'après `apparence.json`. Les fonctions de bilan gardent leur signature, le français reste la langue de départ.
Écarté : charger les fichiers ARB dans le service (il faudrait initialiser Flutter hors de l'écran) ; passer des données structurées jusqu'à l'affichage (plus de code pour le même résultat).

## 2026-12-04 : lecteur d'écran sur l'arc du soleil et la vue isométrique

Contexte : l'arc du soleil et la vue du plan en perspective sont des dessins : un lecteur d'écran n'y trouve ni texte ni pièce à toucher.
Décision : l'arc est exclu de l'arbre d'accessibilité (le lever, le coucher et la durée du jour sont déjà écrits dessous). La vue isométrique devient un seul élément, avec son nom, son aide et une action par pièce dans le menu des actions de l'élément.
Écarté : décrire l'arc en phrases (redondant avec les textes voisins) ; une zone tactile invisible par pièce (le dessin se redimensionne, les zones se décaleraient).

## 2026-12-04 : un ciel animé sur la carte du soleil, coupé par « réduire les animations »

Contexte : l'arc du lever et du coucher était figé. Le jour, des nuages et des rayons qui tournent ; la nuit, des étoiles qui scintillent et une étoile filante de temps en temps.
Décision : un seul `AnimationController` de 40 s, qui répète, fait varier le peintre (nuages, scintillement, trois étoiles filantes par tour, rayons) sans reconstruire de widget (`repaint:` du peintre, dans un `RepaintBoundary`). L'animation s'arrête quand le téléphone demande de réduire les animations ; un réglage global `skyAnimationEnabled` la coupe dans les tests, où une animation sans fin empêche `pumpAndSettle` de finir (`test/flutter_test_config.dart`).
Écarté : une animation à intervalle de minuterie (réveille le processeur sans l'accord du moteur de rendu) ; un réglage propre à l'appli pour la couper (le réglage du système suffit, à ajouter si la consommation gêne).

## 2026-12-04 : le journal de marche garde 400 jours

Contexte : le journal de marche des clims et du poêle ne gardait que 90 jours, si bien que le bilan de saison était partiel, que le bilan mensuel manquait pour les mois plus anciens et que le bilan annuel ne chiffrait que quelques mois.
Décision : `keptRunDays` passe de 90 à 400, un peu plus d'une année, pour couvrir une saison de chauffe entière (du 1er octobre) avec de quoi la comparer à la précédente. Le format des fichiers ne change pas (des minutes par jour) : seule la purge est plus lente, quelques centaines d'entrées par appareil. Les saisons gardées dans `saisons.json` restent la mémoire longue.
Écarté : un journal sans limite (le fichier grossirait sans fin et se relit à chaque lecture de clim) ; garder les 90 jours et reconstituer le reste (les heures de marche passées ne se retrouvent nulle part).
Limite : les mois d'avant la mise à jour n'ont toujours que ce qui avait été gardé ; l'historique se reconstitue peu à peu.

## 2026-12-05 : un pont vers le PC par le Wi-Fi de la maison, sans appli de synchronisation

Contexte : le propriétaire envoie à la main les journaux et rapports pour qu'on les décode (trames du TP357S, relevés interrompus). Aucun dossier n'est synchronisé entre son téléphone et son PC, et il ne veut pas installer d'appli pour ça.
Décision : « Envoyer au PC » dépose le rapport de problème en HTTP sur un petit récepteur Python (`tool/recevoir_diagnostic.py`, bibliothèque standard seule) lancé sur le PC. Adresse limitée au réseau privé (`isPrivateAddress`), jeton dans l'en-tête, taille limitée, nom de fichier nettoyé, un dossier par appli pour que le récepteur serve aux autres applis. Nouvelle exception réseau ajoutée à `CLAUDE.md`, avec le jeton dans `pont-pc.json` (privé, hors sauvegarde).
Écarté : Syncthing ou un cloud (une appli de plus à installer et à régler ; le dossier d'échange existant reste possible pour qui en a un) ; HTTPS avec certificat (un certificat auto-signé à faire accepter par le téléphone pour un rapport sans mesures ni clés, sur le Wi-Fi de la maison) ; une appli de bureau complète (à envisager si le décodage des trames en direct le demande).
Limite : le PC doit être allumé et sur le même réseau ; le trafic part en clair.

## 2026-12-05 : « Tout envoyer au PC » : le même pont, tous les fichiers utiles au dépannage

Contexte : envoyer à la main le rapport, la sauvegarde et les journaux restait pénible, et le diagnostic repose sur de vraies données.
Décision : un second bouton dépose en une fois le rapport, la sauvegarde, le fichier d'échange des capteurs, les dimensions des pièces et les journaux présents, sous des noms datés. Taille maximale portée à 25 Mo par fichier (une sauvegarde pèse plusieurs Mo). Les secrets (`onecta.json`, `pont-pc.json`) n'entrent dans aucune liste, un test le vérifie.
Écarté : un envoi automatique ou périodique (rien ne part sans geste de l'utilisateur) ; une archive zip (le récepteur et les autres applis lisent les fichiers tels quels).

## 2026-12-05 : les trames brutes du TP357 partent par le pont, en un fichier texte

Contexte : la pile du TP357S et la date des relevés d'historique ne se décodent qu'avec de vraies trames, et copier 300 lignes à la main est pénible (l'écran n'en affiche que 300 sur plusieurs milliers).
Décision : un bouton dépose toutes les trames reçues (jusqu'à 20 000) dans un fichier texte avec un en-tête, via le même pont. L'accès au réglage du pont est mutualisé (`readyPcBridge`).
Écarté : un format binaire (illisible à l'œil) ; une copie de l'historique décodé (le décodage est justement ce qu'on veut vérifier).

## 2026-12-05 : le menu de l'écran des capteurs sort dans une extension

Contexte : `sensors_screen.dart` atteignait 976 lignes, à un ajout de la limite de 1000, et chaque lot y touchait.
Décision : le menu (`menuGroups`, `menuHub`, `menuTiles`, `openHousePlan`) devient une extension `SensorsMenu` de `SensorsScreen` dans `sensors_menu.dart`, réexportée par `sensors_screen.dart` pour que les imports existants ne changent pas. `open`, `importCsv` et `openRoomLink` deviennent publics, l'extension ne voyant pas les membres privés d'une autre bibliothèque.
Écarté : `part` / `part of` (couple deux fichiers par un lien que l'analyse comprend mal) ; une classe de menu séparée qui recopierait les vingt champs de l'écran.

## 2026-12-05 : une carte « Aujourd'hui » et des tuiles dans Appareils

Contexte : le saint du jour et le soleil étaient tout en bas de l'accueil, loin de la météo ; l'onglet Appareils montrait la liste des capteurs d'emblée alors que Pièces et Menu proposent des tuiles.
Décision : un bloc `today` range les trois cartes existantes dans une seule, grâce à un paramètre `bare` (sans cadre, clé conservée pour les tests). Il remplace météo, soleil et saint dans l'accueil de départ, et dans un accueil déjà réglé qui montre les trois (le plus proche de ce que Rémi demandait). Appareils devient une page de tuiles, la liste des capteurs passe derrière la tuile « Capteurs ».
Écarté : réordonner seulement les trois cartes (elles restent trois cadres) ; replier la liste des capteurs sous une rubrique (un tap de plus pour le même résultat).

## 2026-12-05 : le journal détaillé nomme la pièce et l'étage

Contexte : une ligne ne désignait un capteur que par son identifiant court, et Rémi ne savait jamais de quel capteur il s'agissait. Le journal évitait les noms de pièce pour ne rien dire de la maison.
Décision : `FileDetailLog` ajoute « · pièce, étage » après le nom d'un capteur, et le nom et la pièce d'une clim après son adresse masquée. Il lit `maison.json` et `climatisations.json` du même dossier (le service d'arrière-plan n'a pas d'autre accès), au plus une fois par minute. Les adresses restent masquées. Le journal ne sort que par un geste de l'utilisateur (partage, pont PC).
Écarté : écrire le lieu dans chaque appel (une trentaine de sites, certains en arrière-plan sans la maison) ; du JSON dans le journal (illisible à l'œil).

## 2026-12-05 : écarts dans une pièce et confort sur 7 jours en pastilles et barres

Contexte : Rémi trouvait ces deux encarts trop bavards : une phrase par capteur et par pièce, plus des conseils en clair sous chaque liste.
Décision : une carte par pièce pour les écarts (écart en pastille, sources en pastilles, doutes d'emplacement en icône d'alerte) et une barre avec un pourcentage par pièce pour le confort. Les phrases d'explication restent, en infobulle et pour le lecteur d'écran. Le classement garde l'ordre de `comfortRanking` ; le rang numéroté disparaît, la position dans la liste le porte.
Écarté : supprimer les explications (le doute d'emplacement perdrait son sens) ; un graphique pour les écarts (deux à trois valeurs par pièce, des pastilles se lisent plus vite).
## 2026-12-05 : un seul tarif pour la maison

Contexte : Rémi pensait devoir saisir le prix du kWh pièce par pièce, alors qu'il a un seul abonnement. Dans le code le prix était déjà unique (`AcRuns`), mais noyé parmi les puissances par clim, sans fournisseur ni abonnement.
Décision : un encart « Électricité de la maison » en tête de la boîte de réglages (fournisseur, abonnement mensuel, prix du kWh, heures creuses). Les nouveaux champs vivent dans `AcRuns` et son fichier, pas dans un second magasin. L'abonnement est retiré d'une facture avant la comparaison (`billEnergy`), car les heures de marche ne l'expliquent pas. Rien n'est lu chez le fournisseur : tarifs saisis, hors ligne.
Écarté : récupérer les tarifs chez le fournisseur (accès réseau de plus, tarifs propres à chaque contrat) ; un second fichier de tarif (deux sources pour le même prix).

## 2026-12-05 : des conditions « et » sur les règles de pilotage

Contexte : une règle ne regardait que le capteur de la clim. Rémi voulait lier une pièce, son capteur de clim, un autre capteur et l'état du poêle (si le poêle marche et que son capteur dépasse un seuil, couper la clim).
Décision : `AutoRule` reçoit une liste `conditions` (autre capteur avec seuil, poêle en marche, poêle éteint), toutes à remplir. Une condition sans relevé récent ne tient pas : dans le doute, rien n'est commandé. La liste est facultative dans `automatismes.json`, les anciens fichiers se lisent donc tels quels. L'écran affiche chaque règle en logigramme. `evaluateRules` reçoit l'état du poêle de `evaluatePlan`.
Écarté : « ou » et parenthèses (un éditeur de logique pour deux conditions, illisible sur téléphone) ; un second type de règle à côté (deux écrans, deux fichiers).

## 2026-12-05 : l'écran « Les pièces » dit moins et montre plus

Contexte : chaque ligne de pièce alignait étage, « la plus fraîche », « la plus humide » et la plage d'humidité visée, soit trois à quatre fragments de texte pour une information le plus souvent « tout va bien ».
Décision : une pastille d'état à gauche (couleur et icône, pour ne pas reposer sur la couleur seule), deux icônes à côté du nom avec le texte en infobulle et pour le lecteur d'écran, et la plage visée seulement quand l'humidité en sort. Les cartes de conseils gardent leurs phrases, qui portent une action.
Écarté : supprimer le texte sans l'infobulle (perte pour le lecteur d'écran) ; refondre tout l'écran d'un coup (les sections du bas, plan, sondes, analyses, se reprennent une à une).

## 2026-12-05 : « ou » entre les conditions en plus d'une règle

Contexte : les conditions d'une règle se combinaient seulement par « et ». Rémi voulait couper la clim quand le poêle marche ou qu'un autre capteur dépasse un seuil.
Décision : un réglage par règle, « Toutes les conditions » ou « Au moins une condition », visible dès qu'il y a deux conditions en plus. Le seuil du capteur de la clim reste toujours exigé : la règle se lit « seuil de la clim ET (condition 1 OU condition 2) ». Dans `automatismes.json`, `anyCondition: true` n'est écrit que pour ce cas, les anciens fichiers se lisent donc tels quels. Le logigramme met « ou » entre les conditions en plus.
Écarté : des parenthèses et un éditeur de blocs libres (illisible sur téléphone, et rien de plus qu'un « et » de groupe n'est demandé aujourd'hui) ; un « ou » qui contourne le seuil de la clim (une règle ne se déclencherait plus sur la pièce qu'elle commande).
## 2026-12-05 : valeurs de départ du tarif réglementé

Contexte : le prix du kWh et l'abonnement partent vides, donc le coût du chauffage reste à zéro tant que Rémi ne les cherche pas sur sa facture.
Décision : deux boutons dans les réglages (Tarif Bleu Base 6 kVA, Heures creuses 6 kVA) remplissent fournisseur, abonnement et prix, avec la date du barème (1er août 2026, 0,2001 € le kWh en Base, 0,2142 € et 0,1589 € en heures creuses, 15,86 € par mois, relevés sur la grille EDF et recoupés avec une seconde source). Ce sont des valeurs de départ : chaque champ reste modifiable et rien n'est enregistré avant « Enregistrer ». Les plages d'heures creuses ne sont pas remplies, elles dépendent du contrat.
Écarté : récupérer les prix en ligne (un accès réseau de plus pour deux nombres qui changent une fois par an) ; choisir la puissance dans une liste (la facture reste la référence, on corrige l'abonnement à la main).
## 2026-12-05 : les échanges avec Atelier passent dans un bloc replié

Contexte : l'écran des pièces finissait par deux blocs d'export et d'import (dimensions, dépenses du chantier) que Rémi utilise rarement, au même niveau que l'état des pièces.
Décision : les deux sections vivent dans un bloc « Échanges avec Atelier » replié, visible seulement quand l'enregistrement de fichiers est possible. La liste des sondes garde sa place : elle sert à les ranger et ses fiches se testent une à une.
Écarté : replier la liste des sondes (chaque ligne ouvre une fiche, la cacher coûte un geste de plus à chaque visite) ; une page à part (un écran de plus pour deux boutons).
## 2026-12-05 : l'analyse d'un capteur garde l'essentiel en haut

Contexte : la fiche d'un capteur empilait une douzaine de sections (analyses, périodes, notes, courbe, pourquoi froid, tendances, journée type, an dernier, comparaison), pour un défilement très long.
Décision : en haut restent le nombre de relevés, l'analyse sur trente jours, les périodes, les notes et la courbe avec ses extrêmes, température et humidité côte à côte. « Pourquoi froid », conseils, air, tendances, journée type, an dernier et comparaison de périodes passent dans un bloc « Plus d'analyses », replié au départ.
Écarté : retirer des sections (elles servent) ; un onglet par thème (un écran de plus à maintenir pour des blocs de quelques lignes).
## 2026-12-05 : capteurs muets, délai plus long et annonces écoutées

Contexte : 35 à 50 % des relevés d'un TP357S manquent, souvent après 19 à 20 s d'attente, et la pile n'est lisible par aucun canal standard. La lecture se fait par une connexion à chaque tour.
Décision : la lecture manuelle attend 35 s (au lieu de 20, l'arrière-plan attendait déjà 30 s). Le service d'arrière-plan écoute 5 s les annonces au premier tour, puis tous les 12 tours, et note leur contenu brut dans le journal détaillé (rubrique « annonces »).
Écarté : lire la mesure dans les annonces tout de suite (rien ne prouve qu'elles la contiennent ; on décode après avoir vu des octets réels) ; relancer le Bluetooth à chaque échec (coupe les connexions en cours).

## 2026-12-05 : pas de redémarrage automatique du Bluetooth

Contexte : une panne commune de 50 minutes (tous les capteurs muets, reprise au redémarrage de l'appli) a fait envisager de relancer le Bluetooth après plusieurs tours manqués.
Décision : Android 13 et plus interdit à une appli de couper le Bluetooth, on ne le tente donc pas. À la place, un tour où tous les capteurs ont échoué déclenche tout de suite l'écoute des annonces au tour suivant, ce qui distingue un Bluetooth sourd (aucun capteur entendu) de capteurs qui n'acceptent pas la connexion ; la notification d'interruption existante reste le moyen de prévenir. L'effort réduit d'un capteur muet attend 35 s au lieu de 20 s : un capteur lent ne pouvait plus revenir.
Écarté : relancer l'adaptateur (refusé par le système) ; relancer le service d'arrière-plan (ne libère pas la pile Bluetooth).
## 2026-12-05 : les commandes Onecta entrent dans l'historique des commandes

Contexte : Rémi n'avait rien dans l'onglet « Commandes » des journaux, alors que ses clims sont toutes pilotées par Onecta. Seuls `AcController`, `PelletController` et `RelayController` recevaient le journal des commandes ; `OnectaController` ne l'avait pas.
Décision : `OnectaController` reçoit le même `CommandLog` (premier plan et service d'arrière-plan) et note chaque commande acceptée par Daikin, avec le nom de la clim (pas d'adresse : il n'y en a pas) et l'origine, geste ou plan. Les refus et les échecs n'y entrent toujours pas, comme pour les autres sources. `commandes_natives.jsonl`, qui n'a rien à voir (la boîte aux lettres du widget et de la tuile, vidée à chaque lecture), reste souvent absente : c'est normal.
Écarté : un second historique pour le cloud (deux onglets pour la même chose) ; noter aussi les refus (l'historique garde ce qui a eu lieu, le journal détaillé garde les échecs).
## 2026-12-05 : les règles de seuil valent aussi pour les clims Onecta

Contexte : les journaux de Rémi montrent cinq clims trouvées par la recherche locale (BRP069B41, micrologiciel 4_2_303) dont l'API locale est fermée (403, `/dsiot/multireq` aussi). Seul Onecta les pilote. Mais le plan du cloud appelait `evaluatePlan` avec `pRules: const []` et l'écran des règles ne listait que les clims locales : deux familles de clims, pas les mêmes fonctions.
Décision : `evaluateOnectaPlan` reçoit les règles et les capteurs de la maison (pour les conditions) ; l'écran des règles liste aussi les clims du compte. Pas d'humidité côté cloud : ces règles se limitent à la température, et une règle d'humidité sur une clim du cloud est ignorée (sa mesure synthétique vaut 0 et ferait partir toute règle « sous »). La clé de l'étiquette du module n'est pas utilisée : sur ce modèle l'API locale est en HTTP sans clé, et le refus vient plutôt du micrologiciel.
Écarté : coder une authentification par clé sans pouvoir la tester sur le module ; relier une clim locale à son équivalent Onecta par le nom (une table de correspondance de plus pour un gain que les règles par le compte couvrent déjà).

## 2026-12-05 : écoute des annonces et ouverture de l'appli, deux défauts vus dans le journal

Contexte : le journal détaillé du 5 décembre montre deux choses. L'écoute des annonces du service d'arrière-plan entend 0 capteur sur 4 alors que la recherche de l'appli, ouverte, en trouve 4 en 5 s : `request()` des autorisations Bluetooth ne rend rien d'utile sans écran. Et l'actualisation à l'ouverture de l'appli se connecte aux capteurs dans la minute qui suit un relevé réussi : deux capteurs sur quatre échouent après 35 s, alors qu'ils venaient de répondre (un capteur n'accepte qu'une connexion et met du temps à se libérer).
Décision : les autorisations déjà accordées ne sont plus redemandées (la recherche du service d'arrière-plan fonctionne alors), et l'ouverture de l'appli ne se connecte pas quand chaque capteur a une mesure de moins de 10 minutes, le relevé venant de les lire.
Écarté : allonger encore l'attente (35 s suffisent pour qui répond, le problème est le conflit) ; couper le relevé en arrière-plan à l'ouverture (il ne se relancerait pas toujours).
## 2026-12-05 : une carte « tout marche ? » en tête de l'état du relevé

Contexte : l'état du relevé détaille chaque capteur, mais il faut tout lire pour savoir si l'ensemble va bien.
Décision : une carte en tête dit combien de capteurs ont répondu depuis moins d'une heure et la part des lectures réussies aujourd'hui. Son état (icône) vient de `summarizeHealth`. Les clims, le cloud Onecta et l'envoi de nuit vers le PC n'y figurent pas encore : leurs états vivent dans d'autres contrôleurs que cet écran ne reçoit pas.
Écarté : un nouvel écran « Santé » (un écran de plus à ouvrir pour la même réponse) ; y mettre clims et Onecta tout de suite (il faudrait passer deux contrôleurs à travers le menu d'entretien).
## 2026-12-05 : essai à blanc et dernière commande d'une règle

Contexte : une règle qui n'agit pas ne dit pas pourquoi (seuil, condition, délai, mesure trop vieille, clim déjà réglée) ; il fallait deviner.
Décision : sous chaque règle, « Tester maintenant » rejoue les contrôles de `evaluateRules` dans le même ordre (`runRuleCheck`, sans rien envoyer) et affiche le premier qui retient la règle, ou « Se déclencherait maintenant ». La dernière commande de la règle s'affiche aussi, mais seulement depuis l'ouverture de l'appli (le plan garde ces dates en mémoire).
Écarté : écrire les dates de déclenchement sur disque (un fichier de plus à tenir pour un détail que l'onglet « Commandes » garde déjà) ; un essai qui envoie vraiment la commande (le but est de ne rien toucher).
## 2026-12-05 : envoi de nuit vers le PC

Contexte : « Tout envoyer au PC » demande un geste, donc la sauvegarde n'arrive sur le PC que si Rémi y pense.
Décision : un interrupteur « Envoi automatique chaque nuit » dans le réglage du pont. Le service de relevé dépose alors la sauvegarde et les journaux une fois par jour, à partir de 3 h, par le même lien que l'envoi manuel (réseau de la maison seulement, jeton jamais envoyé ni journalisé). Le jour n'est marqué (`pont-pc-envoi-nuit.txt`) qu'après un dépôt réussi : un PC éteint fait réessayer au tour suivant, et la ligne du journal détaillé (rubrique « pont ») dit pourquoi. Pas de rapport de problème dans l'envoi de nuit : il se construit à l'écran.
Écarté : un envoi à heure fixe par une alarme du système (une autorisation de plus) ; envoyer à chaque tour (trop de bruit sur le réseau et dans le dossier du PC).

## 2026-12-05 : une notification pour un capteur isolé muet

Contexte : le relevé prévenait seulement quand tous les capteurs étaient muets (cause probable côté téléphone). Un seul capteur muet n'apparaissait que dans le journal, que personne ne lit sur le moment.
Décision : un capteur sans relevé réussi depuis deux heures, pendant que le relevé tourne, déclenche une notification nommant le capteur et la durée, puis une toutes les six heures tant que ça dure (mêmes seuils que l'interruption générale). Elle dit que les autres capteurs répondent : c'est la pile ou la portée du capteur qu'il faut regarder.
Écarté : une notification par capteur (plusieurs capteurs muets en même temps font un seul message) ; un seuil plus court (un tour manqué isolé arrive souvent sans conséquence).
## 2026-12-05 : la règle se construit sur son logigramme

Contexte : la boîte de saisie listait les conditions en texte, et le logigramme n'existait qu'en lecture dans la liste des règles : on construisait d'un côté, on lisait de l'autre.
Décision : dès qu'une condition est ajoutée, la boîte de saisie montre le logigramme en cours de construction (condition du capteur de la clim, conditions en plus, action), avec « et » ou « ou » selon le choix, une croix sur chaque condition en plus et le seuil qui suit ce qu'on tape. C'est le même composant que la lecture (`RuleFlowDiagram`).
Écarté : des blocs glissés et déposés librement (peu sûrs au doigt sur téléphone, et une règle reste « seuil de la clim, conditions, action » : il n'y a pas d'ordre à inventer) ; des groupes imbriqués avec parenthèses (voir la décision sur le « ou »).
## 2026-12-05 : la liste des sondes se replie

Contexte : l'écran des pièces gardait la liste des sondes du poêle et des clims dépliée en bas de page, alors qu'on n'y revient que pour en ranger une.
Décision : la liste vit dans un bloc replié « Sondes du poêle et des clims » (la phrase d'aide reste en sous-titre). Une sonde se range ou s'ouvre en dépliant le bloc, puis d'un toucher comme avant. Cette décision remplace celle du même jour qui la laissait dépliée.
Écarté : un bloc par sonde (même geste en plus pour rien) ; une page à part (un écran de plus).

## 2026-12-05 : un même langage visuel sur tous les écrans

Contexte : l'accueil a reçu des icônes colorées et du mouvement ; les autres écrans gardaient des cartes plates et des feuilles sans repère. Choix de Rémi : le même langage partout, groupe d'écrans par groupe d'écrans (capteurs et pièces, chauffage et clims, analyses et rapports, réglages).
Décision : le thème porte l'essentiel (cartes à 20 px avec un filet léger en sombre, chips, boîtes de dialogue et feuilles arrondies avec poignée, messages flottants, champs à 14 px) pour que chaque écran en profite sans retouche ; chaque groupe ajoute ensuite ses icônes colorées et ses liserés. `temperatureTone` donne la teinte d'une température (bleu au froid, vert vers 20 °C, ambre puis orangé au chaud) : même repère pour le liseré d'une carte et son icône.
Écarté : une refonte écran par écran sans thème commun (chaque écran aurait dérivé) ; un nouveau jeu de couleurs (l'ambre et le bleu sont déjà ceux de l'appli).
## 2026-12-05 : le ciel de l'accueil suit la météo, sans arc

Contexte : le bloc « Soleil » montrait toujours le même ciel et un demi-cercle pointillé ; la météo du moment et des jours à venir n'avait ni neige ni icônes de prévision.
Décision : la requête des conditions ajoute la neige (`snowfall`, `snowfall_sum`), le code météo et le vent maximal par jour, et trois jours à venir (`forecast_days` 4) : toujours une seule requête, les seules coordonnées de la maison. `skyEffectsOf` (Dart pur) décide des effets (pluie, neige, brouillard, orage, gel à 1 °C et moins, vent à 30 km/h et plus) ; `SkyPainter` les dessine avec des positions calculées d'après l'indice de chaque goutte ou flocon (pas de tirage au sort, boucles à nombre entier de tours). Le soleil suit un chemin invisible, la lune se dessine d'après sa phase (`moon_phase.dart`, lunaison moyenne de 29,53 jours depuis la nouvelle lune du 6 janvier 2000, juste à quelques heures près).
Écarté : une image ou une bibliothèque d'animation (poids, et rien ne se règle à la main) ; l'éphéméride exacte de la lune (une table de plusieurs centaines de lignes pour une précision qu'un dessin de 110 pixels n'affiche pas).
## 2026-12-05 : une seule carte pour les clims du réseau et du compte

Contexte : l'écran Climatisations et l'écran Onecta montraient deux cartes différentes (modes, « Allumer à », capteur lié, températures), et les clims dont le module refuse l'accès local n'existent que dans le compte.
Décision : `ClimCard` ne connaît pas l'origine de la clim ; `AcCard` et `OnectaClimCard` lui passent l'état et les commandes. Les réglages du compte passent dans une feuille ouverte par l'icône du nuage, `OnectaScreen` disparaît. Le capteur de pièce d'une clim du compte est gardé dans `onecta.json` (`sensorLinks`) et le plan le préfère à la sonde de la clim quand il a une mesure. Le retrait n'existe que pour les clims du réseau.
Écarté : deux écrans qui se ressemblent (les écarts reviennent à chaque évolution) ; retirer une clim du compte d'ici (elle reviendrait à la lecture suivante).

## 2026-12-05 : santé des relevés et de la sauvegarde en couleurs

Contexte : l'écran « Tout marche ? » alignait des icônes grises, et la santé de la sauvegarde n'était que du texte.
Décision : la carte de synthèse et chaque capteur portent leur icône dans une pastille teintée selon l'état (vert, ambre, rouge pour une liaison perdue). Les lignes de la sauvegarde (dernière sauvegarde, retard, fichiers illisibles) ont une icône et la couleur de leur état. Textes, clés et seuils inchangés.
Écarté : changer les seuils de qualité de liaison (une présentation, pas une règle).
## 2026-12-05 : sections de Réglages en cartes

Contexte : dernière étape de l'embellissement. Les sections de Réglages (rôle de l'appareil, accès, journal des réglages) étaient un titre suivi de contrôles sur le fond de l'écran.
Décision : ces trois sections prennent `AnalysisCard` : une pastille d'icône colorée (bleu pour le rôle, orangé pour l'accès, ambre pour le journal), le titre, puis les mêmes contrôles. Aucun contrôle, texte ni clé ne change.
Écarté : toucher aux sections de sauvegarde, de pont PC et de rapport (leurs états asynchrones et leurs tests demandent un lot à part).
## 2026-12-05 : comparaison de périodes et frise de la maison

Contexte : suite de l'embellissement. La comparaison de périodes était du texte nu, la frise de la maison alignait des icônes grises.
Décision : la comparaison de périodes passe en `AnalysisCard` (périodes A et B avec une icône chacune, écart en gras) ; dans la frise, l'icône de chaque événement est dans une pastille teintée selon son genre : orangé pour les alertes, ambre pour les commandes, bleu pour les modes, vert pour le reste. Textes, clés et filtres inchangés.
Écarté : une couleur par type d'événement précis (cinq genres suffisent à parcourir la liste).
## 2026-12-05 : analyses des pièces et comparaison de saisons

Contexte : la suite de l'embellissement (écrans d'analyses) ; l'analyse des pièces de l'onglet Analyses et la comparaison de saisons restaient des lignes de texte nues.
Décision : dans l'analyse des pièces, chaque sous-section (classement, rosée, moisissure, tendances) a une icône colorée, les barres du classement sont vertes, ambrées ou orangées selon la part de confort (70 % et 40 %), les lignes de rosée, de moisissure et de tendance ont une icône qui dit le risque ou le sens de l'évolution. La comparaison de saisons passe en `AnalysisCard`, avec une flèche vers le haut, vers le bas ou un trait pour l'écart. Textes et clés inchangés.
Écarté : changer les seuils du classement (une présentation, pas une règle).
## 2026-12-05 : réglages et À propos en cartes

Contexte : Réglages et À propos alignaient des lignes sans cadre ni repère visuel, très loin de l'accueil.
Décision : `EntryCard` (carte, pastille d'icône colorée, titre, sous-titre, chevron) remplace les lignes d'entrée de Réglages (À propos, journaux) et d'À propos (journaux). L'en-tête d'À propos devient une carte avec l'icône de la maison, la version et la confidentialité ; les nouveautés prennent une puce ronde à la place du caractère « • ». La clé de l'entrée reste sur la ligne touchable, les tests existants la visent toujours. Les sections internes (mode, accès, journal des réglages) gardent leur forme.
Écarté : refaire chaque section interne dans ce lot (chacune a ses tests et ses champs) ; un menu en grille (moins lisible avec des sous-titres).
## 2026-12-05 : analyses du capteur en cartes à icônes

Contexte : sur la fiche d'un capteur, les analyses (confort, humidité absolue, moisissure, anomalies, tendances) étaient des lignes de texte nues, difficiles à parcourir.
Décision : `AnalysisCard` (pastille d'icône colorée, titre, lignes) et `InfoLine` (petite icône devant chaque ligne) portent les trois sections principales : analyses, tendances et tendances dans le temps. Une couleur par grandeur (ambre température, bleu humidité, vert confort, orangé alerte). Les textes et les clés des lignes ne changent pas, les tests existants les lisent toujours.
Écarté : une carte par ligne (trop de cadres) ; des couleurs propres à chaque section (rien à retenir).
## 2026-12-05 : courbe détaillée pour l'analyse

Contexte : la fiche d'un capteur ne montrait que les moyennes par jour sur 14 jours, sans heure ni minimum ou maximum, impossible d'y lire un pic de la nuit ou un trou de relevés.
Décision : `ReadingsChart` s'ajoute au-dessus des moyennes par jour. Durée au choix (24 h, 7 jours, 30 jours, tout), la fenêtre finissant au dernier relevé. `chart_series.dart` regroupe les relevés en 96 paquets au plus (moyenne, minimum, maximum) ; un trou de plus de deux heures, ou de trois paquets, interrompt la courbe au lieu d'être relié. Bande du minimum au maximum derrière la température, humidité sur son axe de droite, température extérieure en pointillés sur le même axe que la température quand la météo existe. Le toucher donne l'instant, la température et l'humidité du paquet le plus proche ; le bilan donne extrêmes avec leur heure et moyennes sur toute la fenêtre, calculés sur les relevés et non sur les paquets.
Écarté : remplacer les moyennes par jour (leurs tests et leur usage restent) ; relier les trous (invente des valeurs) ; un zoom au pincement (les durées couvrent le besoin, un geste de plus à découvrir).
## 2026-12-05 : objectifs de pièce, « prête à l'heure »

Contexte : le planning ne donne qu'une température par profil, et les coups de chaud (douche, bain) se lancent à la main. Rémi veut dire « le salon à 21 °C pour 7 h », « la salle de bain à 24 °C pour 19 h », sans formulaire lourd.
Décision : un objectif (`ReadyGoal`) = pièce, température, heure, jours (une fois, en semaine, week-end, tous les jours). Il ne devient pas un coup de chaud rangé : `goalBoosts` en calcule un à chaque passage du plan, de l'heure de départ (heure voulue moins le temps de montée mesuré depuis la température actuelle, `heatEstimate`) à une heure après l'heure voulue. L'avance suit donc la pièce : une pièce déjà tiède part plus tard. Sans montée mesurée, avance par défaut d'une heure, dite à l'écran. Un coup de chaud lancé à la main passe avant. Rangés dans `objectifs-pieces.json` (`GoalStore`), lus aussi par le service d'arrière-plan. La feuille d'ajout propose matin et soir d'un toucher (24 °C pour une salle de bain) et montre l'heure de départ avant d'enregistrer.
Écarté : ajouter le champ à `PlanSettings` (une dizaine de constructeurs à toucher, risque d'en perdre en route) ; une durée de maintien réglable (une heure suffit, un champ de moins) ; les clims du cloud, dont la pièce n'a pas de relevés rapprochés.
## 2026-12-05 : heures creuses remplies avec le forfait

Contexte : la décision du même jour sur les valeurs de départ laissait les heures creuses vides, « elles dépendent du contrat ». Rémi les connaît d'avance et veut qu'elles suivent le forfait choisi.
Décision : l'option Heures creuses de `regulatedTariffs` porte une plage de départ (22 h à 6 h, la plage courante) ; la choisir remplit début et fin, l'option Base les vide. Une ligne sous les deux champs dit que la plage est celle d'usage et qu'elle se corrige selon le compteur. Cette décision remplace celle du même jour sur ce point.
Écarté : plusieurs plages (le modèle `OffPeak` n'en a qu'une) ; lire les heures chez le fournisseur (un accès réseau de plus).
## 2026-12-05 : heure de lancement du chauffage pour une cible choisie

Contexte : `heatingStart` ne répond que pour la prochaine plage de confort, avec un temps médian pour gagner 3 °C. On ne pouvait pas demander « 20 °C dans le salon à 6 h 30 ».
Décision : `heat_up.dart` relève les montées de chaque pièce (point bas au point haut, sans trou de relevés, au moins 1 °C en 20 min et 0,5 °C/h pour écarter le soleil). L'avance est le gain divisé par la vitesse médiane des montées parties d'une température voisine qui ont atteint la cible, arrondie aux 5 min, plafonnée à 6 h. Moins de deux montées utiles : aucune heure, avec la raison (pas assez de montées, cible jamais atteinte). La carte « Prête à quelle heure ? » du bilan chauffage donne l'heure ; la température extérieure n'entre pas dans le calcul.
Écarté : une vitesse unique par pièce (la montée ralentit près du plafond de la pièce) ; une extrapolation au-delà de ce que la pièce a atteint (invention).
## 2026-12-05 : logigramme à icônes et entrées de chauffage en cartes

Contexte : le logigramme d'une règle était trois rectangles gris reliés par des flèches, et les entrées Climatisations, Poêle et Pilotage de l'onglet Appareils de simples lignes.
Décision : chaque bloc du logigramme porte une pastille d'icône teintée (mesure, condition, action) et un liseré de sa couleur, les liens montrent « et » / « ou » dans une pastille sur un trait vertical. `IconBadge` et `DeviceTones` (`icon_badge.dart`) servent aussi aux entrées de chauffage, rangées en cartes : bleu pour les clims, orangé pour le poêle, ambre pour le pilotage.
Écarté : des icônes sans pastille (illisibles sur fond clair) ; une couleur par règle (aucun sens à retenir).
## 2026-12-05 : champ de chaleur sur le plan de l'accueil

Contexte : le plan en petit colorait chaque pièce d'une seule teinte plate. On ne voyait ni la chaleur circuler ni la différence entre deux capteurs d'un grand salon. Les autres applis qui posent des capteurs sur un plan font de même.
Décision : `heat_field.dart` estime la température en tout point d'un étage par une moyenne pondérée de la distance (exposant 1,15) où un capteur de la même pièce pèse six fois plus : le champ est continu dans une pièce et marche d'un mur à l'autre. Une courbe tous les demi-degrés, plus marquée aux degrés entiers. `heat_points.dart` prend les capteurs posés sur le plan, et pour une pièce sans capteur posé mais avec une température, un point au centre de sa première zone. L'accueil montre le champ dès deux capteurs posés sur l'étage, sinon le plan en cases d'avant. Le foyer du poêle (`HeatSource`) est prévu dans le calcul mais pas encore branché à l'état du poêle.
Écarté : une grille d'images décodée de façon asynchrone (fragile en test, rien de plus net à cette taille) ; une bibliothèque de dessin ; un seuil de couleur fixe par pièce.
## 2026-12-05 : poêle et clims dans le champ de chaleur

Contexte : le champ de chaleur ne tenait compte que des capteurs ; un poêle allumé ou une clim qui souffle ne changeait rien à la carte.
Décision : `heat_sources.dart` tire les foyers de l'état des appareils posés sur l'étage. Un poêle allumé ajoute 3,2 °C à son pied, étalés sur 1,7 m. Une clim allumée ajoute 60 % de l'écart entre sa consigne et la température de sa pièce, plafonné à 2 °C, négatif quand elle rafraîchit, étalé sur 1,4 m ; sous 0,3 °C d'écart elle n'est pas dessinée. Sans consigne ou sans température de pièce, le sens du souffle est inconnu et la clim est ignorée. Branché sur l'accueil ; l'onglet Maison suivra une fois sa PR fusionnée.
Écarté : deviner chaud ou froid d'après le mode de la clim (pas toujours connu, surtout hors Onecta) ; une bosse fixe quelle que soit la consigne (une clim à 19 °C dans une pièce à 19 °C ne chauffe pas).
## 2026-12-05 : onglet Maison, champ de chaleur et rejeu de la journée

Contexte : l'onglet Maison s'ouvrait sur des cases d'une seule teinte par pièce ; le champ de chaleur n'était que sur l'accueil, à l'instant présent.
Décision : `HouseHeatSection` ouvre l'onglet avec le champ d'un étage (pastilles d'étage) et un curseur de 49 positions, une demi-heure d'écart sur 24 h, la dernière étant « Maintenant ». `heat_replay.dart` rend les capteurs tels qu'ils étaient à l'heure choisie : relevés jusqu'à elle, et un capteur sans relevé de moins de 3 h avant elle est écarté, pour ne pas inventer une température. Sans aucun point, une phrase remplace la carte. Le curseur ne touche à aucun fichier : tout vient des relevés déjà gardés.
Écarté : un onglet de plus dans la barre du bas (l'onglet Maison existe déjà) ; garder le dernier relevé connu de chaque capteur quel que soit son âge (la carte afficherait une chaleur qui n'existait plus).
## 2026-12-05 : la pièce de dessus et de côté, coupe estimée

Contexte : la fiche d'une pièce donnait des chiffres (moment, semaine, dimensions) mais aucun dessin de la pièce.
Décision : `RoomViews` montre sur le même écran la vue de dessus (le champ de chaleur resserré sur la pièce, voisines estompées) et la vue de côté. `heat_slice.dart` prend le champ du plan sur une ligne à mi-profondeur de la première zone, et y ajoute un étagement vertical de 0,3 °C par mètre de plafond, centré sur la valeur du champ : la moyenne reste celle des capteurs, le haut est plus chaud. La hauteur vient de la fiche, sinon 2,5 m, et la page le dit. L'écart sol-plafond est annoncé comme estimé, pas mesuré.
Écarté : placer des capteurs à une hauteur (le modèle n'a pas de hauteur de capteur) ; dessiner les rampants et la mezzanine (pas saisis dans le modèle, à ajouter avant de les montrer) ; deux écrans séparés.
## 2026-12-05 : foyers dans l'onglet Maison

Contexte : le poêle et les clims chauffaient le champ de l'accueil mais pas celui de l'onglet Maison.
Décision : `HouseHeatSection` reçoit l'état des appareils et calcule les foyers comme l'accueil, mais seulement à « Maintenant ». Sur une heure passée, l'appli ne garde pas l'état du poêle ni des clims à ce moment-là : le rejeu montre les capteurs seuls plutôt qu'une bosse qui n'existait peut-être pas.
Écarté : rejouer les foyers d'après le journal des sondes (couvre le poêle et les clims en partie, pas les relevés d'état de chaque clim).

## 2026-12-05 : plafond plat ou en rampant

Contexte : la coupe de côté supposait un plafond plat de 2,5 m, faux sous un toit en pente.
Décision : `PlanRoom.ceiling` (`room_ceiling.dart`) garde la hauteur au plus haut et, pour un rampant, la hauteur au mur bas et le côté du plan où il se trouve. La hauteur varie linéairement entre les deux murs de la pièce. Elle se saisit dans la fiche de la pièce du plan et s'écrit dans le fichier du plan (clé `ceiling`, absente si rien n'est saisi). La coupe dessine un plafond en escalier et laisse sans valeur les cases au-dessus ; l'étagement de 0,3 °C/m suit la hauteur locale.
Écarté : plusieurs pans ou mezzanine (un seul pan suffit pour les combles courants) ; deviner la pente d'après les capteurs.
## 2026-12-05 : accueil teinté et plage de températures dans le bandeau

Contexte : le bandeau d'état de l'accueil donnait les alertes, les clims et le poêle, pas la température des pièces, et le fond de l'accueil était le même quel que soit l'état de la maison.
Décision : `HomeStatus` porte la pièce la plus fraîche, la plus chaude et la moyenne ; le bandeau les montre en « 17,0 °C à 22,5 °C ». `home_tone.dart` en tire une teinte : alerte (rouge) avant tout, puis fraîche sous 18,5 °C de moyenne (bleu), chaude à partir de 23 °C (ambre), sinon rien. Le fond mélange la teinte à 8 % en clair et 14 % en sombre pour rester lisible. L'ordre des blocs reste celui que tu as choisi : la météo reste où elle est, le bandeau se place où le réglage de l'accueil le met.
Écarté : « ce qui est ouvert » (les boutons Velux et garage sont des appuis, l'appli ne connaît pas leur état ; l'inventer serait faux) ; une teinte par pièce (le plan s'en charge) ; changer l'ordre des blocs de départ.
## 2026-12-05 : foyers dans la fiche de la pièce

Contexte : la fiche d'une pièce montrait le champ sans le poêle ni les clims, alors que l'accueil et l'onglet Maison les montraient.
Décision : l'onglet Maison passe l'état des appareils à la fiche qu'il ouvre ; les vues de dessus et de côté en tirent les mêmes foyers (`heat_sources.dart`). La fiche ouverte par un lien de pièce n'a pas cet état et montre les capteurs seuls.
Écarté : faire remonter l'état des appareils jusqu'à chaque lien de pièce pour un seul foyer de plus.

## 2026-12-06 : le plan ne refroidit plus en hiver et laisse la main après un geste manuel

Contexte : le 5 décembre, la clim du salon est passée en froid cinq fois sous l'action du plan (consigne 18 °C), poêle allumé et pièce confortable. La seule mesure du salon est la sonde de la clim, à 6 m du sol, qui lisait 24,5 °C ; le profil « éco » (18 °C, faute d'horaire) en a conclu qu'il fallait refroidir. À chaque arrêt manuel, le plan remettait le froid au tour suivant.
Décision : (1) `comfortControl` ne refroidit que si la température extérieure est connue et au-dessus de 18 °C, jamais sans elle ; (2) poêle allumé, le plan ne lance pas de froid et coupe une clim qui refroidissait, comme il le fait déjà pour le chauffage ; (3) une clim réglée à la main depuis moins de 3 h n'est pas commandée par le plan (`manual_hold.dart`, lu dans `commandes.json`, partagé avec le service d'arrière-plan).
Écarté : une saison « été » à régler (de plus à penser) ; une pause permanente après un geste manuel (le plan ne reprendrait plus jamais la clim).
## 2026-12-05 : alerte dès que le Bluetooth est coupé

Contexte : le 5 décembre, le Bluetooth du téléphone coupé a laissé les 4 capteurs sans relevé pendant 3 h sans alerte. Le journal disait « Bluetooth : unknown » et la cause « capteurs hors de portée », et la notification n'arrive qu'après 2 h d'interruption.
Décision : `BleTp357Link.radioStatus()` lit la première valeur du flux d'état de `flutter_reactive_ble` (sa propriété `status` reste « unknown » tant que personne n'écoute le flux, ce que le service d'arrière-plan ne faisait pas). Quand la cause est certaine et se corrige tout de suite (Bluetooth coupé, accès refusé, localisation coupée), la notification part après 15 minutes d'interruption au lieu de 2 h, avec un texte qui dit de rallumer le Bluetooth ; elle se répète toutes les 6 h.
Écarté : alerter dès le premier tour manqué (un capteur peut rater un tour sans cause) ; écouter l'état du Bluetooth en continu dans le service (consomme sans rien apporter de plus qu'une lecture par tour).
## 2026-12-05 : cadran des 24 dernières heures

Contexte : la fiche d'une pièce donnait la courbe des jours et la journée type, mais rien pour lire d'un coup d'œil la dernière journée.
Décision : `room_day_dial.dart` moyenne, par heure d'horloge, les relevés de tous les capteurs de la pièce sur les 24 heures avant « maintenant ». La fiche pièce les montre en 24 barres (`RoomDayBars`, minuit à gauche) : la hauteur et la couleur suivent la température (rampe du champ de chaleur), le plus bas et le plus haut sont écrits avec leur heure, l'heure en cours est cerclée, le jour et les heures creuses sont deux liserés à icône. Une heure sans relevé reste un trait gris : rien n'est interpolé. L'anneau d'origine a été retiré : on ne le lisait pas sans légende.
Écarté : une frise rectiligne (la courbe existe déjà) ; prolonger sur 48 heures (deux relevés se superposeraient sur une même case).
## 2026-12-05 : la pièce en 3D sous la coupe

Contexte : la vue 3D (`room_view_3d.dart`) existait sans être affichée.
Décision : `RoomViews` la place sous la vue de côté, avec la même hauteur (fiche, sinon 2,5 m) et le même étagement de 0,3 °C par mètre, pour que les deux vues montrent la même estimation. On la fait tourner au doigt, un bouton la remet de face.
Écarté : un écran séparé (la fiche montre déjà dessus, côté et 3D d'un coup d'œil).
## 2026-12-06 : une pause du plan choisie par l'utilisateur

Contexte : la pause automatique de 3 h après un geste manuel ne couvre ni une soirée où l'on veut tout régler soi-même, ni une nuit.
Décision : `plan_pause.dart` porte la règle (3 h, 8 h, jusqu'à 6 h du matin) ; la fin de pause vit dans `pause-plan.json`, un fichier à part comme les objectifs, que l'appli et le service relisent à chaque tour. `tick` et `tickOnecta` n'envoient plus rien en pause, les alertes continuent.
Écarté : un champ de plus dans `PlanSettings` (treize constructeurs à recopier, et le service ne relit pas ces réglages à chaque tour).

## 2026-12-06 : le journal dit ce que raconte une exception simple

Contexte : l'essai complet affichait « Bluetooth : en échec, erreur : _Exception » : le type seul ne dit rien, alors que la bibliothèque Bluetooth y met « Bluetooth must be turned on ». Les journaux ne gardaient volontairement que le type, pour ne jamais écrire une adresse ou un jeton.
Décision : `errorKind` garde le type, et ajoute le texte uniquement pour l'`Exception` simple, s'il est court et sans `/ : @ =` ni retour à la ligne (donc sans adresse, ni jeton, ni réponse de serveur).
Écarté : afficher `toString()` de toute erreur (réponses de serveur, adresses).
## 2026-12-06 : l'historique dit pourquoi le plan a agi

Contexte : le 5 décembre, le plan a mis la clim du salon en froid sans que rien, dans l'historique, dise pourquoi ; il a fallu reconstituer la température lue et la cible à partir des sondes.
Décision : chaque commande envoyée par le plan aux clims du cloud porte sa raison, la température de pièce lue et la cible : `clim Salon canapé : mode froid (plan : confort, pièce à 24,5 °C, cible 18,0 °C)`. Les gestes manuels n'ont pas ce suffixe.
Écarté : un journal du plan séparé (un deuxième endroit où chercher, alors que l'historique des commandes est déjà l'écran qu'on ouvre).
## 2026-12-06 : le menu garde ce qu'on règle rarement

Contexte : avec quatre onglets, les écrans rares (emplacements, calendrier, chantier, entretien, analyses) étaient rangés en tête des onglets Appareils et Maison, mélangés à l'usage de tous les jours : on ne savait plus où chercher.
Décision : chaque chose a un seul endroit. Le Menu réunit ce qu'on règle rarement : « Ma maison » (maison, emplacements, calendrier, chantier, entretien), analyses, données, appli. Appareils garde les capteurs, les clims, le poêle et les relais ; Maison garde les pièces et le plan.
Écarté : garder des raccourcis en double dans les onglets (deux chemins pour le même écran, on ne sait plus lequel est le bon).
## 2026-12-06 : accueil de départ en trois étages

Contexte : l'accueil de départ commençait par une bande d'état puis les raccourcis, avant la météo ; les blocs de « ce qui tourne » et des pièces étaient dispersés. Rémi cherchait ce qu'il voulait.
Décision : ordre de départ : météo (carte Aujourd'hui), chiffres de la maison, ce qui demande de l'attention ; puis ce qui est allumé, les raccourcis et les pièces ; puis conseils, chiffres détaillés, plan et pièces froides. La météo reste en tête. Un accueil déjà réglé n'est pas touché : « Réinitialiser » dans le réglage de l'accueil applique le nouvel ordre.
Écarté : migrer d'office les accueils déjà réglés (on ne défait pas ce que l'utilisateur a choisi).
## 2026-12-06 : une recherche accessible depuis l'accueil

Contexte : la recherche des écrans, des capteurs et des pièces n'existait que dans l'onglet Capteurs et le Menu ; on cherchait un écran sans savoir où il était rangé. Google Home et Home Assistant gardent la recherche en permanence sous la main.
Décision : une loupe dans la barre de l'accueil ouvre la même recherche que l'onglet Capteurs, avec en plus une famille « Pièces » qui ouvre la fiche de la pièce. Pas de nouvel écran de recherche.
Écarté : une barre de recherche fixe dans les quatre onglets (elle prendrait de la place à chaque écran pour un usage ponctuel).
## 2026-12-06 : les alertes se lisent sur la pièce concernée

Contexte : une alerte de gel ou de capteur muet n'était visible que dans le bloc de l'accueil ; en ouvrant la pièce, rien ne disait qu'il y avait un problème.
Décision : `room_alerts.dart` range les alertes déjà calculées par `dashboardAlerts` selon la pièce de leur capteur ; la liste des pièces et la fiche les montrent. Aucun nouveau calcul d'alerte, aucune nouvelle notification : seul l'endroit d'affichage change.
Écarté : des alertes propres à chaque pièce (deux sources de vérité) ; une pastille sur le dessin du plan (le plan n'a pas la place d'un message lisible, la pièce l'ouvre déjà).
## 2026-12-06 : la fiche d'une pièce porte les commandes de ses appareils

Contexte : pour régler la clim du salon, il fallait quitter la fiche du salon pour le plan ou l'onglet Appareils.
Décision : `room_devices.dart` range les appareils d'une pièce (posés dessus sur le plan, puis ceux que l'appli y range déjà) ; `RoomDevicesSection` les montre avec `DeviceControls`, les mêmes commandes que la feuille d'un appareil du plan, extraites pour ne pas les écrire deux fois. Les commandes passent par `PlanCommands`, donc budget Onecta, lecture seule et pauses entre appuis s'appliquent comme ailleurs.
Écarté : une copie des boutons dans la fiche (deux comportements à tenir à jour) ; un écran Appareils filtré par pièce (c'est justement le détour qu'on retire).
## 2026-12-06 : la barre des capteurs garde trois actions

Contexte : avec six icônes dans la barre, le titre de l'écran des capteurs était réduit à « C… » sur un téléphone étroit.
Décision : la recherche, l'actualisation et le Bluetooth restent visibles, l'aide et l'affichage de la liste vont dans un menu « Plus d'options ». Sur la vue de dessus d'une pièce, le voile des pièces voisines vient de la couleur du texte du thème, à 40 %, au lieu d'un bleu presque noir fixe.
Écarté : retirer l'aide (elle est utile aux premiers lancements) ; réduire la taille du titre (le texte resterait illisible à côté de six boutons).
## 2026-12-06 : les favoris vivent dans le fichier de l'accueil

Contexte : épingler une clim ou une pièce sur l'accueil demandait un endroit où ranger la liste.
Décision : `accueil.json` reçoit une liste `favorites` de clés texte (`piece:<nom>`, `appareil:<type>:<ref>`) ; un favori dont la source a disparu n'est pas montré, sans être effacé, pour qu'une clim déconnectée un soir retrouve sa place. Le bloc `favorites` apparaît au premier favori, après le bandeau d'état, car un accueil déjà personnalisé ne reçoit pas les nouveaux blocs de départ.
Écarté : un fichier de plus (l'accueil est déjà relu et écrit de façon sûre) ; des favoris par clé numérique (une clé lisible se débogue dans le fichier).

## 2026-12-06 : dérive d'interface signalée, pas bloquée

Contexte : les captures sont régénérées à chaque push sur main, mais rien ne montrait qu'une branche changeait l'aspect d'un écran.
Décision : sur les pull requests, le workflow compare octet à octet les captures régénérées à `docs/captures` et écrit la liste des écrans différents dans le résumé du job. Le job n'échoue pas : un changement voulu d'interface est normal.
Écarté : des golden tests bloquants dans `flutter test` (les polices et le rendu varient d'une machine à l'autre, chaque changement d'interface obligerait à régénérer des dizaines d'images à la main).
## 2026-12-06 : le téléphone de poche surveille le relais

Contexte : hors de la maison, la seule source des relevés est le téléphone relais ; s'il s'éteint ou perd le Bluetooth, plus rien ne remonte et rien ne le dit.
Décision : à chaque lecture du dossier d'échange, `relayPhoneSilentAlert` compare l'heure du relevé le plus récent venu du relais à l'heure courante ; au bout de trois heures, une alerte « Téléphone relais muet » est notée dans l'historique et notifiée, une fois par tranche de six heures comme les autres alertes. Sans aucun relevé jamais reçu, rien ne se déclenche (pas de relais installé).
Écarté : une alerte déposée par le relais lui-même (s'il est éteint, il ne peut pas la déposer) ; un seuil plus court (les relevés arrivent toutes les dix minutes, mais la synchronisation du dossier prend parfois une heure).
## 2026-12-06 : une panne commune fait une notification, pas dix

Contexte : couper le Bluetooth du téléphone rend tous les capteurs muets d'un coup ; chacun envoyait sa notification.
Décision : `groupAlerts` réunit, à partir de trois, les capteurs muets, les capteurs figés et les clims injoignables en une alerte par sorte, juste avant la notification. L'historique et l'écran des pièces gardent une ligne par capteur, les heures calmes et les niveaux choisis s'appliquent avant le regroupement.
Écarté : regrouper aussi le gel et l'humidité (chaque pièce demande sa propre action) ; un seuil réglable dans les réglages (pas de besoin avéré, le paramètre existe dans la fonction).
## 2026-12-06 : la position d'un garage ou d'un Velux est une estimation avec sa confiance

Contexte : le garage et les Velux se commandent par impulsion, comme une télécommande ; le relais ne renvoie aucun état. Home ne savait pas dire si la porte était ouverte.
Décision : `relay_state.dart` déduit la position des ordres envoyés depuis la dernière confirmation faite à la main. Un appui qui alterne inverse la position, sauf pendant la course de la porte (il l'arrête, position inconnue) ; ouvrir et fermer la fixent ; arrêter l'efface. La confiance passe à « douteux » après trois ordres sans confirmation ou après 24 h, parce qu'une télécommande a pu agir sans Home. Les positions vivent dans `relais-etat.json`, rattachées au boîtier et à la sortie, pas au nom.
Écarté : afficher une position sans niveau de confiance (elle serait fausse dès le premier appui à la télécommande) ; un capteur d'ouverture obligatoire (pas de matériel pour l'instant, mais une confirmation par capteur pourra remplacer le bouton).
## 2026-12-06 : le soleil prévu se lit comme une estimation, jamais comme une commande

Contexte : la fiche du salon annonce de la chaleur gratuite quand le soleil frappe la verrière ; il fallait un calcul réel, avec une hypothèse visible.
Décision : `solar_gain.dart` additionne le rayonnement prévu des quatre prochaines heures (`shortwave_radiation`, demandé avec les conditions, même serveur et mêmes coordonnées) et le convertit en degrés avec un gain fixe de 0,12 ° par heure et par 100 W/m². Il en tire un conseil (baisser le chauffage, ne rien allumer, se protéger), jamais un ordre à un appareil.
Écarté : apprendre le gain par pièce dès maintenant (il faut d'abord archiver le rayonnement à côté des relevés) ; commander la clim ou les Velux (une estimation ne justifie pas une action).

## 2026-12-07 : unités des PDF, pas du journal des commandes

Contexte : les PDF écrivaient toujours en °C, même en °F choisi dans l'apparence.
Décision : chaque fonction de PDF de températures reçoit un `Units` facultatif (°C sans lui) ; l'interface lui passe `UnitsScope`. Les valeurs restent en °C dans les données, la conversion se fait à l'écriture.
Écarté pour l'instant : le journal des commandes (« consigne 21,0 °C ») et la chronologie, dont le texte est enregistré au moment de la commande ; les convertir demande de stocker la valeur plutôt que la phrase.
## 2026-12-07 : pas de second calcul d'air chaud en hauteur

Contexte : un calcul d'écart haut/bas avec hauteurs de capteurs en mètres avait été ajouté (`stratification.dart`), sans affichage.
Décision : il est retiré. `room_spots.dart` donne déjà l'écart sol/hauteur par pièce, avec le conseil, à partir de la position du capteur (sol, hauteur d'homme, haut, près d'une source de chaleur) ; une saisie de hauteur en mètres ferait double emploi.
Écarté : afficher l'écart du moment en plus de la moyenne sur 24 h (même information, moins stable).
## 2026-12-07 : le widget du plan lit un fichier déjà colorié

Contexte : le widget natif ne peut pas réutiliser les widgets Flutter du plan ; il dessine une image avec `Canvas`.
Décision : le relevé en arrière-plan écrit `plan-widget.json` (zones en mm, température, couleur ARGB) à côté de `widget.json` ; le Kotlin ne calcule rien, il met à l'échelle et dessine. Un étage à la fois : par défaut celui qui a le plus de pièces relevées, puis un toucher passe au suivant (le choix est gardé dans les préférences du widget). Sans plan ou sans relevé, le fichier est supprimé et le widget le dit.
Écarté : copier l'échelle de couleurs en Kotlin (deux sources à garder d'accord ; un test vérifie que la copie Dart suit `plan_heat.dart`) ; un widget par étage ; un toucher sur une pièce précise (une image n'a pas de zones cliquables).

## 2026-12-07 : une ouverture ne se ferme seule que si l'utilisateur l'a demandé

Contexte : Velux et garage restent parfois ouverts quand la maison se vide ; la position n'est qu'une estimation.
Décision : réglage par bouton, « rien » par défaut. `relayAwayTasks` ne ferme que si la position est ouverte avec une confiance confirmée ou estimée, si l'appui ferme (fermer ou bascule) et si ce n'est pas le garage ; sinon la tâche devient une alerte, une par ouverture et par absence. Exécuté dans l'appli et dans le service d'arrière-plan, comme l'arrêt du poêle.
Écarté : fermer sur position douteuse (une bascule pourrait ouvrir) ; fermer le garage (la confirmation à chaque commande reste la règle) ; une consigne globale pour tous les relais (un Velux de cave et un Velux de chambre n'ont pas le même risque).
## 2026-12-07 : pastilles d'alerte du plan, gel et fenêtre d'abord

Contexte : les alertes se lisent dans une liste ; le plan montre la température mais pas où ça ne va pas.
Décision : `planBadges` relie chaque alerte de gel ou de fenêtre à la pièce de son capteur et en garde la plus grave par pièce ; le plan de l'accueil (champ de chaleur et cases) les dessine avec une icône et un texte pour le lecteur d'écran, la couleur ne portant pas seule le sens.
Écarté pour l'instant : « Velux ouvert sous la pluie » (l'état estimé d'un Velux n'est pas relié à une pièce, ni la pluie aux alertes) ; les pastilles sur la fiche d'une pièce et sur le plan complet.

## 2026-12-11 : pas de sauvegarde automatique Android

Contexte : sans `allowBackup`, Android sauvegarde le dossier privé de l'appli chez Google, donc aussi `onecta.json` (secret Daikin) et `pont-pc.json` (jeton du pont PC), alors qu'ils ne doivent partir dans aucune sauvegarde.
Décision : `android:allowBackup="false"` dans le manifeste. La sauvegarde de l'appli (écran Sauvegarde, fichier choisi par l'utilisateur) reste le seul moyen de déplacer ses données.
Écarté : `dataExtractionRules` qui n'excluraient que les deux fichiers (une règle oubliée pour un futur fichier secret suffirait à le fuiter) ; `intl: any` laissé tel quel, `flutter_localizations` en impose la version exacte.

## 2026-12-12 : sauvegarde chiffrée par mot de passe, en Dart pur

Contexte : le fichier de sauvegarde contient les identifiants Daikin et les adresses de la maison en clair, et part sur un cloud ou une clé.
Décision : bibliothèque `cryptography` (Dart pur) ; PBKDF2-HMAC-SHA256 à 120 000 tours puis AES-256-GCM, le nombre de tours est écrit dans le fichier pour pouvoir le relever plus tard. Bouton séparé « sauvegarde chiffrée » : la sauvegarde en clair reste possible.
Écarté : écrire le chiffrement à la main ; chiffrer aussi l'archive automatique (elle n'a pas de mot de passe à demander) ; ranger le mot de passe (le but est qu'il ne soit nulle part).
## 2026-12-12 : une clim réglée hors de l'appli est constatée, puis laissée tranquille

Contexte : une clim se commande à la télécommande ou dans l'appli du constructeur autant que dans Home ; le module Daikin ne dit pas qui a commandé.
Décision : à chaque lecture, un changement de marche, de mode ou de consigne que l'appli n'a pas envoyé est noté dans l'historique des commandes (source « hors de l'appli »). Les commandes envoyées par l'appli ou par le service d'arrière-plan s'excluent par le journal partagé (trois minutes). Le plan retient ensuite ses commandes de confort et de règle pour cette clim pendant trois heures ; fenêtre ouverte et absence passent toujours.
Écarté : deviner la télécommande (rien ne la distingue de l'appli du constructeur ou d'un programme du module) ; une durée de pause réglable (trois heures comme les réglages manuels du cloud).

## 2026-12-12 : liaison Bluetooth bloquée en arrière-plan

Contexte : les journaux du 5 au 12 décembre montrent des interruptions du relevé de 1 à 12 heures. Pendant ces tours, les quatre connexions finissent en délai dépassé sans qu'aucun état de connexion (même « connecting ») ne remonte, et l'écoute des annonces n'entend aucun capteur. Les tours qui réussissent remontent toujours des états. Appli ouverte, tout repart.
Décision : un tour où aucun capteur ne répond et où aucun état de connexion ne remonte est dit bloqué ; après deux tours bloqués de suite, la liaison du service est remise à zéro (`deinitialize` puis `initialize` du plugin) et le journal le note.
Écarté : relancer le Bluetooth du téléphone (pas permis à une appli) ; réveiller le téléphone (consomme la pile). Reste à confirmer sur le téléphone : si la remise à zéro suffit, les interruptions longues disparaissent ; sinon la cause est côté Android (économie d'énergie, analyse sans filtre écran éteint) et le journal dira ce qu'il en est.
## 2026-12-12 : changement hors de l'appli sur les clims du cloud

Contexte : une clim réglée à la télécommande n'était repérée que sur le réseau local ; pour le cloud Daikin, l'écran pouvait montrer un état vieux d'une heure sans le dire.
Décision : à chaque lecture, l'état est comparé à la lecture précédente de moins de 30 minutes. Un écart sans commande de l'appli ou du service d'arrière-plan depuis cette lecture (journal partagé) est noté « hors de l'appli » et met la clim en pause du plan 3 heures. L'heure de la dernière lecture est affichée.
Écarté : comparer avec l'état enregistré après une longue absence (trop de gestes possibles entre-temps, dont ceux du service) ; lire plus souvent (limite de requêtes du jour de Daikin).


## 2026-12-12 : archive automatique chiffrée par clé de récupération

Contexte : l'archive hebdomadaire est en clair dans le dossier de l'appli, alors qu'elle contient relevés, adresses et réglages. Un mot de passe ne convient pas : le service d'arrière-plan écrit l'archive sans que personne ne soit là pour le saisir.
Décision : chiffrement à clé publique. L'appli crée une paire de clés, ne range que la clé publique (`cle-archive.pub`) et montre une seule fois la clé de récupération (la graine privée), notée avant l'activation. Chaque archive utilise une clé éphémère X25519, HKDF-SHA256 et AES-256-GCM. Le nom du fichier ne change pas, donc la rotation des quatre dernières et « restaurer la dernière archive » marchent comme avant ; la restauration demande la clé quand l'enveloppe est chiffrée. Le texte est vérifié avant chiffrement, car l'appli ne peut plus relire le fichier écrit.
Écarté : un mot de passe gardé dans l'appli (il serait à côté du fichier qu'il protège) ; chiffrer avec une clé du Keystore (perdue avec le téléphone, donc inutile pour restaurer).

## 2026-12-13 : palier de pile lu dans l'annonce Bluetooth

Contexte : l'appli du fabricant montre la pile de chaque capteur sans lire de caractéristique. Une capture HCI (annonces étendues) des quatre TP357S donne toujours les mêmes octets de fin, `22 0b 01`, avec une pile pleine à l'écran.
Décision : le palier se lit dans l'annonce, sans connexion : les deux bits de poids faible de l'octet 4 des données du fabricant (0 faible, 1 moyenne, 2 pleine). Il est rangé dans `piles.json`, et chaque changement de palier dans `piles-historique.json`, pour estimer la durée d'un palier après une première baisse.
Écarté : un pourcentage (l'annonce n'en donne pas) ; lire une caractéristique (une connexion de plus par capteur et par tour). Seul « pleine » est confirmé sur du réel ; « moyenne » et « faible » restent à confirmer sur un capteur dont la pile baisse, et l'alerte de pile faible le dit.

## 2026-12-13 : signal Bluetooth relevé au plus une fois toutes les 10 minutes

Contexte : le signal (RSSI) de chaque annonce dit si un capteur est trop loin du téléphone, première cause des capteurs muets. L'appli ne voit qu'une annonce par capteur et par tour de relevé : l'intervalle entre annonces ne se mesure pas.
Décision : un relevé de signal est gardé par capteur au plus toutes les 10 minutes, pendant 7 jours et dans la limite de 1000 (`signal.json`). La régularité se dit en heures où le capteur a été vu sur 24.
Écarté : garder chaque annonce (fichier réécrit à chaque tour, sans gain) ; mesurer l'intervalle des annonces (pas observable ici).

## 2026-12-13 : les analyses de courbes sont des indices, jamais des règles

Contexte : refroidissement de nuit, décalage entre pièces, froid d'une fenêtre qui gagne les voisines et nuits qui ressemblent à une pièce occupée se déduisent des seules courbes.
Décision : ces calculs restent en Dart pur, l'écran les présente comme des indices, et aucun ne commande un appareil. La présence n'est jamais écrite comme un constat.
Écarté : brancher la présence probable sur le chauffage ou le plan (le signal est trop faible : une pièce voisine chauffée ou une fenêtre donnent des courbes proches).

## 2026-12-13 : l'APK ne se construit sur une PR qu'avec l'étiquette « apk »

Contexte : la construction de l'APK prend plus de vingt minutes à froid et tournait sur chaque PR empilée, à chaque poussée, derrière la mise en forme automatique.
Décision : sur une PR, le job APK ne tourne que si elle porte l'étiquette `apk` (changement Kotlin, Gradle ou manifeste) ; sur main et à la demande, toujours, donc la préversion pour Obtainium ne change pas. L'analyse et les tests couvrent le reste du Dart.
Écarté : retirer l'APK de la CI des PR sans étiquette de repli (un changement natif ne serait vu qu'après la fusion).

