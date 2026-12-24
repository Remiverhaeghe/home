import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/about_storage_section.dart';

import '../support/localized.dart';

void main() {
  testWidgets('le total et les quatre familles s\'affichent', (pTester) async {
    final vFiles = BackgroundFiles(Directory.systemTemp);

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutStorageSection(
            files: vFiles,
            sizes: (_) async => {
              'journal-detail.txt': 2048,
              'capteurs.json': 3 * 1024 * 1024,
              'maison.json': 100,
            },
          ),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('storage-total')), findsOneWidget);
    expect(find.text('Journaux 2 Ko'), findsOneWidget);
    expect(find.text('Relevés 3 Mo'), findsOneWidget);
    expect(find.text('Sauvegardes 0 o'), findsOneWidget);
    expect(find.text('Reste 100 o'), findsOneWidget);
    expect(find.byKey(const Key('storage-light-fine')), findsOneWidget);
  });

  testWidgets('le feu passe à l\'orange puis au rouge quand la place grossit', (pTester) async {
    final vFiles = BackgroundFiles(Directory.systemTemp);
    Future<void> show(int pBytes) async {
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: AboutStorageSection(
              key: ValueKey(pBytes),
              files: vFiles,
              sizes: (_) async => {'capteurs.json': pBytes},
            ),
          ),
        ),
      );
      await pTester.pumpAndSettle();
    }

    await show(150 * 1024 * 1024);
    expect(find.byKey(const Key('storage-light-watch')), findsOneWidget);
    await show(400 * 1024 * 1024);
    expect(find.byKey(const Key('storage-light-heavy')), findsOneWidget);
  });
}
