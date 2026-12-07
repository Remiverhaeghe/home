/// Un groupe de clims d'une même pièce, dans l'ordre d'apparition.
class RoomGroup<T> {
  const RoomGroup(this.room, this.items);

  /// Nom de la pièce, ou null pour les clims dont la pièce n'est pas connue.
  final String? room;
  final List<T> items;
}

/// Range [pItems] par pièce : les clims d'une même pièce se suivent, dans l'ordre où la pièce
/// apparaît d'abord. Celles sans pièce restent chacune à leur place, sans titre.
List<RoomGroup<T>> groupByRoom<T>(Iterable<T> pItems, String? Function(T pItem) pRoomOf) {
  final rGroups = <RoomGroup<T>>[];
  final vByRoom = <String, RoomGroup<T>>{};
  for (final vItem in pItems) {
    final vRoom = pRoomOf(vItem);
    if (vRoom == null || vRoom.isEmpty) {
      rGroups.add(RoomGroup<T>(null, [vItem]));
      continue;
    }
    final vGroup = vByRoom[vRoom];
    if (vGroup == null) {
      final vNew = RoomGroup<T>(vRoom, [vItem]);
      vByRoom[vRoom] = vNew;
      rGroups.add(vNew);
    } else {
      vGroup.items.add(vItem);
    }
  }

  return rGroups;
}
