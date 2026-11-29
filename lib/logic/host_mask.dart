/// Adresse pour le journal : le début de l'adresse privée et la fin, sans le troisième nombre
/// (`192.168.x.42`). Assez pour reconnaître le type de réseau, pas pour situer la maison.
String maskHost(String pHost) {
  final vParts = pHost.trim().split('.');
  if (vParts.length != 4) {
    return '?';
  }

  return '${vParts[0]}.${vParts[1]}.x.${vParts[3]}';
}
