import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_check.dart';
import 'package:home/logic/backup.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 9);
  const vOriginals = {'capteurs.json': '[]', 'pieces.json': '{"a":1}'};

  test('une archive qui contient tout à l\'identique n\'a aucun problème', () {
    expect(archiveProblems(backupJson(vOriginals, vNow), vOriginals), isEmpty);
  });

  test('un fichier manquant est nommé', () {
    final vText = backupJson({'capteurs.json': '[]'}, vNow);

    expect(archiveProblems(vText, vOriginals), ['pieces.json']);
  });

  test('un fichier différent de l\'original est nommé', () {
    final vText = backupJson({'capteurs.json': '[1]', 'pieces.json': '{"a":1}'}, vNow);

    expect(archiveProblems(vText, vOriginals), ['capteurs.json']);
  });

  test('un texte qui n\'est pas une archive est tout entier défectueux', () {
    expect(archiveProblems('pas du json', vOriginals), ['archive']);
    expect(archiveProblems('{"app":"autre"}', vOriginals), ['archive']);
  });

  test('le rapport s\'écrit et se relit', () {
    final vReport = ArchiveReport(at: vNow, files: 2, problems: const ['pieces.json']);

    final vBack = parseArchiveReport(archiveReportJson(vReport))!;

    expect(vBack.at, vNow);
    expect(vBack.files, 2);
    expect(vBack.problems, ['pieces.json']);
    expect(vBack.ok, isFalse);
    expect(ArchiveReport(at: vNow, files: 1).ok, isTrue);
  });

  test('un rapport abîmé ou incomplet est ignoré', () {
    expect(parseArchiveReport('pas du json'), isNull);
    expect(parseArchiveReport('[1]'), isNull);
    expect(parseArchiveReport('{"at":"hier","files":1,"problems":[]}'), isNull);
    expect(parseArchiveReport('{"at":"2026-12-07T09:00:00","files":"x","problems":[]}'), isNull);
    expect(parseArchiveReport('{"at":"2026-12-07T09:00:00","files":1}'), isNull);
  });
}
