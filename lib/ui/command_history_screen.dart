import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/command_history.dart';
import '../logic/units_text.dart';
import '../state/command_log.dart';
import 'command_clear_dialog.dart';
import 'screen_frame.dart';
import 'units_scope.dart';

/// Historique des commandes envoyées aux clims, au poêle et aux relais : quoi, quand, et si c'est
/// un geste dans l'appli ou le plan de chauffe. Le plus récent en haut.
class CommandHistoryScreen extends StatefulWidget {
  const CommandHistoryScreen({
    super.key,
    this.embedded = false,
    required this.log,
    this.names = const {},
  });

  final CommandLog log;

  /// Adresses masquées (`192.168.x.20`) et le nom que l'écran leur donne.
  final Map<String, String> names;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  @override
  State<CommandHistoryScreen> createState() => _CommandHistoryScreenState();
}

class _CommandHistoryScreenState extends State<CommandHistoryScreen> {
  CommandKind? _kind;

  @override
  void initState() {
    super.initState();
    // Le service d'arrière-plan a pu ajouter des commandes appli fermée
    widget.log.load();
  }

  String _named(String pText) {
    var rText = pText;
    for (final vEntry in widget.names.entries) {
      rText = rText.replaceAll(vEntry.key, vEntry.value);
    }

    return rText;
  }

  String _kindName(AppLocalizations pTexts, CommandKind pKind) => switch (pKind) {
    CommandKind.ac => pTexts.commandKindAc,
    CommandKind.stove => pTexts.commandKindStove,
    CommandKind.relay => pTexts.commandKindRelay,
  };

  IconData _icon(CommandKind pKind) => switch (pKind) {
    CommandKind.ac => Icons.ac_unit,
    CommandKind.stove => Icons.local_fire_department_outlined,
    CommandKind.relay => Icons.garage_outlined,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vDate = DateFormat.yMMMd(vLocale).add_Hm();

    return screenFrame(
      embedded: widget.embedded,
      appBar: AppBar(
        title: Text(vTexts.commandsTitle),
        actions: [
          IconButton(
            key: const Key('commands-clear'),
            tooltip: vTexts.commandsClear,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (await confirmCommandClear(pContext)) {
                await widget.log.clear();
              }
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.log,
        builder: (pContext, _) {
          final vAll = widget.log.history;
          if (vAll.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(vTexts.commandsEmpty, key: const Key('commands-empty'))),
            );
          }
          final vShown = commandsOfKind(vAll, _kind);

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final vKind in CommandKind.values)
                      FilterChip(
                        key: Key('command-kind-${vKind.name}'),
                        label: Text(_kindName(vTexts, vKind)),
                        selected: _kind == vKind,
                        onSelected: (pOn) => setState(() => _kind = pOn ? vKind : null),
                      ),
                  ],
                ),
              ),
              if (vShown.isEmpty)
                Padding(padding: const EdgeInsets.all(16), child: Text(vTexts.commandsNone)),
              for (final vEntry in vShown)
                ListTile(
                  dense: true,
                  leading: Icon(_icon(vEntry.kind)),
                  title: Text(localizeTemperatures(_named(vEntry.text), UnitsScope.of(pContext))),
                  subtitle: Text(switch (vEntry.source) {
                    CommandSource.plan =>
                      '${vDate.format(vEntry.at)} · ${vTexts.commandSourcePlan}',
                    CommandSource.external =>
                      '${vDate.format(vEntry.at)} · ${vTexts.commandSourceExternal}',
                    CommandSource.manual => vDate.format(vEntry.at),
                  }),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  vTexts.commandsHint(commandHistoryMax),
                  style: Theme.of(pContext).textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
