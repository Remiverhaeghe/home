/// Ce que montre l'accueil et dans quel ordre, au choix de l'utilisateur.
library;

import 'dart:convert';

enum DashBlock { weather, sun, saint, house }

/// Blocs montrés, dans l'ordre d'affichage. Au départ : tous.
class DashboardPrefs {
  const DashboardPrefs({this.shown = DashBlock.values});

  final List<DashBlock> shown;

  DashboardPrefs copyWith({List<DashBlock>? shown}) => DashboardPrefs(shown: shown ?? this.shown);
}

String dashboardPrefsJson(DashboardPrefs pPrefs) => const JsonEncoder.withIndent('  ').convert({
  'version': 1,
  'shown': [for (final vBlock in pPrefs.shown) vBlock.name],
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

    return DashboardPrefs(shown: vBlocks);
  } on FormatException {
    return const DashboardPrefs();
  }
}
