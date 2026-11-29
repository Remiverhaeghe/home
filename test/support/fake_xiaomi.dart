import 'package:home/ble/xiaomi_link.dart';
import 'package:home/logic/xiaomi_atc.dart';

/// Liaison Xiaomi de test : les mesures annoncées sont données d'avance.
class FakeXiaomiLink implements XiaomiLink {
  FakeXiaomiLink(this.readings, {this.fails = false});

  final List<AtcReading> readings;
  final bool fails;

  @override
  Stream<AtcReading> listen(Duration pListen) async* {
    if (fails) {
      throw StateError('Bluetooth coupé');
    }
    yield* Stream.fromIterable(readings);
  }
}
