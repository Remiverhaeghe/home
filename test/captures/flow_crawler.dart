/// Parcours automatique d'une appli pour en photographier les écrans (voir `flow_test.dart`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parcours de l'appli sur le foyer fictif : chaque onglet, puis ce qu'on atteint en touchant une
/// ligne ou une carte, sur deux niveaux. Chaque écran atteint est photographié et son lien avec
/// l'écran d'où l'on vient est noté dans `png/flow.json`, pour dessiner le parcours.
var _maxDepth = 2;
const _maxTapsPerScreen = 16;
const _maxShots = 140;

final _nodes = <Map<String, Object?>>[];
final _seen = <String>{};

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i', //
  'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'œ': 'oe',
};

String _slug(String pText) {
  final vBuffer = StringBuffer();
  for (final vChar in pText.toLowerCase().split('')) {
    vBuffer.write(_accents[vChar] ?? vChar);
  }
  final vClean = vBuffer.toString().replaceAll(RegExp('[^a-z0-9]+'), '-');

  return vClean.replaceAll(RegExp(r'^-+|-+$'), '');
}

/// Exécute [pBody] dans une zone qui avale les erreurs des appels asynchrones lancés par un
/// toucher (sélecteur de fichiers absent d'ici, par exemple) : elles ne doivent pas faire échouer
/// le parcours.
Future<void> _guarded(Future<void> Function() pBody) {
  final vDone = Completer<void>();
  runZonedGuarded(() async {
    try {
      await pBody();
    } finally {
      vDone.complete();
    }
  }, (pError, pStack) {});

  return vDone.future;
}

Future<void> _wait(WidgetTester pTester) async {
  for (var vStep = 0; vStep < 6; vStep++) {
    await pTester.pump(const Duration(milliseconds: 150));
    while (pTester.takeException() != null) {
      // Une erreur d'un greffon absent ne compte pas : on passe
    }
  }
}

String _pageTitle(WidgetTester pTester) {
  if (find.byType(Scaffold).evaluate().isEmpty) {
    return '';
  }
  final vBar = find.descendant(of: find.byType(Scaffold).last, matching: find.byType(AppBar));
  if (vBar.evaluate().isNotEmpty) {
    final vTexts = find.descendant(of: vBar.first, matching: find.byType(Text));
    if (vTexts.evaluate().isNotEmpty) {
      final vData = pTester.widget<Text>(vTexts.first).data;
      if (vData != null && vData.trim().isNotEmpty) {
        return vData.trim();
      }
    }
  }

  return '';
}

String _modalTitle(WidgetTester pTester) {
  if (find
      .byWidgetPredicate((pWidget) => pWidget is Dialog || pWidget is BottomSheet)
      .evaluate()
      .isEmpty) {
    return '';
  }
  final vTexts = find.descendant(
    of: find.byWidgetPredicate((pWidget) => pWidget is Dialog || pWidget is BottomSheet).last,
    matching: find.byType(Text),
  );
  if (vTexts.evaluate().isNotEmpty) {
    final vData = pTester.widget<Text>(vTexts.first).data;
    if (vData != null && vData.trim().isNotEmpty) {
      return vData.trim();
    }
  }

  return '';
}

/// Les lignes et cartes qu'on peut toucher sur l'écran affiché.
List<Element> _targets() {
  final rFound = <Element>[];
  find
      .byWidgetPredicate(
        (pWidget) =>
            (pWidget is ListTile && pWidget.onTap != null) ||
            (pWidget is InkWell && pWidget.onTap != null),
      )
      .evaluate()
      .forEach((pElement) {
        if (pElement.widget is InkWell &&
            pElement.findAncestorWidgetOfExactType<ListTile>() != null) {
          return;
        }
        if (pElement.findAncestorWidgetOfExactType<AppBar>() != null ||
            pElement.findAncestorWidgetOfExactType<NavigationBar>() != null) {
          return;
        }
        rFound.add(pElement);
      });

  return rFound;
}

/// La page affichée au premier plan (sans compter les boîtes de dialogue).
Route<Object?>? _route(WidgetTester pTester) {
  final vScaffolds = find.byType(Scaffold);

  return vScaffolds.evaluate().isEmpty ? null : ModalRoute.of(pTester.element(vScaffolds.last));
}

Future<void> _back(WidgetTester pTester, Route<Object?>? pRoute) async {
  for (var vTry = 0; vTry < 4 && !identical(_route(pTester), pRoute); vTry++) {
    final vNav = pTester.state<NavigatorState>(find.byType(Navigator).first);
    if (!vNav.canPop()) {
      return;
    }
    vNav.pop();
    await _wait(pTester);
  }
}

Future<void> _record(
  WidgetTester pTester, {
  required String pTitle,
  required String pParent,
  required String pKind,
}) async {
  final vId = '${(_nodes.length + 1).toString().padLeft(3, '0')}-${_slug(pTitle)}';
  await _capture!('flow/$vId');
  _nodes.add({'id': vId, 'title': pTitle, 'parent': pParent, 'kind': pKind});
}

Future<void> _explore(WidgetTester pTester, String pParent, int pDepth) async {
  final vCount = _targets().length;
  for (var vAt = 0; vAt < vCount && vAt < _maxTapsPerScreen && _nodes.length < _maxShots; vAt++) {
    final vList = _targets();
    if (vAt >= vList.length) {
      break;
    }
    final vElement = vList[vAt];
    final vBefore = _route(pTester);
    try {
      final vFinder = find.byElementPredicate((pOther) => identical(pOther, vElement));
      await _guarded(() async {
        await pTester.ensureVisible(vFinder);
        await pTester.tap(vFinder, warnIfMissed: false);
        await _wait(pTester);
      });
    } on Object {
      while (pTester.takeException() != null) {
        // Erreur ignorée
      }
      continue;
    }
    if (!identical(_route(pTester), vBefore)) {
      final vTitle = _pageTitle(pTester);
      if (vTitle.isNotEmpty && _seen.add('page-$vTitle')) {
        await _record(pTester, pTitle: vTitle, pParent: pParent, pKind: 'page');
        if (pDepth < _maxDepth) {
          await _explore(pTester, _nodes.last['id']! as String, pDepth + 1);
        }
      }
      await _back(pTester, vBefore);
    } else if (find
        .byWidgetPredicate((pWidget) => pWidget is Dialog || pWidget is BottomSheet)
        .evaluate()
        .isNotEmpty) {
      final vTitle = _modalTitle(pTester);
      if (vTitle.isNotEmpty && _seen.add('modal-$vTitle')) {
        await _record(pTester, pTitle: vTitle, pParent: pParent, pKind: 'modal');
      }
      final vNav = pTester.state<NavigatorState>(find.byType(Navigator).first);
      if (vNav.canPop()) {
        vNav.pop();
        await _wait(pTester);
      }
    }
  }
}

/// Écran photographié par [crawlScreens] : le nom du fichier, sans extension.
Future<void> Function(String)? _capture;

/// Parcourt l'appli déjà affichée : chaque onglet, puis ce qu'on atteint en touchant une ligne ou
/// une carte, sur deux niveaux. [pCapture] photographie l'écran sous le nom donné ; les liens entre
/// écrans sont écrits dans [pOut] ; [pMaxDepth] est le nombre de niveaux d'écrans suivis.
Future<void> crawlScreens(
  WidgetTester pTester,
  Future<void> Function(String pName) pCapture, {
  String pOut = 'test/captures/png/flow.json',
  int pMaxDepth = 2,
}) async {
  _capture = pCapture;
  _maxDepth = pMaxDepth;
  _nodes.clear();
  _seen.clear();
  // Les greffons du téléphone n'existent pas ici : leurs appels rendent « rien », sans plantage
  for (final vChannel in const [
    'dev.fluttercommunity.plus/share',
    'miguelruivo.flutter.plugins.filepicker',
    'plugins.flutter.io/image_picker',
    'plugins.flutter.io/url_launcher',
    'dexterous.com/flutter/local_notifications',
    'home_widget',
    'flutter.baseflow.com/permissions/methods',
    'plugins.flutter.io/local_auth',
  ]) {
    pTester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel(vChannel),
      (pCall) async => null,
    );
  }
  pTester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (pCall) async => Directory.systemTemp.path,
  );
  await _wait(pTester);

  final vTabCount = find.byType(NavigationDestination).evaluate().length;
  if (vTabCount == 0) {
    await _record(pTester, pTitle: _pageTitle(pTester), pParent: '', pKind: 'tab');
    await _explore(pTester, _nodes.last['id']! as String, 1);
  }
  for (var vTab = 0; vTab < vTabCount; vTab++) {
    for (var vTry = 0; vTry < 6; vTry++) {
      final vNav = pTester.state<NavigatorState>(find.byType(Navigator).first);
      if (!vNav.canPop()) {
        break;
      }
      vNav.pop();
      await _wait(pTester);
    }
    await pTester.tap(find.byType(NavigationDestination).at(vTab));
    await _wait(pTester);
    final vLabel = pTester
        .widget<NavigationDestination>(find.byType(NavigationDestination).at(vTab))
        .label;
    await _record(pTester, pTitle: vLabel, pParent: '', pKind: 'tab');
    await _explore(pTester, _nodes.last['id']! as String, 1);
  }

  final vOut = File(pOut);
  vOut.parent.createSync(recursive: true);
  vOut.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(_nodes));
  expect(_nodes, isNotEmpty);
}
