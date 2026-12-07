// Regression 2026-12-07: a tap on a notification of the other mode left the
// user on that mode's home instead of the message.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:outalma_app/src/app/notification_open.dart';
import 'package:outalma_app/src/domain/enums/active_mode.dart';

void main() {
  late ValueNotifier<ActiveMode> mode;
  late GoRouter router;

  Widget page(String name) => Scaffold(body: Text(name));

  Future<void> pumpApp(WidgetTester tester) async {
    mode = ValueNotifier(ActiveMode.client);
    // Same rule as the app: a mode's home is swapped for the other's on switch.
    router = GoRouter(
      initialLocation: '/home',
      refreshListenable: mode,
      redirect: (_, state) {
        final loc = state.matchedLocation;
        final home = mode.value == ActiveMode.provider ? '/provider' : '/home';
        return (loc == '/home' || loc == '/provider') && loc != home
            ? home
            : null;
      },
      routes: [
        GoRoute(path: '/home', builder: (_, __) => page('home')),
        GoRoute(path: '/provider', builder: (_, __) => page('provider')),
        GoRoute(
          path: '/notifications',
          builder: (_, __) => page('notifications'),
        ),
        GoRoute(
          path: '/chat/:id',
          builder: (_, s) => page('chat ${s.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/booking/:id',
          builder: (_, s) => page('booking ${s.pathParameters['id']}'),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    unawaited(router.push('/notifications'));
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester,
    Map<String, dynamic> data, {
    bool exists = true,
    void Function()? onGone,
  }) async {
    final done = openNotificationTarget(
      router: router,
      data: data,
      currentMode: mode.value,
      switchMode: (m) async => mode.value = m,
      targetExists: () async => exists,
      onGone: onGone ?? () {},
      settle: Duration.zero,
    );
    await tester.pumpAndSettle();
    await done;
    await tester.pumpAndSettle();
  }

  testWidgets('a message for the other mode opens the conversation', (
    tester,
  ) async {
    await pumpApp(tester);
    await open(tester, {
      'type': 'new_message',
      'chatId': 'c1',
      'audience': 'provider',
    });
    expect(mode.value, ActiveMode.provider);
    expect(find.text('chat c1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('provider'), findsOneWidget);
  });

  testWidgets('a booking request opens the booking, not a client tab', (
    tester,
  ) async {
    await pumpApp(tester);
    await open(tester, {
      'type': 'booking_requested',
      'bookingId': 'b1',
      'audience': 'provider',
    });
    expect(find.text('booking b1'), findsOneWidget);
  });

  testWidgets('a message in the current mode stacks on the list', (
    tester,
  ) async {
    await pumpApp(tester);
    await open(tester, {
      'type': 'new_message',
      'chatId': 'c2',
      'audience': 'client',
    });
    expect(find.text('chat c2'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('notifications'), findsOneWidget);
  });

  testWidgets('a target that is gone neither moves nor switches mode', (
    tester,
  ) async {
    await pumpApp(tester);
    var gone = false;
    await open(
      tester,
      {'type': 'new_message', 'chatId': 'c3', 'audience': 'provider'},
      exists: false,
      onGone: () => gone = true,
    );
    expect(gone, isTrue);
    expect(mode.value, ActiveMode.client);
    expect(find.text('notifications'), findsOneWidget);
  });
}
