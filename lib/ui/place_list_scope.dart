import 'package:flutter/widgets.dart';

import '../state/place_list_controller.dart';

/// Rend la liste des lieux disponible aux saisies de pièce sans la faire passer d'écran en écran ;
/// sans elle, les champs de pièce restent de simples champs de texte.
class PlaceListScope extends InheritedNotifier<PlaceListController> {
  const PlaceListScope({super.key, required PlaceListController controller, required super.child})
    : super(notifier: controller);

  static PlaceListController? maybeOf(BuildContext pContext) =>
      pContext.dependOnInheritedWidgetOfExactType<PlaceListScope>()?.notifier;
}
