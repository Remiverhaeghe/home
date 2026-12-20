import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../state/house_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'place_list_scope.dart';
import 'room_name_field.dart';
import '../state/weather_controller.dart';
import 'expandable_text.dart';

/// Nom d'un niveau, pour les listes et les titres de groupe.
String floorName(AppLocalizations pTexts, int pFloor) => switch (pFloor) {
  -1 => pTexts.floorBasement,
  0 => pTexts.floorGround,
  1 => pTexts.floorFirst,
  2 => pTexts.floorSecond,
  _ => pTexts.floorAttic,
};

/// La maison : son lieu, saisi à la main (nom et coordonnées), pour les analyses météo à venir.
class HouseScreen extends StatefulWidget {
  const HouseScreen({super.key, required this.controller, this.weather});

  final HouseController controller;

  /// Météo extérieure ; sans lui, la section n'apparaît pas.
  final WeatherController? weather;

  @override
  State<HouseScreen> createState() => _HouseScreenState();
}

class _HouseScreenState extends State<HouseScreen> {
  late final _label = TextEditingController(text: widget.controller.house.location?.label ?? '');
  late final _latitude = TextEditingController(
    text: _number(widget.controller.house.location?.latitude),
  );
  late final _longitude = TextEditingController(
    text: _number(widget.controller.house.location?.longitude),
  );

  static String _number(double? pValue) => pValue == null ? '' : '$pValue'.replaceAll('.', ',');

  static double? _parse(String pText) => double.tryParse(pText.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _label.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vProblem = await widget.controller.setLocation(
      _label.text,
      _parse(_latitude.text),
      _parse(_longitude.text),
    );
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(switch (vProblem) {
          null => vTexts.houseSaved,
          LocationProblem.emptyLabel => vTexts.houseProblemLabel,
          LocationProblem.badCoordinates => vTexts.houseProblemCoordinates,
        }),
      ),
    );
  }

  Future<void> _clear() async {
    await widget.controller.clearLocation();
    _label.clear();
    _latitude.clear();
    _longitude.clear();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.houseTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ExpandableText(vTexts.houseHelp),
          const SizedBox(height: 16),
          TextField(
            controller: _label,
            decoration: InputDecoration(labelText: vTexts.houseLabel),
          ),
          TextField(
            controller: _latitude,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(labelText: vTexts.houseLatitude),
          ),
          TextField(
            controller: _longitude,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(labelText: vTexts.houseLongitude),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton(onPressed: _save, child: ActionLabel(Icons.check, vTexts.save)),
              const SizedBox(width: 12),
              TextButton(
                onPressed: _clear,
                child: ActionLabel(Icons.delete_outline, vTexts.houseClear),
              ),
            ],
          ),
          if (widget.weather != null)
            _WeatherSection(house: widget.controller, weather: widget.weather!),
        ],
      ),
    );
  }
}

/// Météo extérieure : accès à Internet autorisé ou non, récupération et export CSV.
class _WeatherSection extends StatelessWidget {
  const _WeatherSection({required this.house, required this.weather});

  final HouseController house;
  final WeatherController weather;

  Future<void> _refresh(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vResult = await weather.refresh(house.house.location, pForce: true);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(switch (vResult) {
          WeatherResult.done => vTexts.weatherDone,
          WeatherResult.disabled => vTexts.weatherDisabled,
          WeatherResult.noLocation => vTexts.weatherNoLocation,
          WeatherResult.failed => vTexts.weatherFailed,
        }),
      ),
    );
  }

  Future<void> _copy(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    await Clipboard.setData(ClipboardData(text: weather.csv));
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.weatherCopied)));
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: weather,
      builder: (pContext, _) {
        final vReadings = weather.readings;
        final vLast = vReadings.isEmpty ? null : vReadings.last.at;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            DashboardTitle(icon: Icons.cloud_outlined, text: vTexts.weatherTitle),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.weatherSwitch),
              subtitle: Text(vTexts.weatherSwitchHelp),
              value: weather.enabled,
              onChanged: (pOn) => weather.setEnabled(pEnabled: pOn),
            ),
            if (weather.enabled) ...[
              Text(
                vLast == null
                    ? vTexts.weatherNone
                    : vTexts.weatherStored(
                        vReadings.length,
                        DateFormat.MMMd(
                          Localizations.localeOf(pContext).toString(),
                        ).add_Hm().format(vLast),
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton(
                    onPressed: () => _refresh(pContext),
                    child: ActionLabel(Icons.refresh, vTexts.weatherRefresh),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: vReadings.isEmpty ? null : () => _copy(pContext),
                    child: ActionLabel(Icons.copy, vTexts.weatherCopy),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

String spotName(AppLocalizations pTexts, SensorSpot pSpot) => switch (pSpot) {
  SensorSpot.floor => pTexts.spotFloor,
  SensorSpot.body => pTexts.spotBody,
  SensorSpot.high => pTexts.spotHigh,
  SensorSpot.heat => pTexts.spotHeat,
};

/// Emplacement d'un capteur : pièce, niveau ou dehors.
Future<SensorPlace?> editPlace(BuildContext pContext, SensorPlace pCurrent) async {
  final vList = PlaceListScope.maybeOf(pContext);
  final vPlace = await showDialog<SensorPlace>(
    context: pContext,
    builder: (_) => _PlaceDialog(current: pCurrent, suggestions: vList?.list.names ?? const []),
  );
  // Un nom saisi à la main rejoint la liste, pour être proposé la fois suivante
  if (vPlace != null && !vPlace.outdoor) {
    await vList?.ensure(vList.list.canonical(vPlace.room));
  }

  return vPlace == null || vList == null
      ? vPlace
      : SensorPlace(
          room: vList.list.canonical(vPlace.room),
          floor: vPlace.floor,
          outdoor: vPlace.outdoor,
          ceiling: vPlace.ceiling,
          area: vPlace.area,
          spot: vPlace.spot,
          offset: vPlace.offset,
          frostAt: vPlace.frostAt,
          humidityAt: vPlace.humidityAt,
        );
}

class _PlaceDialog extends StatefulWidget {
  const _PlaceDialog({required this.current, required this.suggestions});

  final SensorPlace current;
  final List<String> suggestions;

  @override
  State<_PlaceDialog> createState() => _PlaceDialogState();
}

class _PlaceDialogState extends State<_PlaceDialog> {
  late final _room = TextEditingController(text: widget.current.room);
  late final _ceiling = TextEditingController(
    text: widget.current.ceiling == null ? '' : '${widget.current.ceiling}'.replaceAll('.', ','),
  );
  late final _area = TextEditingController(
    text: widget.current.area == null ? '' : '${widget.current.area}'.replaceAll('.', ','),
  );
  late int? _floor = widget.current.floor;
  late bool _outdoor = widget.current.outdoor;
  late SensorSpot? _spot = widget.current.spot;
  late final _frostAt = TextEditingController(
    text: widget.current.frostAt == null ? '' : '${widget.current.frostAt}'.replaceAll('.', ','),
  );
  late final _humidityAt = TextEditingController(
    text: widget.current.humidityAt == null
        ? ''
        : '${widget.current.humidityAt}'.replaceAll('.', ','),
  );
  late final _offset = TextEditingController(
    text: widget.current.offset == null ? '' : '${widget.current.offset}'.replaceAll('.', ','),
  );

  @override
  void dispose() {
    _room.dispose();
    _ceiling.dispose();
    _area.dispose();
    _offset.dispose();
    _frostAt.dispose();
    _humidityAt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.placeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoomNameField(
              controller: _room,
              suggestions: widget.suggestions,
              label: vTexts.placeRoom,
            ),
            if (!_outdoor)
              TextField(
                key: const Key('place-ceiling'),
                controller: _ceiling,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: vTexts.placeCeiling,
                  helperText: vTexts.placeCeilingHelp,
                  helperMaxLines: 3,
                ),
              ),
            if (!_outdoor)
              TextField(
                key: const Key('place-area'),
                controller: _area,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: vTexts.placeArea),
              ),
            if (!_outdoor)
              ListenableBuilder(
                listenable: Listenable.merge([_ceiling, _area]),
                builder: (pContext, _) {
                  final vVolume = SensorPlace(
                    ceiling: parseCeiling(_ceiling.text),
                    area: parseArea(_area.text),
                  ).volume;
                  if (vVolume == null) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      vTexts.placeVolume(
                        vVolume.round(),
                        (airEnergyKwh(vVolume, 1) * 1000).round(),
                      ),
                      key: const Key('place-volume'),
                    ),
                  );
                },
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.placeOutdoor),
              value: _outdoor,
              onChanged: (pValue) => setState(() => _outdoor = pValue),
            ),
            if (!_outdoor)
              DropdownButton<int?>(
                isExpanded: true,
                value: _floor,
                hint: Text(vTexts.placeFloor),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(vTexts.placeFloorNone)),
                  for (final vLevel in floorLevels)
                    DropdownMenuItem<int?>(value: vLevel, child: Text(floorName(vTexts, vLevel))),
                ],
                onChanged: (pValue) => setState(() => _floor = pValue),
              ),
            if (!_outdoor)
              DropdownButton<SensorSpot?>(
                key: const Key('place-spot'),
                isExpanded: true,
                value: _spot,
                hint: Text(vTexts.placeSpot),
                items: [
                  DropdownMenuItem<SensorSpot?>(value: null, child: Text(vTexts.placeSpotNone)),
                  for (final vSpot in SensorSpot.values)
                    DropdownMenuItem<SensorSpot?>(
                      value: vSpot,
                      child: Text(spotName(vTexts, vSpot)),
                    ),
                ],
                onChanged: (pValue) => setState(() => _spot = pValue),
              ),
            if (!_outdoor)
              TextField(
                key: const Key('place-offset'),
                controller: _offset,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                decoration: InputDecoration(
                  labelText: vTexts.placeOffset,
                  helperText: vTexts.placeOffsetHelp,
                  helperMaxLines: 3,
                ),
              ),
            if (!_outdoor) ...[
              TextField(
                key: const Key('place-frost'),
                controller: _frostAt,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: vTexts.placeFrost),
              ),
              TextField(
                key: const Key('place-humidity'),
                controller: _humidityAt,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: vTexts.placeHumidity,
                  helperText: vTexts.placeLimitsHelp,
                  helperMaxLines: 3,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            pContext,
            SensorPlace(
              room: _room.text,
              floor: _floor,
              outdoor: _outdoor,
              ceiling: _outdoor ? null : parseCeiling(_ceiling.text),
              area: _outdoor ? null : parseArea(_area.text),
              spot: _outdoor ? null : _spot,
              offset: _outdoor ? null : parseOffset(_offset.text),
              frostAt: _outdoor ? null : parseFrostAt(_frostAt.text),
              humidityAt: _outdoor ? null : parseHumidityAt(_humidityAt.text),
            ),
          ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
