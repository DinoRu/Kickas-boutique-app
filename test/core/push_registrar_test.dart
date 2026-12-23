import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/push/push_registrar.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mocks.dart';

void main() {
  late MockPushMessaging push;
  late MockApiClient api;
  late StreamController<String> tokens;
  late StreamController<String?> opened;
  late PushRegistrar registrar;

  setUp(() {
    push = MockPushMessaging();
    api = MockApiClient();
    tokens = StreamController();
    opened = StreamController();
    when(push.start).thenAnswer((_) async => true);
    when(push.allowed).thenAnswer((_) async => true);
    when(push.token).thenAnswer((_) async => 'token-1');
    when(push.initialRoute).thenAnswer((_) async => null);
    when(() => push.tokenChanges).thenAnswer((_) => tokens.stream);
    when(() => push.received).thenAnswer((_) => const Stream.empty());
    when(() => push.opened).thenAnswer((_) => opened.stream);
    when(() => api.post<dynamic>(any(), data: any(named: 'data'))).thenAnswer((_) async => null);
    when(() => api.delete<dynamic>(any(), query: any(named: 'query'))).thenAnswer((_) async => null);
    registrar = PushRegistrar(push, api);
  });

  void verifySent(String token, int times) => verify(
    () => api.post<dynamic>(
      '/devices',
      data: any(named: 'data', that: containsPair('token', token)),
    ),
  ).called(times);

  test('registers at sign-in, follows the token, and leaves the account at sign-out', () async {
    await registrar.signedIn();
    verifySent('token-1', 1);
    tokens.add('token-2');
    await pumpEventQueue();
    verifySent('token-2', 1);
    await registrar.signingOut();
    verify(() => api.delete<dynamic>('/devices', query: {'token': 'token-2'})).called(1);
    tokens.add('token-3');
    await pumpEventQueue();
    verifyNever(() => api.post<dynamic>(any(), data: any(named: 'data')));
  });

  test('another account on the same phone is registered again', () async {
    await registrar.signedIn();
    await registrar.signedIn(); // session expirée puis autre compte, sans déconnexion
    verifySent('token-1', 2);
  });

  test('never asks at sign-in; without permission nothing is sent', () async {
    when(push.allowed).thenAnswer((_) async => false);
    await registrar.signedIn();
    verifyNever(push.ask);
    verifyNever(() => api.post<dynamic>(any(), data: any(named: 'data')));
  });

  test('without Firebase, or offline, the app goes on', () async {
    when(push.start).thenAnswer((_) async => false);
    await registrar.signedIn();
    await registrar.askAndRegister();
    verifyNever(push.token);
    when(push.start).thenThrow(StateError('panne'));
    await registrar.signedIn();
  });

  test('a tapped notification opens a shop page only', () async {
    final routes = <String>[];
    registrar.onOpen = routes.add;
    when(push.initialRoute).thenAnswer((_) async => '/boutique/favoris');
    await registrar.signedIn();
    opened
      ..add('/boutique/produits/p1')
      ..add('https://exemple.test')
      ..add(null);
    await pumpEventQueue();
    expect(routes, ['/boutique/favoris', '/boutique/produits/p1']);
  });
}
