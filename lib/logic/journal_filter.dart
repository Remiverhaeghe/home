/// Lecture du journal détaillé : lignes `AAAA-MM-JJ HH:MM:SS [sujet] message`, filtrées par sujet
/// et par mot, ou limitées aux dernières minutes pour n'en partager qu'un extrait.
library;

/// Une ligne du journal.
class JournalEntry {
  const JournalEntry({required this.at, required this.topic, required this.message});

  final DateTime at;
  final String topic;
  final String message;

  String get line {
    String two(int pValue) => pValue.toString().padLeft(2, '0');

    return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}:'
        '${two(at.second)} [$topic] $message';
  }
}

final _lineShape = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2}) \[([^\]]+)\] (.*)$');

/// Relit le journal ; une ligne qui n'a pas la forme attendue est ignorée.
List<JournalEntry> parseJournal(String pText) {
  final rEntries = <JournalEntry>[];
  for (final vLine in pText.split('\n')) {
    final vMatch = _lineShape.firstMatch(vLine.trimRight());
    if (vMatch == null) {
      continue;
    }
    final vNumbers = [for (var vIndex = 1; vIndex <= 6; vIndex++) int.parse(vMatch.group(vIndex)!)];
    rEntries.add(
      JournalEntry(
        at: DateTime(
          vNumbers[0],
          vNumbers[1],
          vNumbers[2],
          vNumbers[3],
          vNumbers[4],
          vNumbers[5],
        ),
        topic: vMatch.group(7)!,
        message: vMatch.group(8)!,
      ),
    );
  }

  return rEntries;
}

/// Sujets présents, par ordre alphabétique.
List<String> journalTopics(List<JournalEntry> pEntries) =>
    {for (final vEntry in pEntries) vEntry.topic}.toList()..sort();

/// Lignes dont le sujet est dans [pTopics] (tous si la liste est vide) et dont le message
/// contient [pQuery], sans tenir compte des majuscules.
List<JournalEntry> filterJournal(
  List<JournalEntry> pEntries, {
  Set<String> pTopics = const {},
  String pQuery = '',
}) {
  final vQuery = pQuery.trim().toLowerCase();

  return [
    for (final vEntry in pEntries)
      if ((pTopics.isEmpty || pTopics.contains(vEntry.topic)) &&
          (vQuery.isEmpty || vEntry.message.toLowerCase().contains(vQuery)))
        vEntry,
  ];
}

/// Lignes des [pMinutes] dernières minutes avant [pNow].
List<JournalEntry> lastJournalMinutes(List<JournalEntry> pEntries, DateTime pNow, int pMinutes) {
  final vSince = pNow.subtract(Duration(minutes: pMinutes));

  return [
    for (final vEntry in pEntries)
      if (!vEntry.at.isBefore(vSince) && !vEntry.at.isAfter(pNow)) vEntry,
  ];
}

String journalText(List<JournalEntry> pEntries) => pEntries.map((pEntry) => pEntry.line).join('\n');
