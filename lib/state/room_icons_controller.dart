import 'package:flutter/foundation.dart';

import '../logic/room_icons.dart';
import '../storage/label_store.dart';

/// Icônes choisies pour les pièces, par nom de pièce (sans tenir compte de la casse). Une pièce sans
/// choix prend l'icône que son nom évoque.
class RoomIconsController extends ChangeNotifier {
  RoomIconsController([LabelStore? pStore]) : _store = pStore ?? MemoryLabelStore();

  final LabelStore _store;
  Map<String, String> _chosen = {};

  String _key(String pRoom) => pRoom.trim().toLowerCase();

  Future<void> load() async {
    _chosen = await _store.load();
    notifyListeners();
  }

  /// Icône de la pièce : le choix, sinon celle que son nom évoque.
  RoomIconKey iconOf(String pRoom) =>
      roomIconKeyOf(_chosen[_key(pRoom)]) ?? guessRoomIcon(pRoom);

  /// Le choix de l'utilisateur, null quand la pièce prend l'icône devinée.
  RoomIconKey? chosenOf(String pRoom) => roomIconKeyOf(_chosen[_key(pRoom)]);

  /// Choisit l'icône d'une pièce ; null revient à l'icône devinée.
  Future<void> choose(String pRoom, RoomIconKey? pIcon) async {
    final vNext = {..._chosen};
    if (pIcon == null) {
      vNext.remove(_key(pRoom));
    } else {
      vNext[_key(pRoom)] = pIcon.name;
    }
    _chosen = vNext;
    notifyListeners();
    await _store.save(_chosen);
  }
}
