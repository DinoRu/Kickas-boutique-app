import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/messaging/data/models/message_mapper.dart';
import 'package:gocab_mobile/features/messaging/domain/entities/message.dart';
import 'package:gocab_mobile/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/conversation_cubit.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/messaging/presentation/pages/messages_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

const _mine = Message(id: 'm1', body: 'Avez-vous le filtre ?', fromClient: true, canDelete: true);
const _seller = Message(id: 'm2', body: 'Oui, Bosch à 6 500 F.', fromClient: false, senderName: 'Allô Kickas');
const _conv = Conversation(id: 'c1', subject: 's', messages: [_mine, _seller]);
const _pinnedConv = Conversation(
  id: 'c1',
  subject: 's',
  messages: [
    _mine,
    Message(id: 'm2', body: 'Oui, Bosch à 6 500 F.', fromClient: false, pinned: true, starred: true),
  ],
  pinned: [MessageQuote(id: 'm2', fromClient: false, body: 'Oui, Bosch à 6 500 F.')],
);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  setUpAll(() => registerFallbackValue(ReportReason.other));

  test('mapper reads pinned, important, deleted and the pinned list', () {
    final c = MessageMapper.conversation({
      'id': 'c1',
      'messages': [
        {'id': 'a', 'body': '', 'sender_role': 'client', 'deleted': true, 'created_at': '2026-12-14T09:00:00Z'},
        {
          'id': 'b',
          'body': 'Brembo',
          'sender_role': 'admin',
          'pinned': true,
          'starred': true,
          'forwarded': true,
          'reported': true,
          'created_at': '2026-12-14T09:01:00Z',
        },
      ],
      'pinned_messages': [
        {'id': 'b', 'sender_role': 'admin', 'body': 'Brembo', 'kind': 'text'},
      ],
    });
    expect(c.messages.first.deleted, isTrue);
    final b = c.messages.last;
    expect([b.pinned, b.starred, b.forwarded, b.reported], everyElement(isTrue));
    expect(c.pinned.single.id, 'b');
  });

  group('ConversationCubit actions', () {
    late MockMessagingRepository repo;
    setUp(() {
      repo = MockMessagingRepository();
      when(() => repo.mine()).thenAnswer((_) async => _conv);
    });

    blocTest<ConversationCubit, ConversationState>(
      'pin uses the API answer as the new conversation',
      build: () {
        when(() => repo.setPinned('c1', 'm2', true)).thenAnswer((_) async => _pinnedConv);
        return ConversationCubit(repo);
      },
      act: (c) async {
        await c.refresh();
        expect(await c.togglePin(_seller), isTrue);
      },
      verify: (c) => expect(c.state.conversation!.pinned.single.id, 'm2'),
    );

    blocTest<ConversationCubit, ConversationState>(
      'deleting the message being answered clears the reply bar',
      build: () {
        when(() => repo.delete('c1', 'm2', forEveryone: false)).thenAnswer((_) async => _conv);
        return ConversationCubit(repo);
      },
      act: (c) async {
        await c.refresh();
        c.replyTo(_seller);
        await c.delete(_seller, forEveryone: false);
      },
      verify: (c) => expect(c.state.replyingTo, isNull),
    );
  });

  group('MessagesPage menu', () {
    late MockMessagingRepository repo;

    Future<void> pump(WidgetTester tester, Conversation conv) async {
      repo = MockMessagingRepository();
      when(() => repo.mine()).thenAnswer((_) async => conv);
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

    tearDown(() async => sl.reset());

    testWidgets('a seller message offers the useful actions', (tester) async {
      await pump(tester, _conv);
      await tester.longPress(find.textContaining('Oui, Bosch à 6 500 F.'));
      await tester.pumpAndSettle();
      for (final label in ['Répondre', 'Envoyer sur WhatsApp', 'Copier', 'Transférer', 'Signaler', 'Supprimer']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Épingler'), findsNothing);
      expect(find.text('Marquer comme important'), findsNothing);
    });

    testWidgets('own message cannot be reported, and can be deleted for everyone', (tester) async {
      await pump(tester, _conv);
      when(() => repo.delete('c1', 'm1', forEveryone: true)).thenAnswer(
        (_) async => const Conversation(
          id: 'c1',
          subject: 's',
          messages: [
            Message(id: 'm1', body: '', fromClient: true, deleted: true),
            _seller,
          ],
        ),
      );
      await tester.longPress(find.textContaining('Avez-vous le filtre ?'));
      await tester.pumpAndSettle();
      expect(find.text('Signaler'), findsNothing);
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer pour tous'));
      await tester.pumpAndSettle();
      verify(() => repo.delete('c1', 'm1', forEveryone: true)).called(1);
      expect(find.textContaining('Vous avez supprimé ce message'), findsOneWidget);
    });

    testWidgets('reporting sends the chosen reason', (tester) async {
      await pump(tester, _conv);
      when(() => repo.report('c1', 'm2', ReportReason.scam, comment: any(named: 'comment')))
          .thenAnswer((_) async => _conv);
      await tester.longPress(find.textContaining('Oui, Bosch à 6 500 F.'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Signaler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arnaque ou fraude'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Signaler'));
      await tester.pumpAndSettle();
      verify(() => repo.report('c1', 'm2', ReportReason.scam, comment: '')).called(1);
    });

    testWidgets('pinned bar and important filter', (tester) async {
      await pump(tester, _pinnedConv);
      expect(find.text('Message épinglé'), findsOneWidget);
      await tester.tap(find.byTooltip('Messages importants (1)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Avez-vous le filtre ?'), findsNothing); // non important : masqué
      expect(find.textContaining('Oui, Bosch à 6 500 F.'), findsNWidgets(2)); // bandeau + bulle
    });
  });
}
