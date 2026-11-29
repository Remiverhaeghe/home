import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_mode.dart';
import 'package:home/logic/room_reference.dart';

void main() {
  final vNow = DateTime(2026, 12, 1, 12);
  TimedTemp at(int pMinutesAgo, double pTemp) =>
      (at: vNow.subtract(Duration(minutes: pMinutesAgo)), temp: pTemp);

  test('le capteur récent passe avant la clim et le poêle', () {
    final vRef = roomReference(
      pNow: vNow,
      pSensor: [at(3, 20)],
      pAc: [at(1, 21)],
      pStove: [at(1, 22)],
    );

    expect(vRef?.source, ReferenceSource.sensor);
    expect(vRef?.temp, 20);
  });

  test('un capteur muet laisse la place à la clim, puis au poêle', () {
    expect(
      roomReference(pNow: vNow, pSensor: [at(40, 20)], pAc: [at(2, 21)])?.source,
      ReferenceSource.ac,
    );
    expect(
      roomReference(pNow: vNow, pSensor: [at(40, 20)], pStove: [at(2, 22)])?.source,
      ReferenceSource.stove,
    );
  });

  test('dans une même source, le relevé le plus récent gagne', () {
    final vRef = roomReference(pNow: vNow, pAc: [at(10, 19), at(2, 21), at(6, 20)]);

    expect(vRef?.temp, 21);
  });

  test('sans source assez récente, ou avec un relevé du futur, pas de référence', () {
    expect(roomReference(pNow: vNow, pSensor: [at(40, 20)], pAc: [at(30, 21)]), isNull);
    expect(roomReference(pNow: vNow, pAc: [at(-5, 21)]), isNull);
    expect(roomReference(pNow: vNow), isNull);
  });

  test('le mode lu dans un fichier retombe sur normal quand il est inconnu', () {
    expect(HomeMode.parse('relay'), HomeMode.relay);
    expect(HomeMode.parse(' relay\n'), HomeMode.relay);
    expect(HomeMode.parse('nas'), HomeMode.normal);
    expect(HomeMode.parse(null), HomeMode.normal);
  });
}
