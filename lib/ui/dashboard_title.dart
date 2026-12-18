import 'package:flutter/material.dart';

/// Titre d'un bloc de l'accueil, précédé d'une icône.
class DashboardTitle extends StatelessWidget {
  const DashboardTitle({
    super.key,
    required this.icon,
    required this.text,
    this.iconKey,
    this.iconColor,
    this.trailing,
  });

  final IconData icon;
  final String text;
  final Key? iconKey;

  /// Couleur de l'icône ; la couleur principale du thème par défaut.
  final Color? iconColor;

  /// Bouton en fin de titre (relire, régler) ; rien par défaut.
  final Widget? trailing;

  @override
  Widget build(BuildContext pContext) {
    final vTheme = Theme.of(pContext);

    return Row(
      children: [
        Icon(icon, key: iconKey, size: 22, color: iconColor ?? vTheme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: vTheme.textTheme.titleMedium)),
        ?trailing,
      ],
    );
  }
}

/// Carte d'un bloc de l'accueil. [pBare] la rend sans cadre ni marge, pour la ranger dans la carte
/// « Aujourd'hui » : la clé reste sur le contenu, les tests et les liens la retrouvent.
Widget dashCard({required Key pKey, required bool pBare, required Widget pChild}) {
  if (pBare) {
    return KeyedSubtree(key: pKey, child: pChild);
  }

  return Card(
    key: pKey,
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(16), child: pChild),
  );
}
