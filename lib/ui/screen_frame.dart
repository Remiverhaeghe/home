import 'package:flutter/material.dart';

/// Cadre d'un écran : un `Scaffold` ordinaire, ou, quand l'écran est rangé dans un onglet d'un écran
/// hôte ([embedded]), son contenu seul. Les actions de sa barre passent alors en rangée au-dessus,
/// pour qu'aucune ne se perde avec la barre.
Widget screenFrame({
  required bool embedded,
  required PreferredSizeWidget appBar,
  required Widget body,
  Widget? floatingActionButton,
}) {
  if (!embedded) {
    return Scaffold(appBar: appBar, body: body, floatingActionButton: floatingActionButton);
  }
  final vActions = appBar is AppBar ? appBar.actions : null;

  return Scaffold(
    floatingActionButton: floatingActionButton,
    body: Column(
      children: [
        if (vActions != null && vActions.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Row(mainAxisSize: MainAxisSize.min, children: vActions),
          ),
        Expanded(child: body),
      ],
    ),
  );
}
