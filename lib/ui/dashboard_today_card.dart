import 'package:flutter/material.dart';

import '../logic/house.dart';
import '../logic/reading.dart';
import '../state/weather_controller.dart';
import 'dashboard_outside_card.dart';
import 'dashboard_saint_card.dart';
import 'dashboard_sun_card.dart';

/// « Aujourd'hui » : la date et le saint du jour, la météo dehors, le lever et le coucher du soleil
/// dans une seule carte, au lieu de trois cartes éloignées.
class DashboardTodayCard extends StatelessWidget {
  const DashboardTodayCard({
    super.key,
    required this.weather,
    required this.sensors,
    required this.house,
    required this.clock,
  });

  final WeatherController? weather;
  final List<Sensor> sensors;
  final House house;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext pContext) => Card(
    key: const Key('dash-today'),
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardSaintCard(day: clock(), bare: true),
          const Divider(height: 24),
          DashboardOutsideCard(
            weather: weather,
            sensors: sensors,
            house: house,
            now: clock(),
            bare: true,
          ),
          const Divider(height: 24),
          DashboardSunCard(
            location: house.location,
            clock: clock,
            conditions: weather?.conditions,
            bare: true,
          ),
        ],
      ),
    ),
  );
}
