/// Compte Daikin Onecta : identifiants de l'application créée sur le portail développeur, jetons de
/// connexion, retour de la page de connexion et décompte des requêtes de la journée (Daikin en
/// accepte 200 par jour et par application). Tout reste sur le téléphone.
library;

import 'dart:convert';

import 'onecta.dart';

const onectaAuthorizeUrl = 'https://idp.onecta.daikineurope.com/v1/oidc/authorize';
const onectaTokenUrl = 'https://idp.onecta.daikineurope.com/v1/oidc/token';
const onectaApiBase = 'https://api.onecta.daikineurope.com/v1';

/// Adresse où Daikin renvoie après la connexion ; Android la confie à Home (voir le manifeste).
const onectaRedirect = 'fr.remiverhaeghe.home://oauth';
const onectaScope = 'openid onecta:basic.integration';

/// Les seuls serveurs auxquels Home parle pour Onecta.
const onectaHosts = {'idp.onecta.daikineurope.com', 'api.onecta.daikineurope.com'};

/// Vrai pour une adresse HTTPS d'un serveur Onecta ; rien d'autre n'est jamais appelé.
bool isOnectaUri(Uri pUri) => pUri.scheme == 'https' && onectaHosts.contains(pUri.host);

/// Adresse de la page de connexion de Daikin.
Uri onectaAuthorizeUri(String pClientId, String pState) => Uri.parse(onectaAuthorizeUrl).replace(
  queryParameters: {
    'response_type': 'code',
    'client_id': pClientId,
    'redirect_uri': onectaRedirect,
    'scope': onectaScope,
    'state': pState,
  },
);

/// Retour de la page de connexion : le code à échanger, ou la raison du refus.
class OnectaCallback {
  const OnectaCallback({required this.state, this.code, this.error});

  final String state;
  final String? code;
  final String? error;
}

/// Lit le lien de retour. Android peut ne donner que `?code=…&state=…` sans l'adresse complète :
/// seuls `state` et `code` (ou `error`) comptent. Null quand le lien n'est pas un retour de
/// connexion.
OnectaCallback? parseOnectaCallback(String? pLink) {
  if (pLink == null) {
    return null;
  }
  final Uri vUri;
  try {
    vUri = Uri.parse(pLink);
  } on FormatException {
    return null;
  }
  final vState = vUri.queryParameters['state'];
  final vCode = vUri.queryParameters['code'];
  final vError = vUri.queryParameters['error'];
  if (vState == null || vState.isEmpty || ((vCode == null || vCode.isEmpty) && vError == null)) {
    return null;
  }

  return OnectaCallback(
    state: vState,
    code: vCode == null || vCode.isEmpty ? null : vCode,
    error: vError,
  );
}

/// Identifiant et secret de l'application créée sur le portail développeur de Daikin.
class OnectaCredentials {
  const OnectaCredentials({required this.clientId, required this.clientSecret});

  final String clientId;
  final String clientSecret;
}

/// Jetons de connexion : le jeton d'accès, court, et le jeton qui le renouvelle.
class OnectaTokens {
  const OnectaTokens({required this.access, required this.refresh, required this.expiresAt});

  final String access;
  final String refresh;
  final DateTime expiresAt;

  /// Périmé, ou sur le point de l'être (une minute de marge).
  bool isExpired(DateTime pNow) => !pNow.add(const Duration(minutes: 1)).isBefore(expiresAt);

  Map<String, Object> toJson() => {
    'access': access,
    'refresh': refresh,
    'expiresAt': expiresAt.toIso8601String(),
  };
}

/// Jetons d'après la réponse du serveur. Un renouvellement peut ne pas renvoyer de nouveau jeton de
/// renouvellement : [pPreviousRefresh] est alors gardé. Null quand la réponse est inutilisable.
OnectaTokens? parseOnectaTokens(String pBody, DateTime pNow, {String? pPreviousRefresh}) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pBody);
  } on FormatException {
    return null;
  }
  if (vRoot is! Map<String, dynamic>) {
    return null;
  }
  final vAccess = vRoot['access_token'];
  final vRefresh = vRoot['refresh_token'] ?? pPreviousRefresh;
  final vSeconds = vRoot['expires_in'];
  if (vAccess is! String ||
      vAccess.isEmpty ||
      vRefresh is! String ||
      vRefresh.isEmpty ||
      vSeconds is! num ||
      vSeconds <= 0) {
    return null;
  }

  return OnectaTokens(
    access: vAccess,
    refresh: vRefresh,
    expiresAt: pNow.add(Duration(seconds: vSeconds.toInt())),
  );
}

/// Requêtes de la journée. Le jour compté est celui d'UTC, comme le quota de Daikin. Les lectures
/// s'arrêtent avant la limite pour garder de quoi commander.
class OnectaBudget {
  const OnectaBudget({this.day = '', this.used = 0});

  static const limit = 200;
  static const pollStop = 170;
  static const commandStop = 195;

  final String day;
  final int used;

  static String dayKey(DateTime pNow) {
    final vUtc = pNow.toUtc();

    return '${vUtc.year}-${vUtc.month.toString().padLeft(2, '0')}-'
        '${vUtc.day.toString().padLeft(2, '0')}';
  }

  /// Requêtes déjà faites aujourd'hui.
  int usedOn(DateTime pNow) => day == dayKey(pNow) ? used : 0;

  bool canPoll(DateTime pNow) => usedOn(pNow) < pollStop;

  bool canCommand(DateTime pNow) => usedOn(pNow) < commandStop;

  OnectaBudget spend(DateTime pNow) => OnectaBudget(day: dayKey(pNow), used: usedOn(pNow) + 1);

  Map<String, Object> toJson() => {'day': day, 'used': used};
}

/// Contenu de `onecta.json` : identifiants, jetons, état de connexion en cours et requêtes du jour.
/// Il ne part ni dans la sauvegarde ni dans un échange.
class OnectaData {
  const OnectaData({
    this.credentials,
    this.tokens,
    this.pendingState,
    this.budget = const OnectaBudget(),
    this.clims = const [],
    this.lastPoll,
    this.pollMinutes = defaultPollMinutes,
    this.quickSetpoint = onectaQuickSetpoint,
    this.sensorLinks = const {},
  });

  /// Écarts de lecture proposés, en minutes.
  static const pollChoices = [15, 30, 60, 120];
  static const defaultPollMinutes = 60;

  final OnectaCredentials? credentials;
  final OnectaTokens? tokens;

  /// Valeur `state` d'une connexion lancée et pas encore revenue : le retour n'est accepté que s'il
  /// la porte.
  final String? pendingState;
  final OnectaBudget budget;

  /// Dernier état lu, gardé pour l'afficher sans appeler Daikin.
  final List<OnectaClim> clims;
  final DateTime? lastPoll;

  /// Écart minimal entre deux lectures automatiques.
  final int pollMinutes;

  /// Consigne du bouton « Allumer à … ».
  final double quickSetpoint;

  /// Capteur de la pièce choisi pour une clim du compte (clé de la clim → nom du capteur) : le plan
  /// s'en sert à la place de la sonde propre de la clim.
  final Map<String, String> sensorLinks;

  OnectaData copyWith({
    OnectaCredentials? credentials,
    OnectaTokens? tokens,
    String? pendingState,
    OnectaBudget? budget,
    bool dropTokens = false,
    bool dropPending = false,
    bool dropCredentials = false,
    List<OnectaClim>? clims,
    DateTime? lastPoll,
    int? pollMinutes,
    double? quickSetpoint,
    Map<String, String>? sensorLinks,
    bool dropClims = false,
  }) => OnectaData(
    credentials: dropCredentials ? null : credentials ?? this.credentials,
    tokens: dropTokens ? null : tokens ?? this.tokens,
    pendingState: dropPending ? null : pendingState ?? this.pendingState,
    budget: budget ?? this.budget,
    clims: dropClims ? const [] : clims ?? this.clims,
    lastPoll: dropClims ? null : lastPoll ?? this.lastPoll,
    pollMinutes: pollMinutes ?? this.pollMinutes,
    quickSetpoint: quickSetpoint ?? this.quickSetpoint,
    sensorLinks: sensorLinks ?? this.sensorLinks,
  );
}

String onectaDataJson(OnectaData pData) => jsonEncode({
  'version': 1,
  if (pData.credentials != null)
    'credentials': {
      'clientId': pData.credentials!.clientId,
      'clientSecret': pData.credentials!.clientSecret,
    },
  if (pData.tokens != null) 'tokens': pData.tokens!.toJson(),
  'pendingState': ?pData.pendingState,
  'budget': pData.budget.toJson(),
  'clims': [for (final vClim in pData.clims) vClim.toJson()],
  'lastPoll': ?pData.lastPoll?.toIso8601String(),
  'pollMinutes': pData.pollMinutes,
  'quickSetpoint': pData.quickSetpoint,
  if (pData.sensorLinks.isNotEmpty) 'sensorLinks': pData.sensorLinks,
});

/// Relit le fichier ; abîmé ou d'une autre version, il est vide.
OnectaData parseOnectaData(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const OnectaData();
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1) {
    return const OnectaData();
  }
  final vCredentials = vRoot['credentials'];
  final vTokens = vRoot['tokens'];
  final vBudget = vRoot['budget'];
  final vExpires = vTokens is Map<String, dynamic> && vTokens['expiresAt'] is String
      ? DateTime.tryParse(vTokens['expiresAt'] as String)
      : null;

  return OnectaData(
    credentials:
        vCredentials is Map<String, dynamic> &&
            vCredentials['clientId'] is String &&
            vCredentials['clientSecret'] is String
        ? OnectaCredentials(
            clientId: vCredentials['clientId'] as String,
            clientSecret: vCredentials['clientSecret'] as String,
          )
        : null,
    tokens:
        vTokens is Map<String, dynamic> &&
            vTokens['access'] is String &&
            vTokens['refresh'] is String &&
            vExpires != null
        ? OnectaTokens(
            access: vTokens['access'] as String,
            refresh: vTokens['refresh'] as String,
            expiresAt: vExpires,
          )
        : null,
    pendingState: vRoot['pendingState'] is String ? vRoot['pendingState'] as String : null,
    budget: vBudget is Map<String, dynamic> && vBudget['day'] is String && vBudget['used'] is int
        ? OnectaBudget(day: vBudget['day'] as String, used: vBudget['used'] as int)
        : const OnectaBudget(),
    clims: vRoot['clims'] is List
        ? [
            for (final vNode in vRoot['clims'] as List)
              if (OnectaClim.fromJson(vNode) case final OnectaClim vClim) vClim,
          ]
        : const [],
    lastPoll: vRoot['lastPoll'] is String ? DateTime.tryParse(vRoot['lastPoll'] as String) : null,
    pollMinutes: OnectaData.pollChoices.contains(vRoot['pollMinutes'])
        ? vRoot['pollMinutes'] as int
        : OnectaData.defaultPollMinutes,
    quickSetpoint:
        vRoot['quickSetpoint'] is num &&
            (vRoot['quickSetpoint'] as num) >= quickSetpointMin &&
            (vRoot['quickSetpoint'] as num) <= quickSetpointMax
        ? (vRoot['quickSetpoint'] as num).toDouble()
        : onectaQuickSetpoint,
    sensorLinks: vRoot['sensorLinks'] is Map
        ? {
            for (final vEntry in (vRoot['sensorLinks'] as Map).entries)
              if (vEntry.key is String && vEntry.value is String)
                vEntry.key as String: vEntry.value as String,
          }
        : const {},
  );
}

/// Après une commande, Daikin met une à deux minutes à refléter le changement : une lecture lancée
/// avant ramènerait l'ancien état et gaspillerait une requête.
const onectaCommandQuiet = Duration(minutes: 3);

/// Écart minimal entre deux lectures, même demandées à la main.
const onectaReadGap = Duration(minutes: 2);

/// Écart minimal entre deux lectures du service d'arrière-plan.
const onectaBackgroundGap = Duration(hours: 2);

/// Écart du service d'arrière-plan à l'instant [pNow] (heure locale) : doublé entre 23 h et 6 h,
/// quand personne ne règle la clim et que la maison change peu.
Duration onectaBackgroundGapAt(DateTime pNow) =>
    pNow.hour >= 23 || pNow.hour < 6 ? onectaBackgroundGap * 2 : onectaBackgroundGap;

/// Écart de lecture du service d'arrière-plan quand le plan suit des clims du cloud : leur sonde de
/// pièce sert alors de repli quand les capteurs Bluetooth sont hors de portée. Une trentaine de
/// requêtes par jour sur les 200 permises.
const onectaPlanGap = Duration(minutes: 45);

/// Comme [onectaBackgroundGapAt], pour la lecture qui nourrit le plan.
Duration onectaPlanGapAt(DateTime pNow) =>
    pNow.hour >= 23 || pNow.hour < 6 ? onectaPlanGap * 2 : onectaPlanGap;

/// Bornes de la consigne du bouton « Allumer à … », en °C.
const quickSetpointMin = 16.0;
const quickSetpointMax = 30.0;

/// Écart toléré entre deux relevés d'une clim du cloud : au-delà, on ne sait pas ce qu'elle a fait.
/// Le cloud n'est lu qu'à l'ouverture de l'écran ou après une commande, d'où trois heures.
const onectaRunGap = Duration(hours: 3);
