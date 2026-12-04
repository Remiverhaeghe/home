import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta_account.dart';
import '../state/onecta_controller.dart';
import 'onecta_clim_tile.dart';
import 'onecta_credentials_dialog.dart';

/// Compte Daikin Onecta : saisie des identifiants, connexion dans le navigateur, puis les
/// climatisations du compte.
class OnectaScreen extends StatefulWidget {
  const OnectaScreen({super.key, required this.controller, this.openBrowser});

  final OnectaController controller;

  /// Ouvre une adresse dans le navigateur ; remplacé dans les tests.
  final Future<bool> Function(Uri pUri)? openBrowser;

  @override
  State<OnectaScreen> createState() => _OnectaScreenState();
}

class _OnectaScreenState extends State<OnectaScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshClims();
  }

  Future<void> _edit() async {
    final vResult = await askOnectaCredentials(context, pId: widget.controller.clientId ?? '');
    if (vResult != null) {
      await widget.controller.saveCredentials(vResult.id, vResult.secret);
    }
  }

  Future<void> _connect() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vUri = await widget.controller.beginLogin();
    if (vUri == null) {
      return;
    }
    final vOpened =
        await (widget.openBrowser ??
            (pUri) => launchUrl(pUri, mode: LaunchMode.externalApplication))(vUri);
    if (!vOpened) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.onectaOpenFailed)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vController = widget.controller;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.onectaOpen)),
      body: ListenableBuilder(
        listenable: vController,
        builder: (pContext, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(vTexts.onectaIntro),
            const SizedBox(height: 12),
            ListTile(
              key: const Key('onecta-credentials'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.key),
              title: Text(vTexts.onectaCredentialsEdit),
              subtitle: vController.clientId == null ? null : Text(vController.clientId!),
              onTap: _edit,
            ),
            if (vController.hasCredentials)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(vController.connected ? Icons.cloud_done : Icons.cloud_off),
                title: Text(
                  vController.connected ? vTexts.onectaConnected : vTexts.onectaNotConnected,
                ),
                subtitle: vController.waitingForLogin && !vController.connected
                    ? Text(vTexts.onectaWaiting)
                    : null,
              ),
            if (vController.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  vController.error!,
                  key: const Key('onecta-error'),
                  style: TextStyle(color: Theme.of(pContext).colorScheme.error),
                ),
              ),
            if (vController.hasCredentials && !vController.connected)
              FilledButton(
                key: const Key('onecta-connect'),
                onPressed: _connect,
                child: Text(vTexts.onectaConnect),
              ),
            if (vController.connected) ...[
              if (vController.busy) const LinearProgressIndicator(),
              if (vController.clims.isEmpty && !vController.busy)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(vTexts.onectaNoClims),
                ),
              for (final vClim in vController.clims)
                OnectaClimTile(clim: vClim, controller: vController),
              Text(vTexts.onectaUsed(vController.usedToday, OnectaBudget.limit)),
              if (vController.lastPoll != null)
                Text(
                  vTexts.onectaLastPoll(
                    MaterialLocalizations.of(pContext).formatTimeOfDay(
                      TimeOfDay.fromDateTime(vController.lastPoll!.toLocal()),
                      alwaysUse24HourFormat: true,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(child: Text(vTexts.onectaPollGap)),
                  DropdownButton<int>(
                    key: const Key('onecta-poll-gap'),
                    value: vController.pollMinutes,
                    items: [
                      for (final vMinutes in OnectaData.pollChoices)
                        DropdownMenuItem(
                          value: vMinutes,
                          child: Text(vTexts.onectaPollMinutes(vMinutes)),
                        ),
                    ],
                    onChanged: (pMinutes) =>
                        pMinutes == null ? null : vController.setPollMinutes(pMinutes),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: Text(vTexts.onectaQuickSetting)),
                  IconButton(
                    key: const Key('onecta-quick-less'),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: vController.quickSetpoint - 0.5 >= quickSetpointMin
                        ? () => vController.setQuickSetpoint(vController.quickSetpoint - 0.5)
                        : null,
                  ),
                  Text(
                    vTexts.onectaSetpoint(
                      vController.quickSetpoint == vController.quickSetpoint.roundToDouble()
                          ? vController.quickSetpoint.toStringAsFixed(0)
                          : vController.quickSetpoint.toStringAsFixed(1),
                    ),
                    key: const Key('onecta-quick-value'),
                  ),
                  IconButton(
                    key: const Key('onecta-quick-more'),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: vController.quickSetpoint + 0.5 <= quickSetpointMax
                        ? () => vController.setQuickSetpoint(vController.quickSetpoint + 0.5)
                        : null,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('onecta-refresh'),
                    onPressed: vController.busy
                        ? null
                        : () {
                            if (vController.refreshWait > Duration.zero) {
                              ScaffoldMessenger.of(pContext).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    vTexts.onectaRefreshWait(
                                      vController.refreshWait.inSeconds ~/ 60 + 1,
                                    ),
                                  ),
                                ),
                              );
                            } else {
                              vController.refreshClims(pForce: true);
                            }
                          },
                    child: Text(vTexts.onectaRefresh),
                  ),
                  OutlinedButton(
                    key: const Key('onecta-logout'),
                    onPressed: vController.logout,
                    child: Text(vTexts.onectaLogout),
                  ),
                ],
              ),
            ],
            if (vController.hasCredentials)
              TextButton(
                key: const Key('onecta-forget'),
                onPressed: vController.forget,
                child: Text(vTexts.onectaForget),
              ),
          ],
        ),
      ),
    );
  }
}
