/// Liaison avec le serveur de la maison (NAS), qui garde les relevés pour les lire hors de la
/// maison. Suspendue : tant qu'il n'y a pas de NAS, la seule implémentation est [SuspendedHomeServerLink],
/// qui ne fait aucun accès réseau. Le format est celui du fichier d'échange (`docs/echange-climat.md`).
abstract interface class HomeServerLink {
  /// Dépose le fichier d'échange JSON des relevés de cet appareil.
  Future<void> push(String pExchangeJson);

  /// Lit le fichier d'échange que le serveur détient, null quand il n'y en a pas.
  Future<String?> pull();

  /// Vrai quand la liaison peut parler à un serveur.
  bool get available;
}

/// Liaison par défaut : ne contacte rien, n'envoie rien.
class SuspendedHomeServerLink implements HomeServerLink {
  const SuspendedHomeServerLink();

  @override
  bool get available => false;

  @override
  Future<void> push(String pExchangeJson) async {}

  @override
  Future<String?> pull() async => null;
}
