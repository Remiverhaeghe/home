import 'package:flutter/material.dart';

/// Un écran hôte à onglets : réunit des écrans proches sous un seul titre et une seule entrée de
/// menu. Chaque onglet est un écran construit avec `embedded: true`, sans barre à lui.
class TabbedScreen extends StatelessWidget {
  const TabbedScreen({super.key, required this.title, required this.tabs});

  final String title;

  /// Libellé de l'onglet et son contenu.
  final List<(String, Widget)> tabs;

  @override
  Widget build(BuildContext pContext) => DefaultTabController(
    length: tabs.length,
    child: Scaffold(
      appBar: AppBar(
        title: Text(title),
        bottom: TabBar(
          tabs: [
            for (final (vLabel, _) in tabs) Tab(key: Key('tab-$vLabel'), text: vLabel),
          ],
        ),
      ),
      body: TabBarView(children: [for (final (_, vChild) in tabs) vChild]),
    ),
  );
}
