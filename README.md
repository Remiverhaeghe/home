# Home

Application Android qui suit la température et l'humidité de la maison à partir de thermo-hygromètres. Tout reste sur le téléphone : pas de compte, pas de serveur, rien sur Internet par défaut. L'accès réseau sert à parler aux climatisations, au poêle et aux relais sur le Wi-Fi de la maison ; la météo extérieure est la seule exception, désactivée au départ (voir `docs/decisions.md`).

Home sert de tableau de bord. Atelier, de son côté, s'en sert pour savoir quand une pièce est assez sèche pour poser un parquet ou une peinture : les deux applis échangent le même fichier JSON.

## Ce que fait Home

- Lecture en direct des thermo-hygromètres ThermoPro TP357 en Bluetooth : les mesures s'ajoutent aux relevés tant que l'écran « Capteurs à portée » est ouvert.
- Widget d'écran d'accueil : température et humidité de pièces au choix (six au plus, selon la taille du widget), rafraîchi au plus toutes les 30 minutes par Android, lu dans `widget.json` écrit par le relevé en arrière-plan (suivi des capteurs activé).
- Widget des programmations : les cinq prochaines programmations horaires de clim (celles de demain une fois la journée finie), lues dans `programmations-widget.json` écrit par le relevé en arrière-plan. Une notification prévient une fois par jour quand les requêtes du cloud Onecta atteignent 150 sur 200.
- Widget du plan : les pièces d'un étage dessinées de dessus, colorées par leur température (bleu au froid, ambre au chaud) avec nom et valeur. Il s'ouvre sur l'étage qui a le plus de pièces relevées ; un toucher passe à l'étage suivant, le bouton « Home » ouvre l'appli. Lu dans `plan-widget.json`, écrit par le relevé en arrière-plan avec `widget.json` ; relu toutes les cinq minutes.
- Relevé en arrière-plan : un service Android relève les capteurs suivis toutes les 5 minutes, appli fermée, avec une notification discrète.
- Courbes par jour et extrêmes sur les quatorze derniers jours, en touchant la carte d'un capteur.
- Courbes lisibles : graduations avec leur unité (°C, %), dates ou heures en dessous, valeur du point au toucher, et choix de la période (24 h, 7 jours, 30 jours, tout) sur la fiche d'une sonde.
- Menu : ce qui se règle rarement est réuni au Menu (Ma maison : maison, emplacements, calendrier, chantier, entretien ; analyses ; données ; appli). Les onglets Appareils et Maison ne gardent que l'usage de tous les jours.
- Accueil de départ en trois étages : l'état (la météo d'abord, les chiffres, ce qui demande de l'attention), ce qu'on fait tous les jours (ce qui est allumé, raccourcis, pièces), puis le détail. Une loupe en haut ouvre la recherche des pièces, des capteurs et des écrans.
- Navigation : barre du bas à trois onglets (Appareils ouvre des tuiles : capteurs, clims, poêle, entretien, analyses). Accueil, aux blocs choisis et ordonnés par l'utilisateur (réglage en haut de la page, rangé dans `accueil.json`, repris par la sauvegarde) : une carte « Aujourd'hui » qui réunit le saint du jour, la météo et le soleil ; ou, à part, météo, soleil (lever, coucher, durée du jour et un schéma où le soleil avance au fil de l'heure, calculé sur la position de la maison sans réseau), saint du jour avec les fêtes mobiles et civiles, chiffres de la maison (température moyenne, plus froide, plus chaude, humidité) ; en option, alertes en cours (le bloc « À surveiller » les trie par gravité et disparaît sans alerte), état du poêle, budget du chantier et raccourcis des pièces (touche une pastille pour ouvrir la fiche), Capteurs (la liste, avec un raccourci vers le menu), Menu (les réglages, les données et sauvegardes et l’appli, avec une recherche qui trouve tous les écrans, aussi ceux rangés en tête des onglets Appareils et Maison : service de relevé, seuils de détection d'une fenêtre ouverte, échange, accès, journaux). « À propos » s’ouvre depuis Réglages et ne garde que la version et les nouveautés ; tous les journaux (erreurs, rapport de problème, réglages, détail, commandes, alertes) sont dans l’écran Journaux, un onglet chacun. Quand tous les capteurs sont muets en même temps, le journal des erreurs écrit un seul épisode avec la cause probable (Bluetooth coupé, économie de batterie…), une ligne à la reprise, et une notification après 2 h.
- Navigation : barre du bas à trois onglets. Accueil, aux blocs choisis et ordonnés par l'utilisateur (réglage en haut de la page, rangé dans `accueil.json`, repris par la sauvegarde) : météo dehors, soleil (lever, coucher, durée du jour et un schéma où le soleil avance au fil de l'heure, calculé sur la position de la maison sans réseau), saint du jour avec les fêtes mobiles et civiles, chiffres de la maison (température moyenne, plus froide, plus chaude, humidité) ; en option, alertes en cours (le bloc « À surveiller » les trie par gravité et disparaît sans alerte), état du poêle, budget du chantier et raccourcis des pièces (touche une pastille pour ouvrir la fiche), un bloc « Conseils du jour » (gel, chaleur, nuit plus froide, d'après les prévisions ; il disparaît sans conseil), un bloc « En marche » qui liste les clims et le poêle allumés et règle leur consigne d'un toucher (les clims éteintes s'y allument à 21 °C d'un geste), Appareils (la liste des capteurs et, en tête, les clims, le poêle et le pilotage, avec un raccourci vers le menu), Menu (les réglages, les données et sauvegardes et l’appli, avec une recherche qui trouve tous les écrans, aussi ceux rangés en tête des onglets Appareils et Maison : service de relevé, seuils de détection d'une fenêtre ouverte, échange, accès, journaux). « À propos » s’ouvre depuis Réglages et ne garde que la version et les nouveautés ; tous les journaux (erreurs, rapport de problème, réglages, détail, commandes, alertes) sont dans l’écran Journaux, un onglet chacun.
- Accueil, bandeau d'état : la plage de températures des pièces (la plus fraîche à la plus chaude), les alertes, les clims et le poêle allumés, la tendance de la semaine. Le fond de l'accueil se teinte légèrement : bleu quand la moyenne des pièces passe sous 18,5 °C, ambre à partir de 23 °C, rouge quand une alerte est en cours.
- Accueil, météo : conditions du moment (ciel en icône colorée, ressenti, vent, pluie, neige) et trois jours à venir (extrêmes, pluie, neige, vent fort), tout de la même requête à Open-Meteo, avec les seules coordonnées de la maison. Le ciel du bloc « Soleil » suit la météo : pluie, neige, brouillard, orage, gel et vent s'animent, le ciel se couvre, le soleil se voile ; sans arc, le soleil ou la lune dans le ciel, la lune avec sa vraie phase, la part éclairée et la prochaine pleine lune écrites dessous, l'aube et le crépuscule teintés. Un toucher sur un jour à venir donne le détail heure par heure.
- Journal détaillé : relevés, service d'arrière-plan et climatisations (permission du réseau local, chaque requête, recherche) sont notés, avec la version de l'APK en tête des exports (voir « À propos »).
- Rôle de l'appareil dans « À propos » : normal, ou relais pour un appareil resté à la maison (en suspens, en attente d'un serveur à la maison ; voir `docs/decisions.md`).
- Fiabilité et dépannage : temps de réponse des clims, du poêle et des relais, carte des trous de relevé sur 30 jours (trous en pointillés sur les courbes), « Tout tester » (service, batterie, réseau local, Bluetooth, clims, poêle), journal filtrable par sujet ou par mot, chronologie des alertes et des commandes, trace des tours Bluetooth gardée une dizaine de jours (retards, capteurs entendus et lus, appli ouverte ou non) et résumée dans le rapport de problème.
- Passerelle de la maison : une Arduino UNO Q relève les capteurs quand le téléphone est loin, et Home reprend ses relevés sur le Wi-Fi pour combler les trous des courbes et signale quand elle se tait (voir [docs/passerelle-uno-q.md](docs/passerelle-uno-q.md)).
- Pont vers le PC : le rapport de problème, la sauvegarde, les fichiers d'échange et tous les journaux se déposent par le Wi-Fi de la maison dans un dossier d'un ordinateur, sans envoi manuel (voir [docs/pont-pc.md](docs/pont-pc.md)).
- Écran de diagnostic de l'historique du capteur, qui affiche les trames brutes pour vérifier leur décodage (voir [docs/tp357.md](docs/tp357.md)).
- Climatisations par le cloud Daikin Onecta (Chauffage, Climatisations, icône du nuage), affichées avec la même carte que celles du réseau : pour les modules qui refusent l'accès local ; voir [docs/onecta.md](docs/onecta.md). Leur température de pièce est rangée avec les autres sondes.
- Climatisations du cloud Onecta : vitesse du ventilateur et sens du flux d'air (horizontal, vertical) sur la carte, pour les réglages que l'unité annonce comme modifiables ; chaque appui coûte une requête du quota du jour.
- Capteurs : icône de pile (palier lu dans l'annonce Bluetooth), notification de pile faible, signal Bluetooth par capteur et estimation de l'autonomie dans Santé des lectures ; icône de chaque pièce au choix ; « Ce que disent les courbes » dans l'entretien des capteurs (refroidissement de nuit, décalage entre pièces, présence probable).
- Climatisations Daikin à module BRP069 : état, marche/arrêt, mode (auto, froid, chaud), consigne, et lien avec le capteur de la même pièce (voir [docs/daikin.md](docs/daikin.md)).
- Pilotage : une température souhaitée par pièce et par profil (confort, nuit, éco, absent), un planning de la semaine par pièce, la détection d'une fenêtre ouverte (la clim se met au repos), des règles de seuil sur l'humidité et la température, avec en plus des conditions combinées (état du poêle, mesure d'un autre capteur) lues en logigramme, et la température extérieure lue sur la clim pour ne pas chauffer l'été ni refroidir l'hiver. Le plan s'applique toutes les 5 minutes, appli ouverte ou fermée (le service d'arrière-plan prend le relais).
- Mode vacances : la maison est tenue hors gel pendant l'absence, puis remonte en température la veille du retour.
- Chauffage, « Prête à quelle heure ? » : pour une pièce, une température et une heure choisies, l'heure où lancer le chauffage d'après les montées déjà mesurées (rien sans assez de relevés).
- Chauffage, suite du bilan : heure de départ d'après l'inertie mesurée, facture réelle contre estimation, week-end tranquille en un geste, fin de mois, clims plus lues depuis longtemps, score de confort sur 7 jours.
- Programmations horaires des clims (Pilotage, carte de pièce) : à heure fixe et certains jours, marche dans le mode voulu (auto, chaud, froid, sec, ventilation) avec consigne, ou arrêt, indépendamment de toute température et appli fermée ; le service d'arrière-plan relit le cloud Onecta toutes les 45 minutes quand le plan suit une clim du compte, et le plan se rabat sur la sonde de la clim quand le capteur relié est périmé.
- Plan de la maison (Maison, Plan de la maison) : pièces en rectangles dimensionnés, un étage à la fois, glissées et aimantées aux voisines, découpées en zones (voir [docs/plan-maison.md](docs/plan-maison.md)). Capteurs, clims (locales et Onecta), poêle et boutons Velux ou garage se posent dans une pièce et se glissent à leur place, avec leur état en direct ; toucher un appareil donne ses réglages (marche, consigne, appui sur un Velux ou le garage) ; une pièce ou une zone se commande d'un coup (tout allumer, tout éteindre, consigne commune des clims) et une pièce garde ses scènes (« Nuit », « Confort »). Des meubles, équipements et ouvertures se dessinent pour mieux voir la pièce (table rectangulaire ou ronde, chaise, canapé, lit, étagère, escalier, clim, poêle à pellets, porte, double porte, fenêtre, porte-fenêtre, baie vitrée, autre) : on les choisit dans une liste, on les glisse, on les tourne et on règle leur taille ; les portes et fenêtres se collent aux murs. Une image de fond (le schéma à main levée, par exemple) se pose sous le plan : choisie dans la galerie, réglée en transparence et en largeur, recalée sur les pièces ou glissée à la main. L'écran « Mesures » (puce à côté des étages) saisit en mètres les dimensions réelles de chaque zone, donne la surface de chaque pièce et de l'étage, et montre l'image de fond en filigrane sur un aperçu pour contrôler les cotes. Le plan s'exporte en image PNG. Un bouton bascule en vue isométrique : tous les étages l'un au-dessus de l'autre, un toucher ouvre la pièce. Un autre bouton colore chaque pièce du bleu à l'ambre selon la moyenne de ses capteurs et affiche sa température, à plat comme en isométrique. Sur l'accueil, quand au moins deux capteurs sont posés sur l'étage, le plan en petit devient un champ de chaleur : la température estimée entre les capteurs, une courbe fine tous les demi-degrés, la chaleur qui s'arrête aux murs (un capteur pèse six fois plus dans sa propre pièce). Le poêle allumé ajoute une bosse de chaleur autour de lui ; une clim allumée en ajoute une (ou en creuse une quand elle rafraîchit) d'après l'écart entre sa consigne et la pièce. L'onglet Maison ouvre sur le même champ, foyers compris, avec un curseur qui rejoue les dernières 24 heures d'après les relevés gardés. La fiche d'une pièce la montre de dessus (le champ resserré sur elle, les voisines estompées) et de côté (une coupe du sol au plafond, l'écart de hauteur étant estimé) sur un même écran. Le plan part de tes pièces saisies et s'enregistre dans `plan-maison.json`, inclus dans la sauvegarde.
- Liste des lieux (Maison, Lieux) : les noms de pièces proposés quand tu ranges un capteur ou dessines une pièce du plan, pour que tous parlent des mêmes pièces. Un nom saisi à la main s'ajoute à la liste ; renommer un lieu le change sur les capteurs et le plan. Fichier `lieux.json`, inclus dans la sauvegarde.
- Entretien des capteurs : capteurs muets depuis plus de sept jours archivés dans un fichier, étalonnage de deux capteurs côte à côte avec décalage conseillé ; sur la fiche d'un capteur, journée type (semaine contre week-end) et même période l'an dernier.
- Recherche, aide contextuelle et visite guidée : une loupe trouve un capteur, une pièce ou un écran ; un bouton « ? » explique chaque écran principal ; les cartes passent sur deux colonnes sur tablette ; l'appli est entièrement traduite en anglais.
- Android natif : boutons « Absent » et « Retour » dans la notification du service, sur le widget, dans la tuile des réglages rapides et dans les raccourcis d'appli ; widget d'une pièce avec mini-courbe de 24 h. Les demandes passent par `commandes_natives.jsonl`, prises par le service (au tour suivant) ou par l'appli (à l'ouverture).
- Affichage mural : une tablette accrochée montre chaque pièce en grand (température, humidité, consigne) en paysage et plein écran, l'écran restant allumé ; gros boutons pour allumer, éteindre et régler la consigne par 0,5 °C ; un bandeau en bas liste les clims et le poêle en marche.
- Air et capteur : point de rosée, humidité absolue, cycles, emplacement suspect, jours sans relevé, étalonnage sur un thermomètre de référence.
- Chauffage, saisons et détails : coût d'un degré, deux saisons côte à côte, montée en température qui ralentit, nuits, fenêtres, objectif de saison, export CSV.
- Pièces : quand les capteurs d'une pièce sont figés (téléphone absent), la température vient des clims de la pièce.
- Courbe détaillée d'un capteur : la clim de la pièce, en pointillés, dans les trous de mesure ; pastille « Figé » sur les pièces sans relevé récent.
- Accueil : un feu par pièce (vert, orange, rouge, ou pause grise si les capteurs sont figés), lisible aussi sans la couleur grâce à la forme.
- Widget d'écran d'accueil de l'énergie de la semaine : la roue des clims et du poêle, sans ouvrir l'appli.
- Bilan du chauffage : une roue de la semaine donne la part des clims et du poêle dans l'énergie consommée.
- Bilan du chauffage : dépense estimée à la fin du mois (clim et poêle) et rappel de commande de pellets sous trois semaines d'autonomie.
- Séchage d'une chape ou d'un enduit : suivi de l'humidité de l'air de la pièce depuis sa fiche (indicatif, voir `docs/decisions.md`), rangé dans `sechage.json`.
- Budget de chantier : dépenses saisies à la main sur la fiche d'une pièce (objet, montant), total par pièce, repris dans la fiche PDF ; budget prévu par pièce avec le reste, nature de la dépense, export CSV, dépenses du mois dans le rapport PDF ; rangé dans `budget-chantier.json` et dans la sauvegarde. L'écran des pièces montre le budget de toute la maison.
- Raccourci d'une pièce : le bouton « Épingler » de la fiche ajoute un raccourci sur l'écran d'accueil d'Android, après ta confirmation ; il ouvre directement la fiche.
- Sauvegarde : date de la dernière sauvegarde (`derniere-sauvegarde.txt`, hors sauvegarde), avertissement après 30 jours, fichiers illisibles signalés, restauration au choix fichier par fichier. Le bilan du dimanche soir rappelle la sauvegarde quand elle manque ou date de plus de 30 jours.
- Conseils de confort : ouvrir la nuit pour rafraîchir une pièce à 24 °C ou plus quand l'air extérieur prévu est d'au moins 3 °C plus frais ; la fiche d'une pièce compare la saison de chauffe en cours à la précédente (température moyenne, jours sous 18 °C) à durée égale.
- Capteurs Xiaomi (micrologiciel libre ATC) : annonces Bluetooth écoutées pendant « Actualiser », sans connexion ; pas encore essayé sur un capteur.
- Entretien des capteurs : capteurs peut-être déplacés (profil très changé depuis deux jours), archivage en CSV compressé des relevés de plus de deux ans.
- Liste des capteurs : tri (emplacement, nom, plus chaud, plus frais, plus humide, dernier relevé), filtres (tous, favoris, récents, sans emplacement), étoile de favori, carte des nouveaux capteurs à placer, réglages rangés dans `liste.json`.
- Historique des commandes (clims, poêle, relais), manuelles ou du plan, filtrable par appareil, rangé dans `commandes.json` (200 entrées au plus).
- Comparaison de deux périodes d'un capteur (deux dernières semaines, deux derniers mois ou dates au choix), à partir de 12 relevés par période.
- Nouveautés : après une mise à jour, les lignes nouvelles du `CHANGELOG.md` s'affichent une fois sur la liste des capteurs.
- Thème « Horaire » : clair le jour, sombre la nuit, au lever et au coucher du soleil à la maison quand son lieu est saisi, sinon de 20 h à 7 h. Accueil : quatre indicateurs au plus, au choix, en tête de la liste. Mode invité : la lecture seule ne se quitte qu'avec le code quand il est défini.
- Sécurité des données : code d'accès, lecture seule, journal des réglages, contrôle des relevés, archive relue après écriture et fichier abîmé mis de côté.
- Sauvegarde : un seul fichier pour tout enregistrer et tout restaurer, pour changer de téléphone.
- Poêle à pellets Ecoforest : température de la pièce, marche et arrêt, consigne par pas de 0,5 °C, sur le réseau de la maison (voir `docs/poele-pellets.md`).
- Garage et Velux : un gros bouton par commande, envoyé à un relais Wi-Fi Shelly branché en parallèle du bouton ou de la télécommande ; la porte demande confirmation (voir `docs/relais.md`).
- Alertes (notification avec son et bannière, et écran Pilotage) pour le gel (sous 5 °C), l'humidité (au-dessus de 70 %) et un capteur muet depuis plus de 30 minutes.
- Import d'un fichier d'échange JSON contenant plusieurs capteurs.
- Une carte par capteur : température, humidité, température de condensation (en dessous, l'eau se dépose sur les parois), niveau de l'air (sec sous 40 %, humide au-delà de 60 %) et date du dernier relevé.
- Ré-importer un fichier ajoute les nouveaux relevés sans doubler les anciens.
- Import d'un export CSV de l'appli ThermoPro ou d'un export fait par Home, pour récupérer l'historique des capteurs.
- Fiche de pièce en PDF, rappel de séchage au carnet d'entretien, notes et séchage sur la chronologie de la maison.
- Alerte de fenêtre restée ouverte (plus de 30 minutes au frais) et indicateur « Mini des 24 h » sur l'accueil.
- Rapport du mois dernier en PDF depuis l'écran des pièces ; journal de chantier chronologique (notes de pièce et séchage) ; soupçon de fenêtre restée ouverte dans les soins des capteurs.
- Prévisions et conseils (météo en ligne autorisée) : chauffer plus tôt quand la nuit sera plus froide que d'habitude, gel ou chaleur annoncés, meilleur moment pour aérer, poêle ou clim le moins cher demain, fin de mois corrigée du froid annoncé. Estimations aux rendements supposés.
- Écran des pièces : température et humidité du moment par pièce, pièce la plus fraîche et la plus humide, humidité visée et conseils d'aération (avec la météo extérieure si elle est autorisée).
- Fiche d'une pièce (toucher une pièce de la liste) : mesure du moment, extrêmes et moyenne de la semaine, surface, hauteur et volume d'air, capteurs, notes et chantiers de la pièce. Plan schématique des étages : une case par pièce, de taille proportionnelle à la surface saisie et colorée par sa température (pas un plan à l'échelle). Pièces calmes : courbe presque plate depuis plusieurs jours, peut-être inoccupée. Dimensions des pièces rangées dans `home-pieces.json` pour Atelier (voir `docs/echange-pieces.md`). Dépenses de chantier échangées avec Atelier par un fichier commun (voir `docs/echange-chantier.md`). Simulation sur la fiche de pièce : « si le chauffage s'arrêtait maintenant », en combien de temps la pièce passerait sous 15, 16, 17 ou 18 °C, d'après la vitesse de refroidissement que Home a mesurée sur elle (rien n'est estimé sans mesure, ni sans relevé récent). Les courses de chaque pièce calculées par Atelier (articles, quantités, prix saisis) se reprennent avec le même fichier et se cochent sur la fiche de la pièce, sans doublon à la reprise suivante. Une dépense de chantier peut recevoir un devis ou une facture (PDF, JPG ou PNG de 10 Mo au plus, choisi dans le sélecteur du système, aucune permission) : le fichier reste dans le dossier `devis` de l'appli, on en enregistre une copie d'un toucher, et il s'efface avec la dépense ; il n'est ni dans l'échange avec Atelier ni dans la sauvegarde JSON. Bilan de l'année en PDF depuis l'écran des pièces (une année parmi les quatre dernières) : température et humidité par pièce avec le mois le plus chaud et le plus froid, dépenses de chantier, chauffage des mois que les jours de marche gardés permettent de chiffrer, notes. Rappels d'entretien : au calendrier (tous les N jours) ou selon l'usage du poêle (tous les N heures de marche, d'après le journal de marche), avec la même alerte et le même carnet. Alerte de dérive : un capteur dont l'écart avec un voisin de sa pièce grandit (1 °C ou 8 points d'humidité) est signalé au niveau information. La barre du bas montre Accueil, Appareils (les capteurs, avec en tête les entrées vers les clims, le poêle et le pilotage quand ils sont réglés), Maison (les pièces, seulement si la maison est réglée) et Menu ; l'onglet ouvert au lancement se choisit dans le réglage de l'accueil, qui offre aussi un bloc de miniatures de courbes. Une note de pièce peut recevoir une photo (appareil photo du système, aucune permission demandée) : elle reste dans le dossier `photos` de l'appli, s'ouvre en grand d'un toucher et s'efface avec la note ; la sauvegarde JSON ne la reprend pas.
- Carnet d'entretien : chaque entretien marqué « Fait » s'écrit avec sa date dans `carnet-entretien.json`, avec le rythme réel mesuré à côté du rythme prévu.
- Sondes et mesures : fiche d'un capteur (courbe, extrêmes), sondes du poêle et des clims avec humidité, décalage d'étalonnage et seuils par capteur, positions dans la pièce (stratification, capteur mal placé), export CSV.
- Courbe détaillée par capteur : 24 h à tout l'historique, bande min-max, trous visibles, extérieur en pointillés, valeur au toucher.
- Pilotage, objectifs de pièce : « le salon à 21 °C pour 7 h », « la salle de bain à 24 °C pour 19 h ». La clim part avant l'heure d'après le temps de montée mesuré dans la pièce.
- Chauffage et énergie : lectures par pièce et par saison, durée de préchauffage observée, repères de coût. Le plan lance la clim avant la plage de confort d'après le temps de chauffe mesuré, et profite des heures creuses réglées avec le coût du chauffage.
- Alertes et fiabilité : fenêtre ouverte, poêle ou clim sans effet, stock de pellets, historique hebdomadaire exportable, notification de test.
- Analyses croisées : carte de chaleur de la semaine, tendances, degrés-jours, effet d'une note datée par pièce.
- Confort et automatismes : simulation d'une journée, copie d'un jour ou d'un planning vers une autre pièce, plage de repos pour les vacances, coup de chaud « Malade », réveil en douceur sur plusieurs pièces.
- Affichage mural : mode nuit, bandeau d'alertes, rotation par pages de six pièces.
- Sauvegarde : restauration de la dernière archive automatique, place prise par les fichiers, purge des relevés de plus d'un an. Sauvegarde chiffrée en option : mot de passe de ton choix, AES-256-GCM, rangé nulle part. L'archive automatique peut aussi être chiffrée par une clé de récupération montrée une seule fois (voir [docs/securite.md](docs/securite.md)).
- Clims réglées hors de l'appli : un changement de marche, de mode ou de consigne fait à la télécommande ou dans l'appli Daikin est noté dans l'historique des commandes, et le plan laisse la clim tranquille trois heures (fenêtre ouverte et absence passent toujours).
- Fiche d'une pièce : export CSV des relevés de tous ses capteurs. Un relevé isolé qui saute d'un coup ne déclenche pas d'alerte de gel ni d'humidité avant d'être confirmé.
- Journaux : un échec d'une tâche lancée sans attente est noté avec son contexte dans le journal d'erreurs.
- Affichage : heures sur 12 h au choix et contraste élevé.
- Relais sans serveur : le téléphone relais dépose ses relevés et ses alertes dans un dossier synchronisé (Syncthing, Nextcloud, Drive), l'autre téléphone les relit et notifie les alertes.

La suite est dans [ROADMAP.md](ROADMAP.md).

## Captures

Une maison fictive, sans donnée réelle. La CI les régénère à chaque changement de l'interface sur
`main` (workflow *Captures*).

| Capteurs | Courbes | Pièces | Tendances |
| --- | --- | --- | --- |
| ![Capteurs](docs/captures/01-capteurs.png) | ![Courbes](docs/captures/02-capteur.png) | ![Pièces](docs/captures/03-pieces.png) | ![Tendances](docs/captures/04-tendances.png) |

| Recherche | Visite guidée | Entretien | Accueil |
|---|---|---|---|
| ![Recherche](docs/captures/05-recherche.png) | ![Visite guidée](docs/captures/06-visite.png) | ![Entretien](docs/captures/07-entretien.png) | ![Accueil](docs/captures/08-accueil.png) |

| Pourquoi il fait froid | Plan de la maison | Plan en isométrique |
|---|---|---|
| ![Pourquoi il fait froid](docs/captures/09-pourquoi-froid.png) | ![Plan](docs/captures/10-plan.png) | ![Plan isométrique](docs/captures/11-plan-iso.png) |

## Installer sur le téléphone

Chaque fusion sur `main` publie l'APK dans une préversion `build-N` de [Releases](../../releases) (les trois dernières sont gardées). Le plus simple pour l'installer et la tenir à jour est [Obtainium](https://github.com/ImranR98/Obtainium), une appli Android gratuite qui suit les releases GitHub :

1. Installer Obtainium depuis sa page GitHub ou depuis F-Droid.
2. Dans Obtainium, « Ajouter une appli », coller `https://github.com/Remiverhaeghe/home`.
3. Cocher « Inclure les préversions » puis « Ajouter ». Obtainium choisit l'APK du processeur du téléphone (arm64 pour un téléphone récent).

La préversion n'est publiée que si les secrets de signature du dépôt existent (`ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`, les mêmes que ceux d'Atelier) : sans eux, chaque APK aurait une signature différente et ne remplacerait pas la précédente. Dans tous les cas, l'APK de chaque construction se télécharge depuis l'onglet Actions, artefact `home-apk`.

## Lancer

Flutter et le SDK Android sont installés comme décrit dans le skill `flutter-mobile-remi`.

```
flutter create --platforms=android --org fr.remiverhaeghe --project-name home .
flutter pub get
flutter gen-l10n
flutter run
```

## Tester

```
flutter gen-l10n
dart format lib test
flutter analyze
flutter test
```

La CI refuse une couverture de `lib/logic` sous 95 %.

## Organisation

| Dossier | Rôle |
|---|---|
| `lib/logic/` | Règles en Dart pur : fichier d'échange, fusion des relevés, point de rosée, trames du TP357, plan de pilotage, règles, vacances, alertes |
| `lib/background/` | Service Android de relevé des capteurs, et son point d'entrée |
| `lib/ble/` | Liaison Bluetooth avec les capteurs, remplacée par une fausse dans les tests |
| `lib/net/` | Liaison HTTP avec les climatisations, remplacée par une fausse dans les tests |
| `lib/state/` | Capteurs, climatisations et pilotage (plan appliqué, alertes) |
| `lib/storage/` | Fichiers sur le téléphone : `capteurs.json`, `climatisations.json`, `pieces.json`, `automatismes.json`, `vacances.json` |
| `lib/ui/` | Thème sombre et écran des capteurs |
| `lib/l10n/` | Textes de l'appli |

## Documents

| Fichier | Contenu |
|---|---|
| [docs/echange-climat.md](docs/echange-climat.md) | Format du fichier d'échange avec Atelier |
| [docs/echange-jalon.md](docs/echange-jalon.md) | Envoi de l'entretien à Jalon (format `jalon-echeances`) |
| [docs/echange-chantier.md](docs/echange-chantier.md) | Échange des dépenses de chantier avec Atelier |
| [docs/tp357.md](docs/tp357.md) | Ce que l'on sait du Bluetooth du TP357 et ce qui reste à vérifier |
| [docs/daikin.md](docs/daikin.md) | API locale des climatisations Daikin, limites et points à vérifier |
| [docs/onecta.md](docs/onecta.md) | Compte Daikin Onecta : création de l'application, connexion, limites |
| [docs/poele-pellets.md](docs/poele-pellets.md) | Poêle à pellets Ecoforest : réseau, identifiants, requêtes |
| [docs/relais.md](docs/relais.md) | Garage et Velux par relais Wi-Fi : matériel, branchement, sécurité |
| [docs/securite.md](docs/securite.md) | Permissions Android, ce qui sort du téléphone, secrets |
| [docs/verification-android.md](docs/verification-android.md) | Ce qui se vérifie sur le téléphone après un changement du natif |
| [docs/architecture.md](docs/architecture.md) | Couches du code, données, tests, comment ajouter un appareil |
| [docs/decisions.md](docs/decisions.md) | Choix qui ne se devinent pas à la lecture du code |
| [CHANGELOG.md](CHANGELOG.md) | Historique des versions |

## Licence

[PolyForm Strict 1.0.0](LICENSE)

- Journal du plan : chaque commande du plan note son origine (planning ou préchauffage, jour lu, coup de chaud, absence, fenêtre, poêle, règle), la mesure et sa source ; le journal détaillé note aussi pourquoi le plan n'a rien envoyé (une ligne par motif). Les cartes de pièce affichent la dernière décision du plan et le départ du chauffage prévu.
