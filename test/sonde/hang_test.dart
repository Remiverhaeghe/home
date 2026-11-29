import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('écriture réelle hors runAsync', (pTester) async {
    final vFile = File('${Directory.systemTemp.path}/sonde_hang.txt');
    await vFile.writeAsString('x');
  });
}
