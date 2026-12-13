import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_widget.dart';
import '../logic/house.dart';
import '../logic/rooms.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import 'room_icons_scope.dart';

/// Choix des pièces montrées par le widget d'écran d'accueil, au plus [widgetRoomsMax]. Sans
/// choix, Home prend les premières par ordre alphabétique. Le widget se met à jour au prochain tour
/// de relevé.
class WidgetRoomsScreen extends StatefulWidget {
  const WidgetRoomsScreen({
    super.key,
    required this.files,
    required this.sensors,
    required this.house,
  });

  final BackgroundFiles files;
  final SensorsController sensors;
  final House house;

  @override
  State<WidgetRoomsScreen> createState() => _WidgetRoomsScreenState();
}

class _WidgetRoomsScreenState extends State<WidgetRoomsScreen> {
  List<String>? _chosen;

  @override
  void initState() {
    super.initState();
    widget.files.widgetRooms().then((pRooms) {
      if (mounted) {
        setState(() => _chosen = pRooms);
      }
    });
  }

  Future<void> _toggle(String pRoom, {required bool pOn}) async {
    final vNext = [
      for (final vName in _chosen ?? const <String>[])
        if (vName != pRoom) vName,
      if (pOn) pRoom,
    ];
    setState(() => _chosen = vNext);
    await widget.files.setWidgetRooms(vNext);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vChosen = _chosen;
    final vRooms = [
      for (final vRoom in roomStatuses(widget.sensors.sensors, widget.house)) vRoom.room,
    ]..sort((pA, pB) => pA.toLowerCase().compareTo(pB.toLowerCase()));

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.widgetRoomsTitle)),
      body: vChosen == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(vTexts.widgetRoomsHint(widgetRoomsMax)),
                if (vRooms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(vTexts.widgetRoomsEmpty),
                  )
                else
                  for (final vRoom in vRooms)
                    CheckboxListTile(
                      key: Key('widget-room-$vRoom'),
                      secondary: RoomIcon(vRoom),
                      title: Text(vRoom),
                      value: vChosen.contains(vRoom),
                      // Au-delà de la limite, on ne peut que retirer
                      onChanged: (pOn) => (pOn ?? false) && vChosen.length >= widgetRoomsMax
                          ? null
                          : _toggle(vRoom, pOn: pOn ?? false),
                    ),
              ],
            ),
    );
  }
}
