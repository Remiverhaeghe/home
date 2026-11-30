import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/daikin.dart';

void main() {
  test('l\'identité garde le nom, la fin de la MAC, la version et le type, rien de plus', () {
    final vNote = daikinIdentityNote(
      'ret=OK,type=aircon,reg=eu,ver=3_1_2,name=Salon%20bas,mac=A408EA11B2C3,'
      'ssid=MaisonWifi,id=secret,adp_kind=3,adp_mode=run,pv=3.20',
    );

    expect(vNote, contains('nom « Salon bas »'));
    expect(vNote, contains('MAC …B2C3'));
    expect(vNote, contains('ver 3_1_2'));
    expect(vNote, contains('adp_kind 3'));
    expect(vNote, contains('adp_mode run'));
    expect(vNote, isNot(contains('MaisonWifi')));
    expect(vNote, isNot(contains('secret')));
    expect(vNote, isNot(contains('A408EA11')));
  });

  test('une MAC avec deux-points, un nom mal encodé ou absent', () {
    expect(daikinIdentityNote('ret=OK,mac=a4:08:ea:11:b2:c3'), 'MAC …b2c3');
    expect(daikinIdentityNote('ret=OK,name=100%,ver=1'), contains('nom « 100% »'));
    expect(daikinIdentityNote('ret=OK'), 'sans identité');
  });

  test('une réponse illisible est dite telle quelle', () {
    expect(daikinIdentityNote('n\'importe quoi'), 'réponse illisible');
    expect(daikinIdentityNote('ret=PARAM NG'), 'réponse illisible');
  });
}
