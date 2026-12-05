import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/saints.dart';
import 'dashboard_title.dart';

/// Saint du jour et fêtes du jour (Pâques, Ascension, fêtes civiles…), avec la date.
class DashboardSaintCard extends StatelessWidget {
  const DashboardSaintCard({super.key, required this.day, this.bare = false});

  final DateTime day;

  /// Sans cadre : la carte « Aujourd'hui » la range avec la météo et le soleil.
  final bool bare;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vFeasts = feastsOfDay(day);
    final vDate = DateFormat.MMMMEEEEd(Localizations.localeOf(pContext).toString()).format(day);

    return dashCard(
      pKey: const Key('dash-saint'),
      pBare: bare,
      pChild: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vDate, style: vTheme.bodySmall),
            const SizedBox(height: 4),
            DashboardTitle(icon: Icons.cake_outlined, text: vTexts.dashSaintTitle),
            Text(saintOfDay(day), key: const Key('dash-saint-name'), style: vTheme.headlineSmall),
            for (final vFeast in vFeasts)
              Text(vFeast, key: Key('dash-feast-$vFeast'), style: vTheme.bodyLarge),
          ],
        ),
    );
  }
}
