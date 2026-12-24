import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/place_sorting.dart';
import '../state/house_controller.dart';
import '../state/place_list_controller.dart';
import '../state/sensors_controller.dart';
import 'house_screen.dart';
import 'units_scope.dart';

/// Range les capteurs sans pièce un par un : on touche la pièce (et le niveau si on veut), l'écran
/// passe au suivant. Rien à saisir, rien à lire de plus que le nom et la mesure du moment.
class PlaceAssistantScreen extends StatefulWidget {
  const PlaceAssistantScreen({
    super.key,
    required this.sensors,
    required this.house,
    required this.places,
  });

  final SensorsController sensors;
  final HouseController house;
  final PlaceListController places;

  @override
  State<PlaceAssistantScreen> createState() => _PlaceAssistantScreenState();
}

class _PlaceAssistantScreenState extends State<PlaceAssistantScreen> {
  late final List<String> _queue = sensorsToSort(
    widget.sensors.sensors.map((pSensor) => pSensor.name),
    widget.house.house,
  );
  var _index = 0;
  int? _floor;

  void _next() => setState(() {
    _index++;
    _floor = null;
  });

  Future<void> _put(String pName, SensorPlace pPlace) async {
    await widget.house.setPlace(pName, pPlace);
    if (mounted) {
      _next();
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vDone = _index >= _queue.length;
    final vName = vDone ? null : _queue[_index];
    final vSensor = vName == null
        ? null
        : widget.sensors.sensors.where((pSensor) => pSensor.name == vName).firstOrNull;
    final vLast = vSensor?.last;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.placeAssistantTitle)),
      body: vDone || vName == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_outline, size: 64, key: Key('assistant-done')),
                  const SizedBox(height: 12),
                  Text(vTexts.placeAssistantDone, style: vTheme.textTheme.titleMedium),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                LinearProgressIndicator(
                  key: const Key('assistant-progress'),
                  value: _index / _queue.length,
                ),
                const SizedBox(height: 4),
                Text(vTexts.placeAssistantProgress(_index + 1, _queue.length)),
                const SizedBox(height: 24),
                Text(
                  vSensor?.title ?? vName,
                  key: const Key('assistant-name'),
                  style: vTheme.textTheme.headlineSmall,
                ),
                if (vLast != null)
                  Text(
                    '${vUnits.temp(vLast.temp)} · ${vLast.humidity.round()} %',
                    key: const Key('assistant-reading'),
                    style: vTheme.textTheme.titleMedium,
                  ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final vLevel in floorLevels)
                      ChoiceChip(
                        key: Key('assistant-floor-$vLevel'),
                        label: Text(floorName(vTexts, vLevel)),
                        selected: _floor == vLevel,
                        onSelected: (pOn) => setState(() => _floor = pOn ? vLevel : null),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                ListenableBuilder(
                  listenable: widget.places,
                  builder: (pContext, _) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final vRoom in widget.places.list.names)
                        ActionChip(
                          key: Key('assistant-room-$vRoom'),
                          label: Text(vRoom),
                          onPressed: () => _put(
                            vName,
                            placedIn(widget.house.house.placeOf(vName), vRoom, pFloor: _floor),
                          ),
                        ),
                      ActionChip(
                        key: const Key('assistant-outdoor'),
                        avatar: const Icon(Icons.park_outlined, size: 18),
                        label: Text(vTexts.placeOutdoor),
                        onPressed: () =>
                            _put(vName, placedOutdoors(widget.house.house.placeOf(vName))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TextButton(
                  key: const Key('assistant-skip'),
                  onPressed: _next,
                  child: Text(vTexts.placeAssistantSkip),
                ),
              ],
            ),
    );
  }
}
