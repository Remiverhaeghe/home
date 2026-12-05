import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta_account.dart';
import '../state/onecta_controller.dart';
import 'onecta_credentials_dialog.dart';
import 'units_scope.dart';

/// Ouvre les réglages du compte Daikin Onecta dans une feuille de l'écran Climatisations.
Future<void> showOnectaAccount(
  BuildContext pContext,
  OnectaController pController, {
  Future<bool> Function(Uri pUri)? pOpenBrowser,
}) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: OnectaAccountSection(controller: pController, openBrowser: pOpenBrowser),
    ),
  ),
);

/// Compte Daikin Onecta : identifiants, connexion dans le navigateur, état de la relève, consigne
/// du bouton « Allumer à » et déconnexion. Les clims du compte sont sur l'écran Climatisations.
class OnectaAccountSection extends StatelessWidget {
  const OnectaAccountSection({super.key, required this.controller, this.openBrowser});

  final OnectaController controller;

  /// Ouvre une adresse dans le navigateur ; remplacé dans les tests.
  final Future<bool> Function(Uri pUri)? openBrowser;

  Future<void> _edit(BuildContext pContext) async {
    final vResult = await askOnectaCredentials(pContext, pId: controller.clientId ?? '');
    if (vResult != null) {
      await controller.saveCredentials(vResult.id, vResult.secret);
    }
  }

  Future<void> _connect(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vUri = await controller.beginLogin();
    if (vUri == null) {
      return;
    }
    final vOpened =
        await (openBrowser ??
            (pUri) => launchUrl(pUri, mode: LaunchMode.externalApplication))(vUri);
    if (!vOpened) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.onectaOpenFailed)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vController = controller;

    return ListenableBuilder(
      listenable: vController,
      builder: (pContext, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Text(vTexts.onectaOpen, style: Theme.of(pContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(vTexts.onectaIntro),
            const SizedBox(height: 12),
            ListTile(
              key: const Key('onecta-credentials'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.key),
              title: Text(vTexts.onectaCredentialsEdit),
              subtitle: vController.clientId == null ? null : Text(vController.clientId!),
              onTap: () => _edit(pContext),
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
                onPressed: () => _connect(pContext),
                child: Text(vTexts.onectaConnect),
              ),
            if (vController.connected) ...[
              if (vController.busy) const LinearProgressIndicator(),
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
                      UnitsScope.of(pContext).tempCompact(vController.quickSetpoint),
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
    );
  }
}
