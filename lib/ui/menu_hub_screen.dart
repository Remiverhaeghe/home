import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/search.dart';
import 'menu_entry.dart';

/// Onglet « Menu » : tous les écrans de l'appli rangés par famille, en tuiles, avec une recherche
/// qui garde les tuiles dont le nom contient les mots tapés.
class MenuHubScreen extends StatefulWidget {
  const MenuHubScreen({super.key, required this.groups});

  final List<MenuGroup> groups;

  @override
  State<MenuHubScreen> createState() => _MenuHubScreenState();
}

class _MenuHubScreenState extends State<MenuHubScreen> {
  var _query = '';

  Widget _tile(BuildContext pContext, MenuEntry pEntry) => Card(
    key: Key('menu-${pEntry.label}'),
    margin: EdgeInsets.zero,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: pEntry.enabled ? pEntry.onTap : null,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(pEntry.icon, size: 28),
            const SizedBox(height: 6),
            Text(
              pEntry.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(pContext).textTheme.labelMedium,
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vShown = [
      for (final vGroup in widget.groups)
        MenuGroup(vGroup.title, [
          for (final vEntry in vGroup.entries)
            if (searchMatches(_query, [vEntry.label])) vEntry,
        ]),
    ].where((pGroup) => pGroup.entries.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.menuTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('menu-search'),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: vTexts.menuSearchHint,
                border: const OutlineInputBorder(),
              ),
              onChanged: (pValue) => setState(() => _query = pValue),
            ),
            if (vShown.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(vTexts.menuNone, key: const Key('menu-none')),
              ),
            for (final vGroup in vShown) ...[
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 8),
                child: Text(vGroup.title, style: Theme.of(pContext).textTheme.titleSmall),
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.05,
                children: [for (final vEntry in vGroup.entries) _tile(pContext, vEntry)],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
