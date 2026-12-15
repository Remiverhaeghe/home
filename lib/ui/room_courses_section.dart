import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/chantier_shopping.dart';
import '../state/site_budget_controller.dart';
import 'dashboard_title.dart';

/// Courses d'une pièce reçues d'Atelier : chaque article se coche une fois acheté, avec ce qu'il
/// reste à payer quand les prix sont connus. Rien ne s'affiche tant qu'Atelier n'en a pas envoyé.
class RoomCoursesSection extends StatelessWidget {
  const RoomCoursesSection({super.key, required this.room, required this.controller});

  final String room;
  final SiteBudgetController controller;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vMoney = NumberFormat('0.00', Localizations.localeOf(pContext).toString());

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vLines = coursesOfRoom(controller.courses, room);
        if (vLines.isEmpty) {
          return const SizedBox.shrink();
        }
        final vRest = coursesRemaining(vLines);

        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardTitle(icon: Icons.shopping_cart_outlined, text: vTexts.roomCoursesTitle),
              for (final vLine in vLines)
                CheckboxListTile(
                  key: Key('course-${vLine.id}'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: vLine.done,
                  onChanged: (pValue) => controller.setCourseDone(vLine.id, pValue ?? false),
                  title: Text(vTexts.roomCoursesLine(vLine.quantity, vLine.label)),
                  subtitle: vLine.total == null
                      ? null
                      : Text(vTexts.siteBudgetAmountValue(vMoney.format(vLine.total))),
                ),
              if (vRest.total > 0)
                Text(
                  vRest.incomplete
                      ? vTexts.roomCoursesRestIncomplete(vMoney.format(vRest.total))
                      : vTexts.roomCoursesRest(vMoney.format(vRest.total)),
                  key: const Key('courses-rest'),
                ),
            ],
          ),
        );
      },
    );
  }
}
