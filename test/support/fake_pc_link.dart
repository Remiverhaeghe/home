import 'package:home/logic/pc_bridge.dart';
import 'package:home/net/pc_link.dart';

/// Dépôt de test : ce qui est parti, et un refus à volonté.
class FakePcLink implements PcLink {
  final sent = <(PcBridge, String, List<int>)>[];
  String? failWith;

  /// Panne imprévue (autre qu'un refus du récepteur) à volonté.
  Exception? crashWith;

  @override
  Future<void> send(
    PcBridge pBridge,
    String pFileName,
    List<int> pBytes, {
    String pApp = 'home',
  }) async {
    if (crashWith != null) {
      throw crashWith!;
    }
    if (failWith != null) {
      throw PcLinkException(failWith!);
    }
    sent.add((pBridge, pFileName, pBytes));
  }
}
