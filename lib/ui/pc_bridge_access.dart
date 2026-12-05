import 'package:flutter/material.dart';

import '../logic/pc_bridge.dart';
import '../storage/pc_bridge_store.dart';
import 'pc_bridge_dialog.dart';

/// Pont prêt à servir : celui du réglage, ou celui que l'on saisit à l'instant. Null si le réglage
/// est refusé ou si l'écran a disparu entre-temps.
Future<PcBridge?> readyPcBridge(BuildContext pContext, PcBridgeStore pStore) async {
  final vBridge = await pStore.load();
  if (vBridge.isValid) {
    return vBridge;
  }
  if (!pContext.mounted) {
    return null;
  }
  final vNew = await askPcBridge(pContext, vBridge);
  if (vNew == null) {
    return null;
  }
  await pStore.save(vNew);

  return vNew;
}
