# Feuille de route

Tout doit marcher avec le téléphone seul : pas de NAS, pas de serveur, pas de compte.

- [x] Lot 1 : import d'un fichier d'échange et carte par capteur
- [x] Lot 2 : lecture en direct du TP357 en Bluetooth, diagnostic des trames d'historique
- [x] Lot 3 : relevé de l'historique du capteur (TP357S décodé, trames toutes les 50 minutes), puis courbes par jour
- [x] Lot 3 bis : climatisations Daikin BRP069, état, commandes, lien avec le capteur de la pièce
- [x] Lot 4 : relevé des capteurs en arrière-plan, courbes par jour
- [x] Lot 4 ter : historique du capteur (dates décodées d'après les trames du diagnostic)
- [x] Lot 5 : pilotage (température souhaitée par pièce et profil, planning, fenêtre ouverte, vacances, alertes affichées)
- [x] Lot 5 bis : règles de seuil ajoutées et supprimées à l'écran
- [x] Lot 5 ter : plan appliqué en arrière-plan appli fermée, alertes dans la notification du service
- [x] Lot 5 quater : notifications d'alerte avec son et bannière
- [x] Lot 5 quinquies : programmations horaires de clims tous modes, lecture du cloud en arrière-plan, repli sur la sonde de la clim
- [ ] Lot iOS : clés `Info.plist` (Bluetooth, réseau local, HTTP vers les clims), CI macOS sans signature, relevé limité à l'appli ouverte, installation sans compte payant

## Appareils à ajouter

À chaque fois : un écran de commande, un état lu sur le réseau de la maison, et le lien avec la pièce.

- [x] Velux à radio simple : relais Wi-Fi en parallèle des contacts de la télécommande (une passerelle KLF 200 ne sert qu'aux modèles io-homecontrol)
- [x] Velux io-homecontrol sans passerelle : carte Arduino à optocoupleurs sur les touches de la télécommande, croquis dans `tool/arduino/velux_relais` (docs/relais.md)
- [x] Porte de garage : relais Wi-Fi sur le contact sec du moteur, confirmation obligatoire à chaque commande (docs/relais.md)
- [x] Poêle à pellets Ecoforest : état, marche et arrêt, consigne de température par le réseau de la maison (docs/poele-pellets.md)
- [ ] Poêle à pellets : réglage de la puissance et libellés des étapes d'allumage et d'alarme, à relever sur le vrai poêle
- [x] Export du fichier d'échange pour Atelier, enregistré depuis le téléphone

## Écran mural

Home sur un écran dans la pièce principale, avec une vue 3D de la maison et la gestion de tout.

- [x] Mode écran mural : paysage, plein écran, écran allumé, grosses commandes lisibles à deux mètres
- [ ] Vue 3D de la maison : plan repris d'Atelier, pièces colorées selon la température et l'humidité, toucher une pièce pour régler clim, fenêtres, poêle et prises
- [ ] La tablette murale, toujours allumée, sert de centrale : relevés et automatismes tournent dessus, sans NAS
- [x] Lieu de la maison saisi à la main et emplacement des capteurs (pièce, niveau, extérieur), liste groupée par niveau
- [x] Sauvegarde et restauration de toute la configuration en un fichier
- [x] Thème clair et taille du texte au choix
- [ ] Unités (°F, 12 h) : le formateur unique existe ; Onecta, les conseils de prévision et les règles de fenêtre le suivent, les alertes de gel des écrans le suivent aussi ; les PDF suivent (bilan, rapports de la semaine, du mois et de l'année, fiche de pièce) ; il reste les textes du journal des commandes (écrits en °C au moment de la commande) et les seuils écrits en °C dans les aides
- [x] Deux capteurs sur les mêmes courbes, notes datées avec effet avant et après
- [x] Widget d'accueil de l'énergie de la semaine
- [x] Roue de l'énergie de la semaine (clims et poêle) dans le bilan du chauffage
- [x] Clim en secours quand les capteurs d'une pièce sont périmés
- [x] Bilan mensuel en PDF : fait sans bibliothèque (rapport du mois, bilan des saisons et de l'année, fiche de pièce)
- [x] Écran des pièces : mesure du moment, pièce la plus fraîche et la plus humide, humidité visée par pièce, conseils d'aération
- [x] Écran À propos avec journal d'erreurs enregistrable dans un fichier (lot 80)
- [x] Import des exports CSV de l'appli ThermoPro (historique des capteurs, sans décoder les trames Bluetooth)
- [x] Périodes de mesure d'un capteur (trous de deux jours), séparées en capteurs à part pour les ranger dans leur pièce
- [x] Clim et poêle sans conflit (sauf grand froid), poêle éteint pendant l'absence
- [x] Estimation de consommation de pellets : heures de marche relevées et débit saisi
- [x] Relais (Velux, garage) pendant l'absence : réglage par bouton (rien, prévenir, fermer), la porte de garage ne se ferme jamais seule (docs/relais.md)
- [x] Capteurs de température du poêle et des clims utilisés comme relevés de pièce : chaque capteur garde sa place dans la pièce (position, ex. près du poêle, au plafond, au sol) pour une analyse plus fine (écarts dans la pièce, stratification, effet du poêle)

- [x] Embellir Réglages et À propos (entrées en cartes) ; reste : les sections internes (mode, accès, sauvegarde, pont PC)
- [x] Embellir les écrans d'analyses (fiche du capteur) ; reste : rapports, comparaisons, santé de la maison
- [x] Courbe détaillée du capteur : zoom au pincement, jusqu'à six capteurs superposés (moyenne par jour)
- [x] Objectifs de pièce « prête à l'heure » (écran Pilotage) ; reste : clims du cloud, bouton « Programmer » depuis la carte du bilan chauffage
- [x] Heure de lancement du chauffage pour une température et une heure choisies (carte du bilan chauffage) ; reste à y faire entrer la température extérieure

## Évolutions 247 à 326 (huit lots)

- [x] Lots 1 à 5 : sondes et mesures, chauffage et énergie, alertes et fiabilité, analyses croisées, confort et automatismes
- [x] Lot 6, écran mural : mode nuit, bandeau d'alertes, rotation des pièces
- [x] Lot 6, Android natif (à vérifier sur appareil) : widget d'une seule pièce, mini-courbe, actions dans la notification, tuile de réglages rapides, raccourcis d'appli
- [x] Économie de fin de mois, lectures de chauffage en retard signalées
- [x] Lot 7 : restauration rapide, taille des données, purge
- [ ] Lot 7, à décider (fait : sauvegarde chiffrée par mot de passe, archive automatique chiffrée par clé de récupération) : archive complète, export et import de plan Atelier, partage d'image, synchro entre deux téléphones, journal des changements de configuration
- [x] Lot 8 : heures sur 12 h, contraste élevé et assistant de tri des capteurs
- [ ] Lot 8, à faire : anglais complet, lecteur d'écran, recherche, accueil personnalisable, visite guidée, aide contextuelle, deux colonnes sur tablette
- [x] Démo web de Home sur la maison fictive (`lib/logic/demo.dart`) : `lib/demo/demo_app.dart` monte l'appli en mémoire (testée), `web/` garde la page d'entrée et le manifeste, `pages.yml` publie sur GitHub Pages après chaque fusion dans main (réglage unique : Settings, Pages, Source « GitHub Actions »)
- [ ] Démo web : le menu et les écrans qui touchent un capteur, une clim ou un fichier réel affichent encore leurs réglages ; masquer ou expliquer ce qui ne marche pas hors de l'appli Android
- [x] Chauffage : heure de départ du chauffage, facture réelle contre estimée, mode week-end

## Relevés à distance (serveur à la maison)

En attente : pas encore de NAS ni de VPN, les lots A et B démarrent quand il sera là.

- Lot A : service du NAS (dépôt à part) : dépôt du fichier d'échange par jeton, lecture, journal, tests.
- Lot B : `lib/net/home_server_link.dart` (interface, fausse dans les tests), réglage adresse et jeton, envoi après chaque tour de relevé, relecture sur le téléphone sorti avec « relevé il y a X ».
- Lot C : rattrapage des trous à partir de l'historique des capteurs, dès que les dates sont décodées (capture diagnostic + export ThermoPro).

## Évolutions du 29 novembre 2026 (sept points validés)

1. Relevé fiable en arrière-plan : relevés en parallèle dans un tour, relance après redémarrage, alerte si aucun relevé depuis longtemps.
2. Lecture rapide par l'annonce Bluetooth, activée après vérification automatique contre une vraie mesure.
3. Décodage des dates de l'historique des capteurs et rattrapage des trous au retour (capture et export ThermoPro nécessaires).
4. Import dans Home de l'export CSV de Home (séparateur `;`, virgule décimale).
5. Courbes interactives : valeur et heure au toucher, choix de la période (24 h, 7 jours, 30 jours).
6. Relevés à distance par un serveur à la maison (lots A et B ci-dessus, en attente du NAS et du VPN).
7. Poêle, relais et alertes : lots 10, 11 et 16 de la liste de 100.

Fait avec : journal détaillé des clims, version de l'APK dans les journaux, graduations avec unités sur les courbes.

Accès hors de la maison (clims et poêle) : en attente de choix. Daikin Onecta cloud (compte développeur, 200 requêtes par jour) ou VPN vers la box ; poêle : à décrire. Voir `docs/decisions.md`.

## Évolutions 427 à 456 (six groupes)

- [x] B, fiabilité et dépannage : temps de réponse des appareils, carte des trous, courbes avec trous en pointillés, « Tout tester », journal filtrable, chronologie de la maison
- [x] A, relais sans serveur : archive dans un dossier synchronisé, téléphone relais et téléphone de poche, alertes déposées par le relais
- [x] C, capteurs et analyses : étalonnage automatique, capteur muet à archiver, journée type, même période l'an dernier
- [x] D, chauffage et énergie : heure de départ du chauffage, facture réelle contre estimée, mode week-end, économie de fin de mois, reprise des lectures, score de confort
- [x] E, appli : recherche, visite guidée, aide contextuelle, deux colonnes sur tablette, lecteur d'écran, anglais complet
- [x] F, natif Android (à vérifier sur appareil) : actions de notification, tuile de réglages rapides, raccourcis d'appli, widget d'une pièce, bouton « Absent »

## Évolutions 457 à 506 (six groupes)

- [x] G, données et sécurité : archive relue, contrôle des relevés, journal des réglages, verrou par code, confirmation d'absence, lecture seule, poids des données, reprise après fichier abîmé
- [x] H, chauffage et énergie : coût d'une consigne, deux hivers, dérive de montée en température, nuits, ouvertures de fenêtre, chaleur du poêle, poêle ou clim selon le prix, objectif de saison, export CSV du bilan
- [x] I, capteurs et air : relevés qui se raréfient (piles faibles), emplacement, point de rosée, cycles, humidité absolue, tranche d'humidité, jours sans relevé, étalonnage de référence (capteurs Xiaomi : décodeur de trame seulement, pas encore relié au Bluetooth)
- [x] J, pièces et maison : fiche pièce, plan schématique de l'étage coloré par température, notes de chantier par pièce, fichier de dimensions pour Atelier (Atelier ne le lit pas encore), carnet d'entretien, pièces calmes (indice d'inoccupation, pas une détection de présence)
- [x] K, appli : liste des capteurs personnalisable (tri, filtres, favoris, sections), mode invité (quitter la lecture seule demande le code), historique des commandes, comparaison de deux périodes, nouveaux capteurs à placer, nouveautés depuis la dernière visite, thème horaire (les tailles de texte existaient déjà)
- [x] L, qualité et vitrine : lecture des courbes par lecteur d'écran, parcours de bout en bout, captures, fiche du portfolio, architecture (délai par test et test de mutation : voir `docs/decisions.md`)

## Évolutions 507 et suivantes (cinq groupes)

- [x] M, garde-fous : test des clés de textes en double et de la parité français-anglais, test des `setState` qui reçoivent un Future
- [x] N, capteurs et données : Xiaomi en Bluetooth (écoute des annonces, jamais essayée sur un capteur), capteur peut-être déplacé, archivage des relevés de plus de deux ans en CSV compressé, trou comblé par l'import CSV existant (indiqué sur la carte des trous)
- [x] O, chauffage et énergie : dépense estimée à la fin du mois (clim et poêle), rappel de commande de pellets sous trois semaines d'autonomie ; « chauffer plus tôt demain » attend les prévisions météo (accès réseau à valider), « hiver contre hiver » existe déjà (deux hivers)
- [x] P, appli : thème horaire selon le lever et le coucher du soleil à la maison, effacement de l'historique des commandes, accueil à quatre indicateurs au choix ; raccourci vers une pièce reporté (natif Android, à essayer sur l'appareil)
- [x] Q, maison et chantier : suivi du séchage d'une chape ou d'un enduit par l'humidité de l'air de la pièce ; le carnet d'entretien entre dans la sauvegarde ; photos des notes (nouvelle dépendance) et lecture de `home-pieces.json` par Atelier (autre dépôt) restent à décider
- [x] R, prévisions météo (accès validé, même serveur, mêmes coordonnées) : « Prévisions et conseils » : chauffer plus tôt demain, gel et chaleur à trois jours, meilleur moment pour aérer, poêle ou clim demain, fin de mois corrigée du froid annoncé
- [x] S, outils : rapport du mois dernier en PDF (pièces et notes), fenêtre peut-être restée ouverte (chute rapide puis plus de 30 minutes au frais), journal de chantier chronologique (notes de pièce et débuts de séchage, copiable) ; la comparaison de deux capteurs sur une même courbe existe déjà (jour par jour) ; le test de couverture du natif Android ne se vérifie pas ici, à faire sur l'appareil
- [x] T, conseils et alertes : alerte de fenêtre restée ouverte plus de 30 minutes, indicateur d'accueil « Mini des 24 h » ; le résumé du soir avec les conseils de demain reste à faire (les prévisions ne sont pas rangées sur le téléphone, le service d'arrière-plan ne les a pas) ; l'heure de départ du chauffage existe déjà
- [x] U, rapports : rapport PDF d'un mois au choix, journal de chantier en PDF ; reportés : dépense de chauffage dans le rapport et rapport de saison (les heures de marche se calculent sur des jours glissants, pas sur un mois donné : à refaire dans le calcul d'abord)
- [x] V, chantier : chronologie unique de la maison avec notes et séchage, rappel de séchage dans le carnet d'entretien, fiche de pièce en PDF ; la photo sur une note attend ton accord pour la dépendance
- [x] W, qualité : test de structure commun aux PDF, liste de vérifications sur appareil pour le natif Android ; non faits : seuils de conseil réglables (frost et humidité le sont déjà par capteur, les autres seuils n'ont pas encore servi à Rémi) et ouverture de tous les écrans du menu en test (les parcours existants couvrent les écrans principaux)
- [x] Pont vers le PC : « Envoyer au PC » et « Tout envoyer au PC » déposent le rapport, la sauvegarde, les fichiers d'échange et tous les journaux sur un ordinateur du réseau de la maison (`tool/recevoir_diagnostic.py`, docs/pont-pc.md) ; reste : la lecture du dossier par les autres applis
- [x] Journal de marche gardé 400 jours (une saison de chauffe entière) : bilans de saison, mensuel et annuel complets
- [x] X, calcul sur plage : heures et coût sur une plage de dates, dépense de chauffage dans le rapport du mois (mois entier compris dans les 90 jours gardés), bilan des saisons en PDF à partir des saisons gardées
- [x] Y, prévisions en arrière-plan : prévisions rangées dans un fichier, conseils de demain dans le bilan du soir (gel annoncé compris) ; seuils de la fenêtre ouverte réglables reportés tant que l'alerte ne gêne pas
- [x] Z, chantier : courbe des jours dans la fiche de pièce en PDF, budget de chantier par pièce (dépenses saisies à la main, total par pièce, repris dans la fiche PDF et dans la sauvegarde) ; reportés : rappel de sauvegarde, santé de l'appli, raccourci d'une pièce épinglée
- [x] AB, fiabilité des données : date de la dernière sauvegarde (avertissement au-delà de 30 jours), fichiers de données illisibles signalés, restauration d'une partie seulement des fichiers de la sauvegarde
- [x] AC, budget de chantier : budget prévu par pièce avec ce qu'il en reste, nature de la dépense (matériaux, main d'œuvre, autre) avec totaux, export CSV, dépenses du mois dans le rapport PDF
- [x] AD, confort : conseil de rafraîchir une pièce chaude la nuit d'après les prévisions, comparaison de la saison en cours à la précédente sur la fiche de pièce ; reporté : seuils de fenêtre ouverte réglables (le réglage devrait suivre jusqu'au service d'arrière-plan, cinq appelants de `evaluateAlerts`)
- [x] AE, qualité : parcours de bout en bout de la dépense de chantier depuis le menu des pièces ; reporté : raccourci d'une pièce épinglée (natif Android : une erreur de compilation casserait l'APK, à faire quand l'appareil est sous la main pour l'essayer)
- [x] AF, chantier et sauvegarde : budget de toute la maison en tête de l'écran des pièces (dépensé, prévu, reste), rappel de sauvegarde le dimanche dans le bilan du soir
- [x] AG, natif Android : raccourci d'une pièce épinglé sur l'écran d'accueil (bouton sur la fiche, activité native `PinRoomActivity`, lien `home:///piece/<nom>` lu au démarrage et appli ouverte) ; la CI compile l'APK, l'essai sur téléphone reste dans `docs/verification-android.md`
- [x] AH, échange avec Atelier : dépenses de chantier exportées et reprises par un fichier `chantier-depenses` (identifiants stables, pas de doublon, pas d'écho) ; le côté Atelier est dans son dépôt
- [x] AI, accueil et réglages : barre du bas (Accueil, Capteurs, Réglages), page d'accueil avec la météo et les chiffres de la maison, onglet Réglages séparé de « À propos »
- [ ] Embellir tous les écrans, même langage que l'accueil : thème et capteurs (fait), puis chauffage et clims, analyses et rapports, réglages et à propos
- [x] Accueil, météo vivante : prévisions de trois jours en icônes (pluie, neige, vent), neige du jour, ciel animé selon la météo (pluie, neige, brouillard, orage, gel, vent), soleil et lune sans arc, phase de la lune
- [x] AJ, accueil réglable : blocs montrés ou cachés et réordonnés (météo, soleil avec schéma, saint et fêtes du jour, chiffres de la maison)
- [x] AK, accueil plus riche : alertes en cours, poêle, budget du chantier, raccourcis des pièces (blocs à ajouter dans le réglage de l'accueil)
- [x] AL, seuils de fenêtre réglables (chute, délai, durée ; `fenetres.json`, lus aussi en arrière-plan)
- [x] AM, photo sur les notes de pièce (appareil photo du système, sans permission, rangée dans le dossier de l'appli)
- [x] AN, onglets Pièces et Chauffage dans la barre du bas (présents si la maison, la clim ou le poêle existent), écran de démarrage au choix, bloc de miniatures de courbes sur l'accueil
- [x] AO, alerte de dérive d'un capteur : l'écart avec un voisin de la même pièce qui change entre les 4 jours d'avant et les 3 derniers (1 °C ou 8 points d'humidité) ; niveau information, notifiée comme les autres alertes
- [x] AP, rappel d'entretien du poêle selon l'usage : rappels d'entretien qui reviennent après un nombre d'heures de marche (journal de marche du poêle), mêmes alertes et même carnet que les rappels au calendrier
- [x] AQ, bilan annuel en PDF depuis l'écran des pièces : par pièce moyenne, extrêmes, humidité, mois le plus chaud et le plus froid ; dépenses de chantier ; chauffage des mois chiffrables ; notes de l'année
- [x] AR, devis ou facture joint à une dépense de chantier (PDF, JPG, PNG choisi dans le sélecteur du système, rangé dans le dossier de l'appli, copie enregistrable à la demande)
- [x] AS, simulation d'un arrêt du chauffage sur la fiche de pièce : en combien de temps la pièce passerait sous 15, 16, 17 ou 18 °C, d'après sa vitesse de refroidissement mesurée
- [x] AT, liste de courses du chantier par pièce reprise d'Atelier par l'échange de fichier, cochée sur la fiche de la pièce, sans doublon
- [x] AU, journal des clims qui refusent : un 403 est expliqué à l'ajout et le journal détaillé note ce que le module répond, ses ports ouverts et `/dsiot/multireq`, pour savoir s'il faut une clé ou l'API récente
- [x] AV, climatisations par le cloud Daikin Onecta : compte (identifiant et secret de l'application Daikin saisis dans Chauffage), connexion dans le navigateur, état, marche/arrêt, mode et consigne, compteur des 200 requêtes du jour ; le local ne marche pas sur les modules en micrologiciel 4_2_303
- [x] AW, économie du quota Onecta : état gardé sur le disque, écart de lecture réglable (60 min par défaut)
- [x] BB, sondes Onecta : la température de pièce de chaque clim du cloud entre dans le journal des sondes à chaque lecture, et les commandes ne renvoient que ce qui change
- [x] AZ, notifications d'alerte avec le nom donné au capteur, identifiant court dans le journal d'erreurs
- [x] AX, accueil : bloc Dehors enrichi (ciel, ressenti, vent, pluie, min et max, écart avec dedans), icônes de jour et de nuit, icônes d'en-tête
- [x] AY, fiabilité du relevé Bluetooth : écoute fermée après un délai, recherche bornée, journal détaillé regroupé et capteurs nommés
- [x] BE, préchauffage mesuré : le plan lance la clim avant la plage de confort d'après le temps de chauffe de la pièce (heures creuses faites, avec la plage du coût du chauffage ; plan appliqué aux clims Onecta au premier plan ; scénarios télétravail demain et invités faits ; reste : plan Onecta en arrière-plan)

- [x] BD, boutons dans les notifications d'alerte : éteindre les clims (locales et Onecta), rappel d'aération

- [x] BK, lecture Onecta en arrière-plan : toutes les deux heures au plus, seulement si une clim était allumée

- [x] BJ, écart clim / capteurs de la pièce, bouton « Allumer à 21 °C » et compteur de requêtes Onecta dans le journal détaillé
- [x] BC, clims Onecta dans les heures de marche, la consommation et le coût (estimation, trois heures de tolérance entre relevés)
- [x] BA, relevés fiables : effort réduit pour un capteur muet depuis 3 tours, état du Bluetooth au début de chaque tour (l'historique du capteur est écarté : le protocole du TP357S n'est pas décodé)
- [x] BI, menus : onglet Menu à tuiles par famille avec recherche à la place du menu « Plus » et de l'onglet Réglages (Réglages devient la première tuile)

- [x] BG, « Pourquoi il fait froid ici ? » : causes lues dans les relevés (facture contre estimation et rapport mensuel existaient déjà) ; avant/après travaux et rapport hebdomadaire restent à faire
- [x] BF, alerte moisissure : pièce restée 24 h dans l'air humide sur 7 jours et encore humide (fenêtre ouverte en chauffage et clim sans effet existaient déjà)
- [x] BM, chauffage du mois repris par Atelier : dépense « estimation » dans l'export du chantier (fichier d'échange inchangé)
- [x] BL, sauvegarde automatique hebdomadaire : déjà en place, étendue aux réglages du service (suivi, niveaux d'alerte, rappels, aération, saisons, courses)

- [x] BI bis, menu : cinq familles par usage ; fusion d'écrans proches, barre du bas et accueil restent à faire
- [x] BH, captures : accueil ajouté au README (la capture de la fiche « Pourquoi il fait froid ici ? » attend que la fiche reçoive l'horloge de l'appli)
- [x] BH, accueil : tendance de la semaine dans le bloc maison ; batterie des capteurs et captures du README restent à faire
- [x] BG, rapport hebdomadaire : PDF de la semaine dernière, écart avec la semaine d'avant ; avant/après travaux restent à faire
- [x] BH, accueil : bloc Climatisations ; tendances, batterie des capteurs et captures du README restent à faire
- Pause du plan : 3 h, 8 h ou jusqu'à demain depuis l'accueil (fait) ; bouton par clim et pause par pièce restent à faire.
- Économie de requêtes Onecta : pause après commande et entre deux lectures (fait) ; lecture adaptée à la nuit et aux clims éteintes à voir avec Rémi.
- Consigne groupée aussi pour les clims locales et l'écran mural (fait).
- Consigne Onecta groupée : une requête par réglage au lieu d'une par appui (fait) ; même regroupement possible pour les clims locales et le mur.
- Allègement : moins de texte sur les cartes capteur et le plan d'étage (fait) ; reste les barres d'actions de Capteurs et Pièces à regrouper.

- [x] BI ter, menu : quatre fusions d'écrans proches, bouton du menu en double retiré de l'écran Capteurs ; reste à voir si d'autres écrans méritent un onglet commun
- [x] BH ter, accueil : bandeau d'état, pièces froides, alertes et clims par défaut ; menu, fusions d'écrans et barre du bas dans la PR suivante
- Exports PDF des pièces regroupés dans un menu (fait).
- Lecture Onecta d'arrière-plan espacée la nuit (fait).
- Plan appliqué aux clims Onecta en arrière-plan (fait).
- [x] P0, plan de la maison : modèle `plan-maison.json` (étages, zones, pièces, appareils posés), voir `docs/plan-maison.md`
- [x] P1, éditeur de plan : pièces en rectangles avec dimensions, un onglet par étage
- [x] P2, appareils posés sur le plan avec leur état en direct (les boutons Velux et garage n'ont pas d'état : un relais à impulsion ne dit pas s'il est ouvert)
- [x] P3, réglages propres à chaque appareil depuis le plan (marche et consigne des clims et du poêle, appui des boutons Velux et garage avec confirmation ; capteurs : état seulement)
- [x] P4, commande d'une pièce d'un coup (clims, Velux, consigne) (tout allumer, tout éteindre et consigne commune aux clims ; le poêle n'est allumé que depuis sa feuille ; Velux et garage jamais en groupe)
- [x] P5, zones dans une même pièce
- [x] P6, vue isométrique (étages empilés, pièces à murs bas, pastilles d'appareils ; un toucher ouvre la pièce)
- [x] P7, export du plan en image PNG, captures du plan à plat et en isométrique, recherche (l'écran est dans le menu Maison, donc trouvé par la loupe)
- [ ] P8, widget d'écran d'accueil montrant une pièce du plan (non fait : demande du code natif Android à vérifier sur téléphone)
- [x] Lieux, liste des pièces paramétrable : ajout, renommage propagé aux capteurs et au plan, ordre, suggestions à la saisie d'un emplacement et d'une pièce du plan
- [x] Plan, couleur de température : chaque pièce se teinte du bleu à l'ambre selon la moyenne de ses capteurs, à plat et en isométrique
- [x] Plan, appareils rangés d'après leur pièce : un bouton pose d'un coup les capteurs (et les clims liées à un capteur) que l'appli range déjà dans la pièce
- [x] Lieux, contrôle : les pièces des capteurs et du plan absentes de la liste sont proposées à l'ajout d'un toucher
- [x] Accueil, plan en miniature : un bloc montre le plan coloré par température et ouvre le plan complet
- [x] Accueil, actions rapides : Départ ou Retour, Tout éteindre et scènes des pièces d'un toucher
- [x] Accueil, « En marche » : clims et poêle allumés, avec leur consigne réglable en − / +
- [x] Accueil, « À surveiller » : alertes et capteurs muets, les plus graves d'abord, le bloc disparaît quand tout va bien
- [x] Menu allégé : il ne garde que les réglages, les données et sauvegardes et l'appli ; les analyses sont en tête de l'onglet Appareils, les écrans de la maison en tête de l'onglet Maison, la recherche trouve toujours tout
- [x] Journaux : un seul écran (menu, réglages, À propos y mènent) avec un onglet par journal : erreurs et rapport de problème, réglages, détail, commandes, alertes
- [x] Relevé interrompu : une ligne par épisode avec la cause probable, ligne de reprise, notification après 2 h (lot A, relevé Bluetooth fiable ; reste : afficher la pile et notifier quand elle est faible, une fois le décodage confirmé sur les lignes d'annonce du TP357S)
- [x] Accueil : « Allumer à 21 °C » d'un geste pour les clims éteintes, sous le bloc « En marche » (lot B, clims et Onecta ; reste : actions dans la notification, préchauffage selon la météo, durée de marche et coût, écart sonde et capteur)
- [x] Historique rattrapé au retour des capteurs après une heure d'absence ou plus, tracé dans le journal détaillé et le journal des erreurs, dernier rattrapage dans « Santé du relevé »
- [x] Légendes dessinées (`ChartLegend`) : frise des 24 h d'une pièce, courbe pièce et dehors, journée des pièces avec plus bas et plus haut, plan par étage, trous de relevé, journée type
- [x] Accueil : sondes des clims relues d'un bouton ou en revenant dans l'appli (après 15 min), température en une ligne avec icône de source et âge court, mesure de plus de 30 min en couleur d'alerte
- [x] Accueil : écart entre la sonde d'une clim et le capteur de sa pièce, sous le bloc « En marche » (lot B)
- [x] Accueil : bloc « Conseils du jour » (lot C, accueil et plan ; reste : scène à heure fixe, scène par étage, tablette murale)
- [x] Accueil : scènes d'étage, une scène du même nom dans plusieurs pièces d'un étage se joue d'un geste (lot C ; reste : scène à heure fixe, tablette murale)
- [x] Scènes à heure fixe : une heure sur la scène de pièce, jouée une fois par jour par l'appli ou le service, rattrapée jusqu'à 2 h (lot C ; reste : tablette murale)
- [x] Tablette murale : bandeau « En marche » avec les clims et le poêle allumés (lot C ; le plan sur la tablette reste à faire)
- [x] Notifications du matin, du soir, du lundi, conseils de demain et rappel de sauvegarde en français et en anglais (`notice_texts.dart`) ; reste : alertes, relevé interrompu et autres notifications
- [x] Unités dans les notifications du matin, du soir et du lundi (lot D ; rapports PDF faits : langue de l'appli, `report_texts.dart` ; reste : lecteur d'écran de la tablette murale, découpage de house_plan.dart ; sensors_screen.dart est découpé, le menu vit dans sensors_menu.dart)
- [x] Lecteur d'écran : pastilles d'appareils du plan lues avec nom, état et consigne (lot D ; le reste de l'écran du plan et la tablette murale restent à faire)
- [x] Accueil, piles faibles dans « À surveiller » : attend la lecture de la batterie des capteurs
- [x] Plan, scènes par pièce : nom, marche avec consigne ou arrêt, jouées d'un toucher, rangées dans `plan-maison.json`
- [x] Plan, couleur d'humidité : le bouton de couleur fait aussi voir l'humidité moyenne de chaque pièce

## Évolutions du 5 décembre 2026 (clims, pilotage, tarif, journaux)

- [ ] Capteurs muets : lecture sans connexion si les annonces du TP357S portent la mesure, décodage de la pile ; attend le journal détaillé (rubrique « annonces ») et les trames de deux capteurs, pile récente et ancienne (fait : attente de 35 s, écoute des annonces, écoute de contrôle après un tour sans réponse)
- [x] Journaux : chaque ligne qui parle d'un capteur ou d'une clim donne aussi sa pièce, son étage et le nom de l'appareil (« Salon, rez-de-chaussée, TP357S (1A2B) »), pour savoir de quoi il s'agit sans chercher
- [x] Tarif de l'électricité de la maison, saisi une seule fois : fournisseur, option base ou heures creuses, plages d'heures creuses, prix du kWh creux et plein, abonnement ; les pièces le reprennent, le prix par pièce reste un réglage de remplacement (fait : fournisseur, abonnement, prix du kWh et heures creuses en un encart ; les pièces le reprennent déjà)
- [x] Tarif : valeurs de départ pour les tarifs réglementés (datées, hors ligne), l'utilisateur les confirme (fait : Tarif Bleu EDF 6 kVA, Base et Heures creuses, barème d'août 2026, deux boutons dans les réglages) ; pas de lecture chez le fournisseur sans interface publique stable
- [x] Climatisations : écran unique, même carte et mêmes contrôles pour les clims du réseau et celles du compte Onecta (réglages du compte dans une feuille du nuage, capteur de pièce aussi pour le cloud)
- [ ] Climatisations : tout passe par l'écran « Climatisations » (découverte, état, commandes, mesures) ; le cloud Onecta ne sert plus qu'à compléter les mesures (consommation) d'une clim déjà trouvée en local, et se désactive sans perdre la clim (fait : règles de seuil pour les clims du compte Daikin ; les modules en micrologiciel 4_2_303 refusent l'API locale, voir la décision du 5 décembre)
- [ ] Climatisations : diagnostic des accès d'une clim trouvée (adaptateur, version, réponses de chaque adresse testée) dans le journal détaillé, pour voir ce qui manque entre « trouvée » et « pilotable » ; à partir des journaux déposés par le pont PC
- [x] Pilotage : règles à conditions combinées (pièce, capteur de la pièce, capteur clim, état du poêle, heure) : « si le poêle marche et que le TP357 dépasse 21 °C, alors la clim s'arrête » (fait : état du poêle et autre capteur, « et » seulement ; clims du compte Daikin comprises, en température)
- [x] Pilotage : les règles se lisent en logigramme (conditions, et/ou, action), construit à l'écran avec des blocs (fait : logigramme en lecture et « ou » entre les conditions en plus ; la construction par blocs reste à faire)
- [ ] Maison : moins de texte, plus de pictogrammes, de pastilles et de chiffres ; écrans à reprendre à relever avec Rémi (fait : lignes des pièces, écarts dans une pièce, confort sur 7 jours, analyses repliées, échanges avec Atelier repliés, fiche d'un capteur condensée ; reste : liste des sondes)
- [x] Tuiles chiffrées au lieu de phrases : fiche du capteur (dans le temps, tendances, analyses sur 30 jours, air et capteur), bilan du chauffage (mois, lectures croisées, saisons et détails), conseils de la météo, santé du relevé et signal, séchage et indices des courbes ; tenue en chaleur d'une pièce notée sur 5 et rapportée à la température de dehors
- [x] Accueil : interrupteur marche et arrêt par clim dans « En marche » ; partout, la température d'un appareil dit d'où elle vient (modèle du capteur, sonde de la clim, poêle) et de quand elle date
- [x] Revue de code, suite : rapport PDF en anglais, erreurs silencieuses tracées, app.dart allégé (tâches de reprise, garde d'accès, haut de l'onglet Appareils sortis) et lints renforcés (tâches oubliées, flux refermés), test de la clé d'archive fiabilisé , réglages d'arrière-plan réunis dans `reglages-arriere-plan.json` (quatorze petits fichiers repris puis effacés au premier usage)

## Maison vivante (5 décembre 2026)

- [x] Accueil : le plan en petit devient un champ de chaleur dès deux capteurs posés sur l'étage (courbes tous les demi-degrés, murs qui coupent le champ)
- [x] Champ de chaleur : brancher l'état du poêle (bosse locale) et des clims qui soufflent (accueil et onglet Maison)
- [ ] Onglet Maison : le champ de chaleur en vue principale, étage au choix, curseur d'heure qui rejoue la journée d'après les relevés
- [ ] Champ de chaleur : brancher l'état du poêle (bosse locale) et des clims qui soufflent
- [x] Onglet Maison : le champ de chaleur en vue principale, étage au choix, curseur d'heure qui rejoue la journée d'après les relevés
- [x] Pièce : vue de dessus et vue de côté (coupe du sol au plafond) sur un même écran, dans la fiche de la pièce
- [ ] Pièce : vue 3D en perspective qu'on fait tourner, dessinée à la main sans bibliothèque ; rampants et mezzanine à saisir pour que la coupe les suive
- [ ] Pièce : cadran de 24 h (fait : température par heure, frise de la journée de toutes les pièces ; reste soleil, objectif « prête à 19 h »)
- [ ] Accueil : fond teinté selon l'état de la maison et bandeau de synthèse (plage de températures, ce qui chauffe, ce qui est ouvert) sous la météo
- [x] Pièce : vue 3D en perspective qu'on fait tourner, dessinée à la main sans bibliothèque ; rampants et mezzanine à saisir pour que la coupe les suive
- [ ] Pièce : vue 3D en perspective qu'on fait tourner, dessinée à la main sans bibliothèque (rampants faits dans la coupe ; mezzanine et murs 3D suivant le rampant restent à faire)
- [x] Pièce : frise de 24 barres avec heures creuses et soleil (remplace le cadran en anneau)
- [ ] Pièce : objectif « prête à 19 h » sur le cadran
- [x] Accueil : fond teinté selon l'état de la maison et bandeau de synthèse (plage de températures, ce qui chauffe). « Ce qui est ouvert » attend un état des Velux et du garage, que leurs boutons ne donnent pas
- [x] Plan : pastilles d'alerte sur la pièce concernée (gel, fenêtre ouverte) sur l'accueil
- [ ] Plan : pastille « Velux ouvert sous la pluie » (il faut relier l'état estimé du Velux à sa pièce et aux prévisions de pluie) et pastilles sur le plan complet
- [x] Tablette murale : plan en grand (atténuation de nuit déjà faite)
- [x] Tablette murale : frise de la journée en grand
- [x] Plan : pastille « Velux ouvert sous la pluie » (position estimée du Velux, pièce où il est posé, pluie du moment) sur le plan de l'accueil
- [x] Plan : pastilles sur le plan complet
- [ ] Tablette murale : plan et frise en grand, atténuation de nuit

## Évolutions du 6 décembre 2026 (huit lots)

- [x] 1, anticiper le soleil : conseil de baisser le chauffage ou de fermer les volets quand le rayonnement prévu va faire monter la pièce (`solar_gain.dart`, rayonnement Open-Meteo, mêmes coordonnées)
- [x] 2, air chaud en hauteur : l'écart sol/hauteur par pièce et son conseil existaient déjà (`room_spots.dart`) ; le second calcul, en mètres, est retiré
- [x] 3, Velux et garage : position estimée d'après les appuis (confirmée, estimée, douteuse), boutons « C'est ouvert / C'est fermé », ouverture partagée entre boutons directionnels
- [x] 4, à distance : alerte « téléphone relais muet » au bout de trois heures sans relevé
- [x] 5, alertes plus calmes : capteurs muets, figés ou clims injoignables regroupés à partir de trois
- [x] 6, scénarios Nuit et Aération : ils existaient ; la bannière « Avant de dormir » liste les ouvertures à vérifier
- [x] 7, widget du plan : pièces d'un étage colorées par température, un toucher change d'étage, relu toutes les cinq minutes ; l'essai sur téléphone est dans `docs/verification-android.md`
- [x] 8, dérive d'interface : le job Captures liste les écrans modifiés dans le résumé de la PR (non bloquant)
- [x] `PinRoomActivity.kt` versionnée (elle était exclue par le `.gitignore`)
- [ ] Dossier d'échange sans accès à tous les fichiers (`MANAGE_EXTERNAL_STORAGE`) : passer par le sélecteur de dossier d'Android ; le service d'arrière-plan écrit aujourd'hui avec `dart:io`, qui ne lit pas une adresse `content://`
- [ ] Verrou par empreinte pour les écrans de commande (poêle, relais, Velux) : demande une bibliothèque d'authentification à ajouter
- [ ] Clims du cloud Onecta : constater aussi les changements faits hors de l'appli (le cloud n'est lu qu'à l'ouverture de l'écran, donc la détection y est plus lente)

## Évolutions de décembre 2026 (historique, archives, fiabilité)

- [x] Historique du TP357S : décodage validé sur une capture propre, bouton « Récupérer l'historique du capteur », mesure de l'écart avec les relevés de l'appli, import de tous les capteurs d'un coup, un seul accès Bluetooth à la fois
- [x] Archive chiffrée : clé de récupération, test de restauration, rappel tous les 90 jours, changement de clé, poids et purge des archives
- [x] Fiabilité : remises à zéro de la liaison comptées, dernière lecture dans l'alerte « capteur muet », carte jour × heure par capteur, état des sauvegardes dans Santé des lectures
- [x] Qualité : garde-fou de 1000 lignes en CI, journal enregistrable sans adresses ni noms, `tool/mutations.py` (test de mutation lancé à la main sur `lib/logic/`)
- [x] Bouton « Combler » depuis Santé des lectures (historique du capteur sur les trous détectés)
- [ ] Récupération de l'historique en arrière-plan : le service n'a pas le contrôleur des capteurs, à reprendre
- [x] Niveau de pile des capteurs : lu dans l'annonce Bluetooth (« pleine » confirmée sur les TP357S ; « moyenne » et « faible » restent à confirmer sur un capteur dont la pile baisse)
- [ ] Pont vers le PC chiffré : le récepteur Python n'a pas X25519 dans sa bibliothèque standard
- [ ] Écart entre deux capteurs d'une pièce, poêle contre clim

## Évolutions du 12 et 13 décembre 2026 (icônes, piles, courbes, ventilation)

- [x] Icônes des pièces : 22 icônes, choix automatique d'après le nom, changement par appui long sur la liste ou par le bouton de la fiche d'une pièce (`room_icons.dart`)
- [x] Icône de pile sur les capteurs, à la place du texte ; notification une fois par jour quand un capteur annonce une pile faible
- [x] Santé des lectures, « Signal et piles » : force du signal Bluetooth par capteur sur 24 heures, durée des paliers de pile et estimation du prochain changement après une première baisse
- [x] Entretien des capteurs, « Ce que disent les courbes » : refroidissement de nuit par pièce, décalage entre deux pièces, propagation du froid d'une fenêtre, nuits qui ressemblent à une pièce occupée (des indices, pas des mesures)
- [x] Icônes des modes sur la carte de clim
- [x] Clims du compte Onecta : vitesse du ventilateur et sens du flux d'air, pour ce que l'unité annonce comme modifiable (journal `fanControl` du 13 décembre)
- [x] Refroidissement de nuit ramené à un degré d'écart avec l'extérieur branché à la température extérieure archivée (fait)
- [x] Table unique d'icônes et de couleurs pour les alertes et les états (ok, à surveiller, alerte, muet, hors ligne, pile faible)
- [x] Liste complète des réglages de ventilation pour les modes autres qu'« auto » : journal relevé le 13 décembre, tous les modes sont listés (fait)

## Retours du 18 décembre 2026

- [x] Accueil : lever, coucher et durée du jour en pictogrammes ; nom de la clim sur sa propre ligne dans « En marche », réglages dessous ; bouton pour relire clims, poêle et capteurs dans le titre « En marche »
- [x] Actions rapides : « Tout mettre en marche », les clims en chauffage à une consigne réglable (21 °C au départ, gardée avec celle du bouton « Allumer à »), le poêle n'est pas touché
- [x] Analyses des pièces en tuiles (point de rosée, air humide, confort sur la semaine) ; degrés-jours traduits en « chauffage nécessaire », en degrés par jour
- [x] Fiche d'un capteur : cartes d'analyse resserrées
- [x] Coup de chaud (douche, bain, lessive ; invité, enfant malade ailleurs) depuis la carte de chaque clim, Onecta comprise, quand sa pièce est dans le plan
- [ ] Journée des pièces qui paraît vide : à revoir sur capture d'écran
- [ ] Mauvaise page en ouvrant un capteur depuis l'onglet Appareils : à revoir sur capture d'écran
- [ ] Trous dans les courbes : le téléphone hors de portée des capteurs ne peut pas les lire ; tour d'arrière-plan allégé quand aucun capteur n'est entendu, relais à la maison à décider
- [x] Entretien de Jalon lu par Home : le fichier `jalon-echeances` ajoute ses entretiens aux rappels, sans doubler ceux déjà là
- [ ] Trous dans les courbes : le téléphone hors de portée des capteurs ne peut pas les lire ; tour d'arrière-plan allégé quand aucun capteur n'est entendu
- [x] Passerelle de la maison sur Arduino UNO Q : relève les capteurs toutes les 5 minutes, garde 60 jours, Home reprend ses relevés au retour dans l'appli et à chaque tour d'arrière-plan (`tool/uno_q`, réglage dans Réglages)
- [x] Trous dans les courbes : le téléphone hors de portée des capteurs ne peut pas les lire ; quand un tour n'a rien lu et que l'écoute n'entend aucun capteur, un seul capteur est essayé, à tour de rôle (environ 35 s au lieu de 145 s toutes les 5 minutes)
- [ ] Passerelle à la maison (Arduino UNO Q) qui écoute les capteurs en continu, relevés repris par Home sur le Wi-Fi
- [x] Trous dans les courbes : trace des tours Bluetooth (`tours-bluetooth.txt`, une ligne par tour, une dizaine de jours : retard sur le rythme prévu, état du Bluetooth, capteurs entendus et lus, appli ouverte ou non, économie de batterie), bilan des 24 dernières heures dans le rapport de problème, envoyée au PC avec les autres journaux
