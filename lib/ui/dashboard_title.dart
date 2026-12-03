import 'package:flutter/material.dart';

/// Titre d'un bloc de l'accueil, précédé d'une icône.
class DashboardTitle extends StatelessWidget {
  const DashboardTitle({super.key, required this.icon, required this.text, this.iconKey});

  final IconData icon;
  final String text;
  final Key? iconKey;

  @override
  Widget build(BuildContext pContext) {
    final vTheme = Theme.of(pContext);

    return Row(
      children: [
        Icon(icon, key: iconKey, size: 22, color: vTheme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: vTheme.textTheme.titleMedium)),
      ],
    );
  }
}
