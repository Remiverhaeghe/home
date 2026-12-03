/// Ce qui peut changer dans les réglages de la maison, pour le journal des réglages.
enum SettingKind { rooms, rules, vacation, calendar, stoveColdBelow, humidityAlertAt, offPeak }

/// Sujet des lignes du journal des réglages.
const settingsTopic = 'reglage';

/// Taille maximale du journal des réglages, en lignes.
const maxSettingsLines = 300;

/// Le réglage nommé dans une ligne du journal ; null pour un nom inconnu (journal d'une autre
/// version).
SettingKind? settingKindNamed(String pName) =>
    SettingKind.values.where((pKind) => pKind.name == pName).firstOrNull;
