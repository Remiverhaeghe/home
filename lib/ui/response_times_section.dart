import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/response_times.dart';
import 'dashboard_title.dart';
import 'expandable_text.dart';

/// Temps de réponse des clims, du poêle et des relais sur les dernières 24 heures : une carte par
/// adresse (masquée), la plus fragile en premier.
class ResponseTimesSection extends StatelessWidget {
  const ResponseTimesSection({super.key, required this.samples, required this.now});

  final Future<List<ResponseSample>> samples;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<List<ResponseSample>>(
      future: samples,
      builder: (pContext, pSnapshot) {
        final vList = summarizeResponses(pSnapshot.data ?? const [], now);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: DashboardTitle(icon: Icons.speed, text: vTexts.responseTitle),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: ExpandableText(vTexts.responseHint),
            ),
            if (vList.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(vTexts.responseEmpty),
              )
            else
              for (final vDevice in vList)
                Card(
                  child: ListTile(
                    key: Key('response-${vDevice.host}'),
                    leading: Icon(_icon(vDevice.quality)),
                    title: Text('${vDevice.host} · ${_quality(vTexts, vDevice.quality)}'),
                    subtitle: Text(_lines(vTexts, vDevice).join('\n')),
                    isThreeLine: vDevice.failures > 0,
                  ),
                ),
          ],
        );
      },
    );
  }

  IconData _icon(ResponseQuality pQuality) => switch (pQuality) {
    ResponseQuality.good => Icons.wifi,
    ResponseQuality.slow => Icons.network_wifi_2_bar,
    ResponseQuality.poor => Icons.wifi_off,
  };

  String _quality(AppLocalizations pTexts, ResponseQuality pQuality) => switch (pQuality) {
    ResponseQuality.good => pTexts.responseGood,
    ResponseQuality.slow => pTexts.responseSlow,
    ResponseQuality.poor => pTexts.responsePoor,
  };

  List<String> _lines(AppLocalizations pTexts, DeviceResponse pDevice) => [
    if (pDevice.medianMs == null)
      pTexts.responseNone(pDevice.total)
    else
      pTexts.responseLine(pDevice.total, pDevice.medianMs!, pDevice.worstMs!),
    if (pDevice.failures > 0) pTexts.responseFailed(pDevice.failures, pDevice.total),
  ];
}
