import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/core/error/app_exception.dart';
import 'package:gocab_mobile/features/messaging/data/models/message_mapper.dart';
import 'package:gocab_mobile/features/messaging/domain/entities/message.dart';
import 'package:gocab_mobile/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/conversation_cubit.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/messaging/presentation/pages/messages_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _question = Message(id: 'm1', body: 'Avez-vous le filtre à huile ?', fromClient: true);
const _answer = Message(id: 'm2', body: 'Oui, Bosch à 6 500 F.', fromClient: false, senderName: 'Allô Kickas');
const _conv = Conversation(id: 'c1', subject: 'Allô Kickas', messages: [_question, _answer]);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  group('MessageMapper', () {
    test('reads the quoted message of a reply', () {
      final m = MessageMapper.message({
        'id': 'm3',
        'body': 'Je le prends',
        'sender_role': 'client',
        'created_at': '2026-12-14T09:00:00Z',
        'reply_to': {
          'id': 'm2',
          'sender_role': 'admin',
          'sender_name': 'Allô Kickas',
          'body': 'Oui, Bosch à 6 500 F.',
          'kind': 'text',
        },
      });
      expect(m.replyTo?.id, 'm2');
      expect(m.replyTo?.fromClient, isFalse);
      expect(m.replyTo?.preview, 'Oui, Bosch à 6 500 F.');
    });

    test('a quoted photo without caption reads « 📷 Photo »', () {
      final q = MessageMapper.quote({'id': 'p', 'sender_role': 'client', 'body': '📷 Photo', 'kind': 'photo'});
      expect(q?.preview, '📷 Photo');
    });
  });

  group('ConversationCubit replies', () {
    late MockMessagingRepository repo;
    setUp(() {
      repo = MockMessagingRepository();
      when(() => repo.mine()).thenAnswer((_) async => _conv);
    });

    blocTest<ConversationCubit, ConversationState>(
      'sends the quoted message id, shows the quote at once and clears the reply bar',
      build: () {
        when(() => repo.send('c1', 'Je le prends', itemId: null, orderId: null, replyToId: 'm2'))
            .thenAnswer((_) async => _conv);
        return ConversationCubit(repo);
      },
      act: (c) async {
        await c.refresh();
        c.replyTo(_answer);
        await c.send('Je le prends');
      },
      skip: 3, // chargement, chargé, citation choisie
      expect: () => [
        isA<ConversationState>()
            .having((s) => s.replyingTo, 'reply bar', isNull)
            .having((s) => s.messages.last.replyTo?.id, 'optimistic quote', 'm2'),
        isA<ConversationState>().having((s) => s.sending, 'sending', isFalse),
      ],
      verify: (_) =>
          verify(() => repo.send('c1', 'Je le prends', itemId: null, orderId: null, replyToId: 'm2')).called(1),
    );

    blocTest<ConversationCubit, ConversationState>(
      'a failed send keeps the quote so the person can retry',
      build: () {
        when(
          () => repo.send(
            any(),
            any(),
            itemId: any(named: 'itemId'),
            orderId: any(named: 'orderId'),
            replyToId: 'm2',
          ),
        ).thenThrow(const AppException.network());
        return ConversationCubit(repo);
      },
      act: (c) async {
        await c.refresh();
        c.replyTo(_answer);
        await c.send('Je le prends');
      },
      verify: (c) => expect(c.state.replyingTo?.id, 'm2'),
    );

    blocTest<ConversationCubit, ConversationState>(
      'cancelReply removes the quote',
      build: () => ConversationCubit(repo),
      act: (c) async {
        await c.refresh();
        c.replyTo(_answer);
        c.cancelReply();
      },
      verify: (c) => expect(c.state.replyingTo, isNull),
    );
  });

  group('MessagesPage', () {
    late MockMessagingRepository repo;

    Future<void> pump(WidgetTester tester) async {
      repo = MockMessagingRepository();
      when(() => repo.mine()).thenAnswer((_) async => _conv);
      await sl.reset();
      sl.registerSingleton<MessagingRepository>(repo);
      await tester.pumpWidget(
        BlocProvider(
          create: (_) => UnreadCubit(repo),
          child: const MaterialApp(home: MessagesPage()),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    tearDown(() async {
      await sl.reset();
    });

    testWidgets('swiping a bubble to the right opens the reply bar with the quote', (tester) async {
      await pump(tester);
      expect(find.text('Message'), findsOneWidget);
      await tester.drag(find.textContaining('Oui, Bosch à 6 500 F.'), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(find.text('Votre réponse…'), findsOneWidget);
      expect(find.byTooltip('Annuler la réponse'), findsOneWidget);
      expect(find.textContaining('Oui, Bosch à 6 500 F.'), findsNWidgets(2)); // bulle + citation

      await tester.tap(find.byTooltip('Annuler la réponse'));
      await tester.pumpAndSettle();
      expect(find.text('Message'), findsOneWidget);
    });

    testWidgets('long press offers « Répondre »', (tester) async {
      await pump(tester);
      await tester.longPress(find.textContaining('Avez-vous le filtre à huile ?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Répondre'));
      await tester.pumpAndSettle();
      expect(find.text('Votre réponse…'), findsOneWidget);
      expect(find.text('Vous'), findsOneWidget); // citation de son propre message
    });

    testWidgets('a short swipe does not start a reply', (tester) async {
      await pump(tester);
      await tester.drag(find.textContaining('Oui, Bosch à 6 500 F.'), const Offset(30, 0));
      await tester.pumpAndSettle();
      expect(find.text('Message'), findsOneWidget);
    });
  });
}
