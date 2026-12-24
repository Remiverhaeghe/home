import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/probes.dart';
import '../logic/reading.dart';
import 'house_screen.dart' show editPlace, spotName;
import 'level_style.dart';
import 'dashboard_title.dart';
import 'probe_detail_screen.dart';
import 'units_scope.dart';

/// Les sondes du poêle et des clims : dernière température lue et emplacement (pièce et position),
/// modifiable d'un toucher.
class ProbesSection extends StatelessWidget {
  const ProbesSection({
    super.key,
    required this.names,
    required this.log,
    required this.house,
    required this.onPlace,
    this.sensors = const [],
    this.saveFile,
    this.clock = DateTime.now,
  });

  /// Nom affiché de chaque sonde, par identifiant.
  final Map<String, String> names;
  final ProbeLog log;
  final House house;
  final Future<void> Function(String pId, SensorPlace pPlace) onPlace;

  /// Capteurs de la maison : l'un d'eux, dans la même pièce, sert de comparaison sur la fiche.
  final List<Sensor> sensors;
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  /// Heure du moment, pour la fraîcheur des relevés ; fixée dans les tests.
  final DateTime Function() clock;

  /// Rond de fraîcheur : vert, orange après 3 h sans relevé, rouge après 12 h ; rien sans relevé.
  Widget _freshnessLight(
    BuildContext pContext,
    AppLocalizations pTexts,
    String pId,
    ProbeFreshness pFreshness,
  ) {
    if (pFreshness == ProbeFreshness.none) {
      return const SizedBox.shrink();
    }
    final (vLevel, vLabel) = switch (pFreshness) {
      ProbeFreshness.fresh => (StateLevel.ok, pTexts.probeFresh),
      ProbeFreshness.stale => (StateLevel.watch, pTexts.probeStale),
      _ => (StateLevel.alert, pTexts.probeSilent),
    };

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: vLabel,
        child: Semantics(
          label: vLabel,
          child: Container(
            key: Key('probe-light-$pId'),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: levelStyle(pContext, vLevel).color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }

  Sensor? _roomSensor(SensorPlace pPlace) {
    if (pPlace.room.trim().isEmpty) {
      return null;
    }
    for (final vSensor in sensors) {
      if (house.placeOf(vSensor.name).room.trim() == pPlace.room.trim() &&
          vSensor.readings.isNotEmpty) {
        return vSensor;
      }
    }

    return null;
  }

  Future<void> _edit(BuildContext pContext, String pId, SensorPlace pPlace) async {
    final vNew = await editPlace(pContext, pPlace);
    if (vNew != null) {
      await onPlace(pId, vNew);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    if (names.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        key: const Key('probes-tile'),
        tilePadding: EdgeInsets.zero,
        title: DashboardTitle(
          icon: Icons.sensors,
          text: vTexts.probesTitle,
          hint: vTexts.probesHint,
          hintKey: const Key('probes-hint'),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final vEntry in names.entries)
            Builder(
              builder: (pContext) {
                final vPlace = house.placeOf(vEntry.key);
                final vLast = log.lastOf(vEntry.key);

                return ListTile(
                  key: Key('probe-${vEntry.key}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(vEntry.value),
                  subtitle: Text(
                    [
                      vPlace.room.isEmpty ? vTexts.probesNoRoom : vPlace.room,
                      if (vPlace.spot != null) spotName(vTexts, vPlace.spot!),
                    ].join(' · '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _freshnessLight(pContext, vTexts, vEntry.key, probeFreshness(vLast, clock())),
                      Text(vLast == null ? '–' : vUnits.temp(vLast.temp)),
                    ],
                  ),
                  onTap: () {
                    final vRoomSensor = _roomSensor(vPlace);
                    Navigator.of(pContext).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProbeDetailScreen(
                          name: vEntry.value,
                          readings: log.of(vEntry.key),
                          overlay: [
                            for (final vR in vRoomSensor?.readings ?? const <Reading>[])
                              (
                                at: vR.at,
                                temp: vR.temp + (house.placeOf(vRoomSensor!.name).offset ?? 0),
                              ),
                          ],
                          overlayName: vRoomSensor?.title,
                          saveFile: saveFile,
                          onEditPlace: () => _edit(pContext, vEntry.key, vPlace),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}
