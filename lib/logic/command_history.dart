/// Historique des commandes envoyées aux clims, au poêle et aux relais : toujours tenu, que le
/// journal détaillé soit activé ou non, et jamais de mot de passe ni d'adresse complète.
library;

import 'dart:convert';

enum CommandKind { ac, stove, relay }

/// D'où vient la commande : un geste dans l'appli, le plan de chauffe, ou autre chose (télécommande,
/// appli du constructeur) que l'appli n'a fait que constater.
enum CommandSource { manual, plan, external }

/// Nombre maximum de commandes gardées ; les plus anciennes partent d'abord.
const commandHistoryMax = 200;

class CommandEntry {
  const CommandEntry({
    required this.at,
    required this.kind,
    required this.text,
    this.source = CommandSource.manual,
  });

  final DateTime at;
  final CommandKind kind;

  /// Ce qui a été envoyé, avec l'adresse masquée (`clim 192.168.x.20 : consigne 21 °C`).
  final String text;
  final CommandSource source;
}

/// Ajoute une commande en tête (la plus récente d'abord) et garde les [commandHistoryMax] dernières.
List<CommandEntry> addCommand(List<CommandEntry> pHistory, CommandEntry pEntry) =>
    [pEntry, ...pHistory].take(commandHistoryMax).toList();

/// Les commandes d'une sorte, ou toutes quand [pKind] est nul.
List<CommandEntry> commandsOfKind(List<CommandEntry> pHistory, CommandKind? pKind) => [
  for (final vEntry in pHistory)
    if (pKind == null || vEntry.kind == pKind) vEntry,
];

/// Fichier `commandes.json`, version 1.
String commandHistoryJson(List<CommandEntry> pHistory) => jsonEncode({
  'version': 1,
  'commands': [
    for (final vEntry in pHistory)
      {
        'at': vEntry.at.toIso8601String(),
        'kind': vEntry.kind.name,
        'text': vEntry.text,
        'source': vEntry.source.name,
      },
  ],
});

/// Relit le fichier, du plus récent au plus ancien ; une entrée illisible est ignorée, un fichier
/// abîmé ou d'une autre version donne un historique vide.
List<CommandEntry> parseCommandHistory(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return [];
  }
  final vList = vRoot is Map<String, dynamic> && vRoot['version'] == 1 ? vRoot['commands'] : null;
  if (vList is! List) {
    return [];
  }
  final rHistory = <CommandEntry>[];
  for (final vItem in vList) {
    if (vItem is! Map<String, dynamic>) {
      continue;
    }
    final vAt = vItem['at'] is String ? DateTime.tryParse(vItem['at'] as String) : null;
    final vKind = CommandKind.values.where((pK) => pK.name == vItem['kind']).firstOrNull;
    final vText = vItem['text'];
    if (vAt == null || vKind == null || vText is! String || vText.trim().isEmpty) {
      continue;
    }
    rHistory.add(
      CommandEntry(
        at: vAt,
        kind: vKind,
        text: vText.trim(),
        source:
            CommandSource.values.where((pS) => pS.name == vItem['source']).firstOrNull ??
            CommandSource.manual,
      ),
    );
  }
  rHistory.sort((pA, pB) => pB.at.compareTo(pA.at));

  return rHistory.take(commandHistoryMax).toList();
}
