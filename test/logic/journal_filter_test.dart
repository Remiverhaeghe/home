import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/detail_log.dart';
import 'package:home/logic/journal_filter.dart';

void main() {
  final vText = [
    detailEntry(
      DateTime(2026, 11, 29, 11, 0, 5),
      'clim',
      '192.168.x.20 /common/basic_info : réponse en 310 ms',
    ),
    detailEntry(DateTime(2026, 11, 29, 11, 40), 'poele', '192.168.x.30 : étape 2 (« running »)'),
    detailEntry(
      DateTime(2026, 11, 29, 11, 50),
      'clim',
      'commande vers 192.168.x.20 refusée : code 403',
    ),
    detailEntry(DateTime(2026, 11, 29, 11, 59, 30), 'service', 'tour terminé'),
  ].join('\n');

  test('une ligne se relit avec sa date, son sujet et son message', () {
    final vEntries = parseJournal(vText);

    expect(vEntries, hasLength(4));
    expect(vEntries.first.at, DateTime(2026, 11, 29, 11, 0, 5));
    expect(vEntries.first.topic, 'clim');
    expect(vEntries.first.message, startsWith('192.168.x.20'));
    expect(journalText(vEntries), vText);
  });

  test('une ligne qui n\'a pas la forme du journal est ignorée', () {
    final vEntries = parseJournal('tout autre chose\n$vText\n\n2026-13 [x]');

    expect(vEntries, hasLength(4));
  });

  test('les sujets sont rangés par ordre alphabétique, sans doublon', () {
    expect(journalTopics(parseJournal(vText)), ['clim', 'poele', 'service']);
  });

  group('filtre', () {
    final vEntries = parseJournal(vText);

    test('sans sujet ni mot, tout passe', () {
      expect(filterJournal(vEntries), hasLength(4));
    });

    test('par sujet', () {
      expect(filterJournal(vEntries, pTopics: {'clim'}), hasLength(2));
      expect(filterJournal(vEntries, pTopics: {'clim', 'poele'}), hasLength(3));
    });

    test('par mot, sans tenir compte des majuscules', () {
      expect(filterJournal(vEntries, pQuery: 'REFUSÉE'), hasLength(1));
    });

    test('le mot ne cherche pas dans le sujet', () {
      expect(filterJournal(vEntries, pQuery: 'service'), isEmpty);
    });

    test('sujet et mot se cumulent', () {
      expect(filterJournal(vEntries, pTopics: {'poele'}, pQuery: 'refusée'), isEmpty);
      expect(filterJournal(vEntries, pTopics: {'clim'}, pQuery: 'refusée'), hasLength(1));
    });
  });

  group('dernières minutes', () {
    final vEntries = parseJournal(vText);
    final vNow = DateTime(2026, 11, 29, 12);

    test('seules les lignes de la fenêtre restent', () {
      expect(lastJournalMinutes(vEntries, vNow, 30), hasLength(3));
      expect(lastJournalMinutes(vEntries, vNow, 5), hasLength(1));
      expect(lastJournalMinutes(vEntries, vNow, 120), hasLength(4));
    });

    test('une ligne à l\'instant même de la limite reste, une ligne du futur est écartée', () {
      expect(lastJournalMinutes(vEntries, DateTime(2026, 11, 29, 11, 50), 10), hasLength(2));
      expect(lastJournalMinutes(vEntries, DateTime(2026, 11, 29, 11, 10), 60), hasLength(1));
    });
  });
}
