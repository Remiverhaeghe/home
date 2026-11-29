/// Rôle de cet appareil : « normal » (le téléphone de tous les jours) ou « relais » (un appareil
/// qui reste à la maison, relève les capteurs et enverra les mesures au serveur de la maison).
enum HomeMode {
  normal,
  relay;

  /// Relit un mode écrit dans un fichier ; tout ce qui est inconnu donne [normal].
  static HomeMode parse(String? pText) =>
      HomeMode.values.where((pMode) => pMode.name == (pText ?? '').trim()).firstOrNull ??
      HomeMode.normal;
}
