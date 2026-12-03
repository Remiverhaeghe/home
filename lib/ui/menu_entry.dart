import 'package:flutter/material.dart';

/// Une entrée du menu : une icône, un libellé et ce qui s'ouvre au toucher.
class MenuEntry {
  const MenuEntry(this.icon, this.label, this.onTap, {this.enabled = true});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
}

/// Une famille d'entrées du menu, sous un titre.
class MenuGroup {
  const MenuGroup(this.title, this.entries);

  final String title;
  final List<MenuEntry> entries;
}
