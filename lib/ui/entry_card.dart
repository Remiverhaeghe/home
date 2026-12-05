import 'package:flutter/material.dart';

/// Entrée de menu en carte : pastille d'icône colorée, titre, sous-titre et chevron. Toucher la
/// carte touche la ligne : [key] se pose sur la carte, une seule fois.
class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext pContext) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
        child: Icon(icon, size: 22, color: color),
      ),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
