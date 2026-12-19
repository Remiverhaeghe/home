import 'package:flutter/material.dart';

/// Une donnée clé en tuile : une icône et un mot, la valeur en gros, un détail court. Sert aux
/// cartes d'analyse pour se lire d'un coup d'œil au lieu de phrases.
class KeyTile {
  const KeyTile({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    this.color,
    this.score,
    this.valueKey,
    this.hint,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Color? color;

  /// Note sur 5, dessinée en points sous la valeur ; null sans note.
  final int? score;

  /// Clé de la valeur, pour les tests qui la lisent.
  final Key? valueKey;

  /// Explication courte, affichée au toucher d'une icône « i » dans la tuile.
  final String? hint;
}

/// Tuiles sur deux colonnes (trois sur un écran large, ou quand il n'y en a que trois), de même
/// largeur ; une dernière tuile seule
/// prend toute la ligne au lieu de laisser un trou.
class KeyTileGrid extends StatelessWidget {
  const KeyTileGrid({super.key, required this.tiles});

  final List<KeyTile> tiles;

  @override
  Widget build(BuildContext pContext) => LayoutBuilder(
    builder: (pLayout, pConstraints) {
      // Trois tuiles tiennent sur une seule rangée : pas de deuxième ligne pour une tuile seule
      final vColumns =
          pConstraints.maxWidth >= 600 || (tiles.length == 3 && pConstraints.maxWidth >= 300)
          ? 3
          : 2;
      const vGap = 8.0;
      final vWidth = (pConstraints.maxWidth - vGap * (vColumns - 1)) / vColumns;

      return Wrap(
        spacing: vGap,
        runSpacing: vGap,
        children: [
          for (final (vIndex, vTile) in tiles.indexed)
            SizedBox(
              width: vIndex == tiles.length - 1 && tiles.length % vColumns == 1
                  ? pConstraints.maxWidth
                  : vWidth,
              child: _TileView(tile: vTile),
            ),
        ],
      );
    },
  );
}

class _TileView extends StatelessWidget {
  const _TileView({required this.tile});

  final KeyTile tile;

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;
    final vText = Theme.of(pContext).textTheme;
    final vColor = tile.color ?? vScheme.primary;
    final vScore = tile.score;

    return Semantics(
      container: true,
      label: [tile.label, tile.value, ?tile.detail].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: vScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(tile.icon, size: 16, color: vColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tile.label,
                    style: vText.labelMedium?.copyWith(color: vScheme.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (tile.hint case final String vHint)
                  Tooltip(
                    message: vHint,
                    triggerMode: TooltipTriggerMode.tap,
                    showDuration: const Duration(seconds: 10),
                    child: Icon(Icons.info_outline, size: 16, color: vScheme.onSurfaceVariant),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                tile.value,
                key: tile.valueKey,
                maxLines: 1,
                style: vText.titleLarge?.copyWith(color: vColor, fontWeight: FontWeight.w600),
              ),
            ),
            if (vScore != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    for (var vIndex = 1; vIndex <= 5; vIndex++)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(
                          vIndex <= vScore ? Icons.circle : Icons.circle_outlined,
                          size: 10,
                          color: vColor,
                        ),
                      ),
                  ],
                ),
              ),
            if (tile.detail case final String vDetail)
              Text(vDetail, style: vText.bodySmall?.copyWith(color: vScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Durée courte pour une tuile : « 45 min », « 2 h 05 », « 3 j 4 h » ([pDay] : unité du jour).
String tileSpan(Duration pSpan, {String pDay = 'j'}) {
  final vMinutes = pSpan.inMinutes;
  if (vMinutes < 60) {
    return '$vMinutes min';
  }
  if (vMinutes < 48 * 60) {
    return '${vMinutes ~/ 60} h ${(vMinutes % 60).toString().padLeft(2, '0')}';
  }
  final vHours = (vMinutes % (24 * 60)) ~/ 60;

  return '${vMinutes ~/ (24 * 60)} $pDay${vHours == 0 ? '' : ' $vHours h'}';
}
