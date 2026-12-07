import 'package:flutter/material.dart';

/// Icône dans une pastille ronde teintée : le repère visuel des entrées de menu et des titres de
/// section, aux couleurs de l'accueil.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, this.size = 40});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext pContext) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
    child: Icon(icon, size: size * 0.55, color: color),
  );
}

/// Teintes des familles d'appareils : clims en bleu, poêle en orangé, pilotage en ambre.
abstract final class DeviceTones {
  static const ac = Color(0xFF5AB4E0);
  static const stove = Color(0xFFFF7043);
  static const plan = Color(0xFFF2A65A);
  static const sensor = Color(0xFF6FCF97);
}
