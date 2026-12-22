import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gocab_mobile/core/di/injection.dart';
import 'package:gocab_mobile/features/messaging/domain/entities/message.dart';
import 'package:gocab_mobile/features/messaging/domain/repositories/messaging_repository.dart';
import 'package:gocab_mobile/features/messaging/presentation/bloc/unread_cubit.dart';
import 'package:gocab_mobile/features/messaging/presentation/chat_dates.dart';
import 'package:gocab_mobile/features/messaging/presentation/pages/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('ChatDates', () {
    final now = DateTime(2026, 12, 14, 10); // lundi
    test('today, yesterday, weekday, date, other year', () {
      expect(ChatDates.dayLabel(DateTime(2026, 12, 14, 8), now: now), 'Aujourd\'hui');
      expect(ChatDates.dayLabel(DateTime(2026, 12, 13, 23), now: now), 'Hier');
      expect(ChatDates.dayLabel(DateTime(2026, 12, 10), now: now), 'Jeudi');
      expect(ChatDates.dayLabel(DateTime(2026, 11, 2), now: now), '2 novembre');
      expect(ChatDates.dayLabel(DateTime(2025, 11, 2), now: now), '2 novembre 2025');
    });
    test('time is HH:mm', () => expect(ChatDates.time(DateTime(2026, 12, 14, 9, 4)), '09:04'));
  });

  testWidgets('date separators, unread divider and read ticks', (tester) async {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 18);
    final today = DateTime(now.year, now.month, now.day, 9);
    final repo = MockMessagingRepository();
    when(() => repo.mine()).thenAnswer(
      (_) async => Conversation(
        id: 'c1',
        subject: 's',
        messages: [
          Message(id: 'a', body: 'Question', fromClient: true, createdAt: yesterday),
          Message(id: 'b', body: 'Réponse 1', fromClient: false, createdAt: today),
          Message(id: 'c', body: 'Réponse 2', fromClient: false, createdAt: today.add(const Duration(minutes: 1))),
          Message(id: 'd', body: 'Merci', fromClient: true, createdAt: today.add(const Duration(minutes: 5))),
        ],
        peerLastReadAt: yesterday.add(const Duration(minutes: 1)), // « Question » lue, « Merci » pas encore
        myPreviousReadAt: yesterday.add(const Duration(hours: 1)),
      ),
    );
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
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Hier'), findsOneWidget);
    expect(find.text('Aujourd\'hui'), findsOneWidget);
    expect(find.text('2 messages non lus'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget); // heure dans la bulle
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget); // ✓✓ lu
    expect(find.byIcon(Icons.done_rounded), findsOneWidget); // ✓ envoyé
    await sl.reset();
  });
}
