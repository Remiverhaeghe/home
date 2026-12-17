import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/dashboard_refresh_button.dart';

import '../support/localized.dart';

void main() {
  testWidgets('le bouton relit les sondes, tourne pendant la lecture puis le dit', (pTester) async {
    final vDone = Completer<void>();
    var vCalls = 0;
    await pTester.pumpWidget(
      localized(
        Scaffold(
          appBar: AppBar(
            actions: [
              DashboardRefreshButton(
                onRefresh: () {
                  vCalls++;

                  return vDone.future;
                },
              ),
            ],
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-refresh')));
    await pTester.pump();
    expect(vCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Un second appui pendant la lecture ne relance rien
    await pTester.tap(find.byKey(const Key('dash-refresh')));
    await pTester.pump();
    expect(vCalls, 1);

    vDone.complete();
    await pTester.pumpAndSettle();
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.text('Mesures relues'), findsOneWidget);
  });
}
