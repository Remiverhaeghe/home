import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/search.dart';

/// Un résultat possible : ce qu'on lit, les mots où chercher, et ce qui s'ouvre au toucher.
class SearchItem {
  const SearchItem({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.icon = Icons.sensors,
    this.words = const [],
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// Mots en plus du titre et du sous-titre (nom d'origine, pièce).
  final List<String> words;
  final VoidCallback onTap;
}

/// Recherche des pièces, des capteurs et des écrans de l'appli.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.sensors,
    required this.screens,
    this.rooms = const [],
  });

  final List<SearchItem> sensors;
  final List<SearchItem> screens;

  /// Pièces de la maison, qui ouvrent leur fiche.
  final List<SearchItem> rooms;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  var _query = '';

  List<SearchItem> _filter(List<SearchItem> pItems) => [
    for (final vItem in pItems)
      if (searchMatches(_query, [vItem.title, ?vItem.subtitle, ...vItem.words])) vItem,
  ];

  Widget _section(
    BuildContext pContext,
    String pTitle,
    List<SearchItem> pItems, {
    String pKey = 'search-hit',
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text(pTitle, style: Theme.of(pContext).textTheme.titleSmall),
      ),
      for (final vItem in pItems)
        ListTile(
          key: Key('$pKey-${vItem.title}'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(vItem.icon),
          title: Text(vItem.title),
          subtitle: vItem.subtitle == null ? null : Text(vItem.subtitle!),
          onTap: vItem.onTap,
        ),
    ],
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSensors = _filter(widget.sensors);
    final vScreens = _filter(widget.screens);
    final vRooms = _filter(widget.rooms);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('search-field'),
          autofocus: true,
          decoration: InputDecoration(hintText: vTexts.searchHint, border: InputBorder.none),
          onChanged: (pValue) => setState(() => _query = pValue),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (vSensors.isEmpty && vScreens.isEmpty && vRooms.isEmpty)
            Text(vTexts.searchNone, key: const Key('search-none')),
          if (vRooms.isNotEmpty)
            _section(pContext, vTexts.searchRooms, vRooms, pKey: 'search-room'),
          if (vSensors.isNotEmpty) _section(pContext, vTexts.searchSensors, vSensors),
          if (vScreens.isNotEmpty) _section(pContext, vTexts.searchScreens, vScreens),
        ],
      ),
    );
  }
}
