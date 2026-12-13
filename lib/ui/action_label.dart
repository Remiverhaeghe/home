import 'package:flutter/material.dart';

/// Contenu d'un bouton d'action : une icône devant le libellé.
///
/// Les boutons gardent leur type (`FilledButton`, `TextButton`…) : seul leur contenu change.
class ActionLabel extends StatelessWidget {
  const ActionLabel(this.icon, this.label, {super.key});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext pContext) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 8),
      Flexible(child: Text(label)),
    ],
  );
}
