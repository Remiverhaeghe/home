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
    this.hint,
    this.hintKey,
  });

  final IconData icon;
  final String text;
  final Key? iconKey;

  /// Couleur de l'icône ; la couleur principale du thème par défaut.
  final Color? iconColor;

  /// Bouton en fin de titre (relire, régler) ; rien par défaut.
  final Widget? trailing;

  /// Explication courte, derrière une icône « i » : elle s'affiche au toucher au lieu de prendre
  /// des lignes sous le titre.
  final String? hint;

  /// Clé de l'icône d'explication, pour les tests.
  final Key? hintKey;

  @override
  Widget build(BuildContext pContext) {
    final vTheme = Theme.of(pContext);

    return Row(
      children: [
        Icon(icon, key: iconKey, size: 22, color: iconColor ?? vTheme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: vTheme.textTheme.titleMedium)),
        if (hint != null) HintIcon(text: hint!, key: hintKey),
        ?trailing,
      ],
    );
  }
}

/// Icône « i » qui montre une explication au toucher, pour garder l'écran court : le texte n'est
/// lu que par celui qui le veut.
class HintIcon extends StatelessWidget {
  const HintIcon({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext pContext) => Tooltip(
    message: text,
    triggerMode: TooltipTriggerMode.tap,
    showDuration: const Duration(seconds: 10),
    margin: const EdgeInsets.symmetric(horizontal: 24),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Icon(
        Icons.info_outline,
        size: 20,
        semanticLabel: text,
        color: Theme.of(pContext).colorScheme.onSurfaceVariant,
      ),
    ),
  );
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
