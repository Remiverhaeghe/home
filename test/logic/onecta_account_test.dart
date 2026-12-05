import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';

void main() {
  test('adresse de connexion : code, redirection et state', () {
    final vUri = onectaAuthorizeUri('mon-client', 'abc');
    expect(vUri.host, 'idp.onecta.daikineurope.com');
    expect(vUri.queryParameters['client_id'], 'mon-client');
    expect(vUri.queryParameters['redirect_uri'], onectaRedirect);
    expect(vUri.queryParameters['state'], 'abc');
    expect(vUri.queryParameters['response_type'], 'code');
  });

  test('seuls les deux serveurs Onecta en https sont admis', () {
    expect(isOnectaUri(Uri.parse('https://api.onecta.daikineurope.com/v1/x')), isTrue);
    expect(isOnectaUri(Uri.parse('http://api.onecta.daikineurope.com/v1/x')), isFalse);
    expect(isOnectaUri(Uri.parse('https://exemple.test/v1')), isFalse);
  });

  group('retour de connexion', () {
    test('lien complet', () {
      final vBack = parseOnectaCallback('$onectaRedirect?code=c1&state=s1');
      expect(vBack?.code, 'c1');
      expect(vBack?.state, 's1');
    });

    test('lien sans adresse', () {
      expect(parseOnectaCallback('/?code=c1&state=s1')?.code, 'c1');
    });

    test('refus', () {
      final vBack = parseOnectaCallback('$onectaRedirect?error=access_denied&state=s1');
      expect(vBack?.code, isNull);
      expect(vBack?.error, 'access_denied');
    });

    test('autres liens ignorés', () {
      expect(parseOnectaCallback(null), isNull);
      expect(parseOnectaCallback('/'), isNull);
      expect(parseOnectaCallback('$onectaRedirect?code=c1'), isNull);
      expect(parseOnectaCallback('http://['), isNull);
    });
  });

  group('jetons', () {
    final vNow = DateTime.utc(2026, 1, 1, 12);

    test('réponse complète', () {
      final vTokens = parseOnectaTokens(
        '{"access_token":"a","refresh_token":"r","expires_in":3600}',
        vNow,
      );
      expect(vTokens?.access, 'a');
      expect(vTokens?.refresh, 'r');
      expect(vTokens?.expiresAt, vNow.add(const Duration(hours: 1)));
    });

    test('renouvellement sans nouveau jeton : l\'ancien est gardé', () {
      final vTokens = parseOnectaTokens(
        '{"access_token":"a","expires_in":60}',
        vNow,
        pPreviousRefresh: 'ancien',
      );
      expect(vTokens?.refresh, 'ancien');
    });

    test('réponses inutilisables', () {
      expect(parseOnectaTokens('pas du json', vNow), isNull);
      expect(parseOnectaTokens('[]', vNow), isNull);
      expect(parseOnectaTokens('{"access_token":"a","expires_in":60}', vNow), isNull);
      expect(
        parseOnectaTokens('{"access_token":"a","refresh_token":"r","expires_in":0}', vNow),
        isNull,
      );
      expect(
        parseOnectaTokens('{"access_token":"","refresh_token":"r","expires_in":9}', vNow),
        isNull,
      );
    });

    test('péremption avec une minute de marge', () {
      final vTokens = OnectaTokens(
        access: 'a',
        refresh: 'r',
        expiresAt: vNow.add(const Duration(minutes: 5)),
      );
      expect(vTokens.isExpired(vNow), isFalse);
      expect(vTokens.isExpired(vNow.add(const Duration(minutes: 4, seconds: 30))), isTrue);
    });
  });

  group('requêtes du jour', () {
    final vNow = DateTime.utc(2026, 3, 5, 23, 59);

    test('le compte repart à zéro le lendemain (UTC)', () {
      final vBudget = const OnectaBudget().spend(vNow).spend(vNow);
      expect(vBudget.usedOn(vNow), 2);
      expect(vBudget.usedOn(vNow.add(const Duration(minutes: 2))), 0);
      expect(OnectaBudget.dayKey(vNow), '2026-03-05');
    });

    test('lectures arrêtées avant les commandes', () {
      const vPoll = OnectaBudget(day: '2026-03-05', used: OnectaBudget.pollStop);
      expect(vPoll.canPoll(vNow), isFalse);
      expect(vPoll.canCommand(vNow), isTrue);
      const vFull = OnectaBudget(day: '2026-03-05', used: OnectaBudget.commandStop);
      expect(vFull.canCommand(vNow), isFalse);
    });
  });

  group('fichier onecta.json', () {
    test('aller-retour', () {
      final vData = OnectaData(
        credentials: const OnectaCredentials(clientId: 'id', clientSecret: 'secret-fictif'),
        tokens: OnectaTokens(access: 'a', refresh: 'r', expiresAt: DateTime.utc(2026, 1, 1)),
        pendingState: 's',
        budget: const OnectaBudget(day: '2026-01-01', used: 4),
      );
      final vBack = parseOnectaData(onectaDataJson(vData));
      expect(vBack.credentials?.clientId, 'id');
      expect(vBack.credentials?.clientSecret, 'secret-fictif');
      expect(vBack.tokens?.refresh, 'r');
      expect(vBack.pendingState, 's');
      expect(vBack.budget.used, 4);
    });

    test(
      'les capteurs choisis pour les clims se relisent, un fichier sans eux donne une table vide',
      () {
        const vData = OnectaData(sensorLinks: {'d/e': 'TP357 (1A2B)'});

        expect(parseOnectaData(onectaDataJson(vData)).sensorLinks, {'d/e': 'TP357 (1A2B)'});
        expect(parseOnectaData(onectaDataJson(const OnectaData())).sensorLinks, isEmpty);
        expect(parseOnectaData('{"version":1,"sensorLinks":{"a":1,"b":"S"}}').sensorLinks, {
          'b': 'S',
        });
      },
    );

    test('état gardé et écart de lecture', () {
      final vData = OnectaData(
        clims: const [
          OnectaClim(
            deviceId: 'd',
            embeddedId: 'e',
            name: 'Salon',
            on: true,
            mode: OnectaMode.cooling,
            setpoint: 24,
            roomTemp: 25,
          ),
        ],
        lastPoll: DateTime.utc(2026, 1, 1, 8),
        pollMinutes: 30,
      );
      final vBack = parseOnectaData(onectaDataJson(vData));
      expect(vBack.clims.single.mode, OnectaMode.cooling);
      expect(vBack.clims.single.setpoint, 24);
      expect(vBack.clims.single.roomTemp, 25);
      expect(vBack.lastPoll, DateTime.utc(2026, 1, 1, 8));
      expect(vBack.pollMinutes, 30);
    });

    test('écart inconnu et unité abîmée : valeurs par défaut', () {
      final vBack = parseOnectaData('{"version":1,"pollMinutes":7,"clims":[{"deviceId":1},"x"]}');
      expect(vBack.pollMinutes, OnectaData.defaultPollMinutes);
      expect(vBack.clims, isEmpty);
    });

    test('fichier abîmé ou d\'une autre version : vide', () {
      expect(parseOnectaData('x').credentials, isNull);
      expect(parseOnectaData('{"version":2}').credentials, isNull);
      expect(parseOnectaData('[]').tokens, isNull);
    });

    test('morceaux invalides ignorés', () {
      final vBack = parseOnectaData(
        '{"version":1,"credentials":{"clientId":1},"tokens":{"access":"a"},"budget":3}',
      );
      expect(vBack.credentials, isNull);
      expect(vBack.tokens, isNull);
      expect(vBack.budget.used, 0);
    });

    test('copyWith retire ce qu\'on demande', () {
      const vData = OnectaData(
        credentials: OnectaCredentials(clientId: 'i', clientSecret: 's'),
        pendingState: 'p',
      );
      final vCut = vData.copyWith(dropCredentials: true, dropPending: true, dropTokens: true);
      expect(vCut.credentials, isNull);
      expect(vCut.pendingState, isNull);
    });
  });

  test('l\'écart du service d\'arrière-plan double entre 23 h et 6 h', () {
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 12)), onectaBackgroundGap);
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 6)), onectaBackgroundGap);
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 22, 59)), onectaBackgroundGap);
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 23)), onectaBackgroundGap * 2);
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 3)), onectaBackgroundGap * 2);
    expect(onectaBackgroundGapAt(DateTime(2026, 12, 1, 5, 59)), onectaBackgroundGap * 2);
  });
}
