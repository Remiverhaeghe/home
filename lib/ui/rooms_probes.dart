import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../logic/clim_offset.dart';
import '../logic/probes.dart';
import '../logic/room_spots.dart';
import '../state/house_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/probe_store.dart';
import 'probes_section.dart';
import 'rooms_clim_offsets.dart';
import 'rooms_spots_section.dart';

/// Sondes du poêle et des clims dans l'écran des pièces : écarts par pièce, puis liste des sondes
/// à ranger. Lit le journal des sondes une fois à l'ouverture.
class RoomsProbes extends StatefulWidget {
  const RoomsProbes({
    super.key,
    required this.store,
    required this.names,
    required this.sensors,
    required this.house,
    this.clock = DateTime.now,
    this.saveFile,
  });

  final ProbeStore store;
  final Map<String, String> names;
  final SensorsController sensors;
  final HouseController house;
  final DateTime Function() clock;
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  @override
  State<RoomsProbes> createState() => _RoomsProbesState();
}

class _RoomsProbesState extends State<RoomsProbes> {
  late final Future<ProbeLog> _log = widget.store.load();

  @override
  Widget build(BuildContext pContext) => FutureBuilder<ProbeLog>(
    future: _log,
    builder: (pContext, pSnapshot) {
      final vLog = pSnapshot.data ?? const ProbeLog();

      return ListenableBuilder(
        listenable: Listenable.merge([widget.house, widget.sensors]),
        builder: (pContext, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoomsSpotsSection(
              rooms: roomSpots(
                pSensors: widget.sensors.sensors,
                pProbes: vLog,
                pProbeNames: widget.names,
                pHouse: widget.house.house,
                pNow: widget.clock(),
              ),
              stratifications: stratifications(
                pSensors: widget.sensors.sensors,
                pProbes: vLog,
                pProbeNames: widget.names,
                pHouse: widget.house.house,
                pNow: widget.clock(),
              ),
            ),
            RoomsClimOffsets(
              offsets: climOffsets(
                pSensors: widget.sensors.sensors,
                pProbes: vLog,
                pProbeNames: widget.names,
                pHouse: widget.house.house,
                pNow: widget.clock(),
              ),
            ),
            ProbesSection(
              names: widget.names,
              log: vLog,
              house: widget.house.house,
              sensors: widget.sensors.sensors,
              onPlace: widget.house.setPlace,
              saveFile: widget.saveFile,
            ),
          ],
        ),
      );
    },
  );
}
