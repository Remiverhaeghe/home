import 'package:flutter/material.dart';

import '../logic/room_link.dart';

/// Ouvre la pièce demandée par un lien (raccourci d'écran d'accueil) dès qu'une demande arrive, y
/// compris celle déjà là au démarrage. Chaque demande n'est suivie qu'une fois.
class RoomLinkListener extends StatefulWidget {
  const RoomLinkListener({
    super.key,
    required this.links,
    required this.onOpen,
    required this.child,
  });

  final ValueNotifier<RoomRequest?>? links;
  final void Function(BuildContext pContext, String pRoom) onOpen;
  final Widget child;

  @override
  State<RoomLinkListener> createState() => _RoomLinkListenerState();
}

class _RoomLinkListenerState extends State<RoomLinkListener> {
  RoomRequest? _followed;

  @override
  void initState() {
    super.initState();
    widget.links?.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didUpdateWidget(RoomLinkListener pOld) {
    super.didUpdateWidget(pOld);
    if (pOld.links != widget.links) {
      pOld.links?.removeListener(_check);
      widget.links?.addListener(_check);
    }
  }

  @override
  void dispose() {
    widget.links?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final vRequest = widget.links?.value;
    if (!mounted || vRequest == null || identical(vRequest, _followed)) {
      return;
    }
    _followed = vRequest;
    widget.onOpen(context, vRequest.room);
  }

  @override
  Widget build(BuildContext pContext) => widget.child;
}
