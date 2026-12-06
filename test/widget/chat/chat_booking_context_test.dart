import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/app/app_localizations_delegates.dart';
import 'package:outalma_app/src/app/app_theme.dart';
import 'package:outalma_app/src/application/auth/auth_notifier.dart';
import 'package:outalma_app/src/application/auth/auth_providers.dart';
import 'package:outalma_app/src/application/auth/auth_state.dart';
import 'package:outalma_app/src/application/booking/booking_providers.dart';
import 'package:outalma_app/src/application/chat/chat_providers.dart';
import 'package:outalma_app/src/application/notification/notification_providers.dart';
import 'package:outalma_app/src/application/service/service_providers.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/enums/category_id.dart';
import 'package:outalma_app/src/domain/enums/message_type.dart';
import 'package:outalma_app/src/domain/enums/price_type.dart';
import 'package:outalma_app/src/domain/models/app_user.dart';
import 'package:outalma_app/src/domain/models/booking.dart';
import 'package:outalma_app/src/domain/models/chat.dart';
import 'package:outalma_app/src/domain/models/chat_message.dart';
import 'package:outalma_app/src/domain/models/service.dart';
import 'package:outalma_app/src/features/chat/chat_page.dart';

class _FakeAuthNotifier extends AuthNotifier {
  @override
  Future<AuthState> build() async => AuthAuthenticated(
    AppUser(
      id: 'user_1',
      displayName: 'Client',
      email: 'client@test.com',
      country: 'SN',
      activeMode: ActiveMode.client,
      createdAt: DateTime(2024, 1, 1),
    ),
  );
}

final _chat = Chat(
  id: 'chat_1',
  bookingId: 'b_1',
  participantIds: const ['user_1', 'prov_1'],
  createdAt: DateTime.utc(2026, 12, 6),
  customerId: 'user_1',
  providerId: 'prov_1',
);

Booking _booking({String message = 'Deux chemises et un pantalon.'}) => Booking(
  id: 'b_1',
  customerId: 'user_1',
  providerId: 'prov_1',
  serviceId: 'svc_1',
  status: BookingStatus.accepted,
  requestMessage: message,
  createdAt: DateTime.utc(2026, 12, 6, 9),
  // 10:00 in Dakar (UTC+0), whatever the test machine's zone.
  scheduledAt: DateTime.utc(2026, 12, 7, 10),
  addressSnapshot: const {'address': 'Rue 10, Mermoz, Dakar'},
  audioMessageUrl: 'https://example.test/voice.m4a',
);

final _service = Service(
  id: 'svc_1',
  providerId: 'prov_1',
  categoryId: CategoryId.repassage,
  title: 'Repassage à domicile',
  photos: const [],
  priceType: PriceType.hourly,
  price: 3500,
  published: true,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

List<ChatMessage> _messages(int n) => List.generate(
  n,
  (i) => ChatMessage(
    id: 'msg_$i',
    chatId: 'chat_1',
    senderId: i.isEven ? 'user_1' : 'prov_1',
    type: MessageType.text,
    createdAt: DateTime.utc(2026, 12, 6, 10, i),
    text: 'message number $i',
  ),
);

Widget _app({List<ChatMessage> messages = const [], Booking? booking}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const ChatPage(chatId: 'chat_1'),
      ),
      GoRoute(
        path: '/booking/:id',
        builder: (_, state) => Text('detail ${state.pathParameters['id']}'),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(() => _FakeAuthNotifier()),
      chatMessagesProvider(
        'chat_1',
      ).overrideWith((_) => Stream.value(messages)),
      chatDetailProvider('chat_1').overrideWith((_) => Stream.value(_chat)),
      bookingDetailProvider('b_1').overrideWith((_) => Stream.value(booking)),
      serviceDetailProvider(
        'svc_1',
      ).overrideWith((_) => Stream.value(_service)),
      otherTypingProvider('chat_1').overrideWith((_) => Stream.value(null)),
      firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
      notificationsProvider.overrideWith((_) => Stream.value(const [])),
      blockedUserIdsProvider.overrideWith(
        (_) => Stream.value(const <String>{}),
      ),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light(),
      locale: const Locale('fr'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

/// The page hosts a repeating animation, so no pumpAndSettle.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('an empty chat opens on the booking recap', (tester) async {
    await tester.pumpWidget(_app(booking: _booking()));
    await _settle(tester);

    final card = find.byKey(const Key('chatBookingCard'));
    expect(card, findsOneWidget);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.textContaining(text));
    expect(inCard('Repassage à domicile'), findsOneWidget);
    expect(inCard('10:00'), findsOneWidget);
    expect(inCard('heure de Dakar'), findsOneWidget);
    expect(inCard('Mermoz'), findsOneWidget);
    expect(inCard('Deux chemises'), findsOneWidget);
    expect(inCard('Message vocal joint'), findsOneWidget);
    // The invitation to write stays under the recap.
    expect(find.text('Démarrez la conversation'), findsOneWidget);
  });

  testWidgets('the header names the service and the slot', (tester) async {
    await tester.pumpWidget(_app(booking: _booking()));
    await _settle(tester);

    final subtitle = tester.widget<Text>(
      find.byKey(const Key('chatHeaderSubtitle')),
    );
    expect(subtitle.data, contains('Repassage à domicile'));
    expect(subtitle.data, contains('10:00'));
  });

  testWidgets('the recap sits above the first message', (tester) async {
    await tester.pumpWidget(_app(booking: _booking(), messages: _messages(3)));
    await _settle(tester);
    // The thread opens at its end: go back to the top.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await _settle(tester);

    final card = find.byKey(const Key('chatBookingCard'));
    expect(card, findsOneWidget);
    expect(
      tester.getBottomLeft(card).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('message number 0')).dy),
    );
    expect(find.text('Démarrez la conversation'), findsNothing);
  });

  testWidgets('see booking opens the booking detail', (tester) async {
    await tester.pumpWidget(_app(booking: _booking()));
    await _settle(tester);

    await tester.tap(find.text('Voir la réservation'));
    await _settle(tester);
    expect(find.text('detail b_1'), findsOneWidget);
  });

  testWidgets('without a booking the chat keeps its plain empty state', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    expect(find.byKey(const Key('chatBookingCard')), findsNothing);
    expect(find.byKey(const Key('chatHeaderSubtitle')), findsNothing);
    expect(find.text('Démarrez la conversation'), findsOneWidget);
  });

  testWidgets('a cancelled booking leaves the chat read-only', (tester) async {
    await tester.pumpWidget(
      _app(
        booking: _booking().copyWith(status: BookingStatus.cancelled),
        messages: _messages(2),
      ),
    );
    await _settle(tester);

    expect(
      find.text('Réservation annulée. Conversation en lecture seule.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
  });
}
