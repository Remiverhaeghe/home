import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// Bouton de l'accueil qui relit les sondes des clims tout de suite, avec une roue tant que la
/// lecture dure et un mot quand elle est finie.
class DashboardRefreshButton extends StatefulWidget {
  const DashboardRefreshButton({
    super.key,
    required this.onRefresh,
    this.buttonKey = const Key('dash-refresh'),
  });

  final Future<void> Function() onRefresh;

  /// Clé du bouton, pour le retrouver dans les tests.
  final Key buttonKey;

  @override
  State<DashboardRefreshButton> createState() => _DashboardRefreshButtonState();
}

class _DashboardRefreshButtonState extends State<DashboardRefreshButton> {
  var _busy = false;

  Future<void> _run() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
    vMessenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(vTexts.dashRefreshDone)));
  }

  @override
  Widget build(BuildContext pContext) => IconButton(
    key: widget.buttonKey,
    tooltip: AppLocalizations.of(pContext).dashRefresh,
    onPressed: _busy ? null : _run,
    icon: _busy
        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.refresh),
  );
}
