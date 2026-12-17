import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/temp_origin.dart';

void main() {
  final vNow = DateTime(2026, 12, 17, 18, 49);

  test('une mesure est vieille à partir d\'une demi-heure', () {
    expect(isStaleMeasure(DateTime(2026, 12, 17, 18, 20), vNow), isFalse);
    expect(isStaleMeasure(DateTime(2026, 12, 17, 18, 19), vNow), isTrue);
    expect(isStaleMeasure(DateTime(2026, 12, 17, 17, 32), vNow), isTrue);
  });

  test('les sondes se relisent après un quart d\'heure, ou si elles ne l\'ont jamais été', () {
    expect(probesNeedRead(null, vNow), isTrue);
    expect(probesNeedRead(DateTime(2026, 12, 17, 18, 40), vNow), isFalse);
    expect(probesNeedRead(DateTime(2026, 12, 17, 18, 34), vNow), isTrue);
  });
}
