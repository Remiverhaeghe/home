import '../logic/gateway.dart';
import '../logic/pending_readings.dart';
import '../net/gateway_link.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/gateway_store.dart';

/// Reprend les relevés de la passerelle de la maison pris depuis la dernière reprise et les dépose
/// avec l'historique rattrapé, que l'appli range à leur place dans les courbes, sans doublon. Seuls
/// les capteurs de [pKnown] sont gardés. Renvoie le nombre de relevés repris, null sans passerelle
/// réglée ou quand elle ne répond pas (le téléphone est loin de la maison) ; ne lève jamais.
Future<int?> syncGateway({
  required GatewayStore pStore,
  required GatewayLink pLink,
  required BackgroundFiles pFiles,
  required Set<String> pKnown,
  required DateTime pNow,
  DetailLog? pDetail,
}) async {
  final vGateway = await pStore.load();
  if (!vGateway.isValid || pKnown.isEmpty) {
    return null;
  }
  final String vBody;
  try {
    vBody = await pLink.readings(vGateway, vGateway.since(pNow));
  } on GatewayLinkException catch (pError) {
    await _note(pDetail, 'reprise impossible : $pError');

    return null;
  } on Object catch (pError) {
    await _note(pDetail, 'reprise impossible : ${pError.runtimeType}');

    return null;
  }
  final vReadings = parseGatewayReadings(vBody, pKnown);
  await pFiles.appendHistory([
    for (final vItem in vReadings) pendingLine(vItem.sensor, vItem.reading),
  ]);
  final vState = await _state(pLink, vGateway, pNow);
  // Reconstruite, pas copiée : un état que la passerelle n'a pas redonné ne doit pas rester affiché
  await pStore.save(
    Gateway(
      host: vGateway.host,
      port: vGateway.port,
      token: vGateway.token,
      lastSync: pNow,
      state: vState,
    ),
  );
  await _note(pDetail, '${vReadings.length} relevé(s) repris');

  return vReadings.length;
}

/// Ce que la passerelle dit d'elle-même ; null quand elle ne répond pas à cette question-là.
Future<GatewayState?> _state(GatewayLink pLink, Gateway pGateway, DateTime pNow) async {
  try {
    return parseGatewayState(await pLink.status(pGateway), pNow);
  } on Object {
    return null;
  }
}

Future<void> _note(DetailLog? pDetail, String pLine) async {
  try {
    await pDetail?.note('passerelle', pLine);
  } on Object {
    // Le journal ne doit jamais faire échouer une reprise.
  }
}
