import 'package:flutter/material.dart';

/// Carte d'une analyse : une pastille d'icône colorée, le titre, puis les lignes. Même langage que
/// l'accueil : coins arrondis, une couleur par grandeur.
class AnalysisCard extends StatelessWidget {
  const AnalysisCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext pContext) => Padding(
    // Cartes serrées : on en lit plusieurs d'affilée sans faire défiler pour rien
    padding: const EdgeInsets.only(top: 8),
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(pContext).textTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// Une ligne d'analyse précédée d'une petite icône qui dit de quoi elle parle.
class InfoLine extends StatelessWidget {
  const InfoLine({super.key, required this.icon, required this.text, this.textKey, this.color});

  final IconData icon;
  final String text;

  /// Clé du texte, pour les tests qui le lisent.
  final Key? textKey;
  final Color? color;

  @override
  Widget build(BuildContext pContext) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: 16,
            color: color ?? Theme.of(pContext).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, key: textKey)),
      ],
    ),
  );
}
