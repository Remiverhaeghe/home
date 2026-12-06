/// Ce que montre l'accueil et dans quel ordre, au choix de l'utilisateur.
library;

import 'dart:convert';

enum DashBlock {
  today,
  weather,
  sun,
  saint,
  house,
  alerts,
  attention,
  advice,
  heating,
  budget,
  rooms,
  curves,
  ac,
  status,
  cold,
  plan,
  quick,
  running,
  favorites,
}

/// Onglet ouvert au lancement de l'appli. L'ordre est celui de la barre du bas ; un onglet absent
/// (pas de maison, pas de chauffage) ramène à l'accueil.
enum StartScreen { home, sensors, rooms, settings }

/// Blocs montrés au départ, en trois étages : l'état de la maison (la météo d'abord, les chiffres,
/// ce qui demande de l'attention), puis ce qu'on fait tous les jours (ce qui est allumé, les
/// raccourcis, les pièces), puis le détail (conseils, plan, pièces froides). Les autres blocs
/// s'ajoutent dans le réglage de l'accueil.
const defaultDashBlocks = [
  DashBlock.today,
  DashBlock.status,
  DashBlock.attention,
  DashBlock.favorites,
  DashBlock.running,
  DashBlock.quick,
  DashBlock.rooms,
  DashBlock.advice,
  DashBlock.house,
  DashBlock.plan,
  DashBlock.cold,
];

/// Blocs montrés, dans l'ordre d'affichage.
class DashboardPrefs {
  const DashboardPrefs({
    this.shown = defaultDashBlocks,
    this.start = StartScreen.home,
    this.favorites = const [],
  });

  final List<DashBlock> shown;
  final StartScreen start;

  /// Pièces et appareils épinglés sur l'accueil, dans l'ordre où on les a épinglés (voir
  /// [roomFavorite] et [deviceFavorite]).
  final List<String> favorites;

  DashboardPrefs copyWith({List<DashBlock>? shown, StartScreen? start, List<String>? favorites}) =>
      DashboardPrefs(
        shown: shown ?? this.shown,
        start: start ?? this.start,
        favorites: favorites ?? this.favorites,
      );
}

/// Clé d'une pièce épinglée.
String roomFavorite(String pRoom) => 'piece:$pRoom';

/// Clé d'un appareil épinglé : son type et l'identifiant de sa source.
String deviceFavorite(String pKind, String pRef) => 'appareil:$pKind:$pRef';

String dashboardPrefsJson(DashboardPrefs pPrefs) => const JsonEncoder.withIndent('  ').convert({
  'version': 1,
  'shown': [for (final vBlock in pPrefs.shown) vBlock.name],
  'start': pPrefs.start.name,
  'favorites': pPrefs.favorites,
});

/// Relit le fichier ; un fichier abîmé redonne l'accueil de départ, un bloc inconnu est ignoré et
/// un bloc répété n'est gardé qu'une fois.
DashboardPrefs parseDashboardPrefs(String pText) {
  try {
    final vDecoded = jsonDecode(pText);
    if (vDecoded is! Map<String, Object?> || vDecoded['shown'] is! List<Object?>) {
      return const DashboardPrefs();
    }
    final vBlocks = <DashBlock>[];
    for (final vName in vDecoded['shown']! as List<Object?>) {
      for (final vBlock in DashBlock.values) {
        if (vBlock.name == vName && !vBlocks.contains(vBlock)) {
          vBlocks.add(vBlock);
        }
      }
    }

    // L'ancien onglet Chauffage a rejoint les appareils.
    final vSaved = vDecoded['start'] == 'heating' ? 'sensors' : vDecoded['start'];
    final vStart = StartScreen.values.firstWhere(
      (pScreen) => pScreen.name == vSaved,
      orElse: () => StartScreen.home,
    );

    final vFavorites = <String>[];
    final vSavedFavorites = vDecoded['favorites'];
    if (vSavedFavorites is List<Object?>) {
      for (final vFavorite in vSavedFavorites) {
        if (vFavorite is String && vFavorite.isNotEmpty && !vFavorites.contains(vFavorite)) {
          vFavorites.add(vFavorite);
        }
      }
    }

    return DashboardPrefs(shown: _withToday(vBlocks), start: vStart, favorites: vFavorites);
  } on FormatException {
    return const DashboardPrefs();
  }
}

/// Un accueil qui montrait séparément la météo, le soleil et le saint reçoit la carte
/// « Aujourd'hui », qui les réunit, à la place de la météo.
List<DashBlock> _withToday(List<DashBlock> pBlocks) {
  const vParts = [DashBlock.weather, DashBlock.sun, DashBlock.saint];
  if (pBlocks.contains(DashBlock.today) || !vParts.every(pBlocks.contains)) {
    return pBlocks;
  }

  return [
    for (final vBlock in pBlocks)
      if (vBlock == DashBlock.weather)
        DashBlock.today
      else if (vBlock != DashBlock.sun && vBlock != DashBlock.saint)
        vBlock,
  ];
}
