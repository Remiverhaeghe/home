import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/bluetooth_lock.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 20);

  test('sans marque, personne ne tient le Bluetooth', () {
    expect(bluetoothLockHeld(null, vNow), isFalse);
  });

  test('une marque récente est tenue, une marque ancienne est oubliée', () {
    expect(bluetoothLockHeld(vNow.subtract(const Duration(seconds: 30)), vNow), isTrue);
    expect(bluetoothLockHeld(vNow.subtract(const Duration(minutes: 2)), vNow), isFalse);
  });

  test('une marque dans le futur n\'est pas crue', () {
    expect(bluetoothLockHeld(vNow.add(const Duration(minutes: 5)), vNow), isFalse);
  });

  test('la marque d\'un tour vaut quatre minutes', () {
    final vMark = DateTime(2026, 12, 15, 23);

    expect(roundLockHeld(null, vMark), isFalse);
    expect(roundLockHeld(vMark, vMark), isTrue);
    expect(roundLockHeld(vMark, vMark.add(const Duration(minutes: 3, seconds: 59))), isTrue);
    expect(roundLockHeld(vMark, vMark.add(const Duration(minutes: 4))), isFalse);
    expect(roundLockHeld(vMark, vMark.subtract(const Duration(seconds: 1))), isFalse);
  });
}
