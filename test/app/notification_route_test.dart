// Unit tests for notificationRouteForData — the rule that maps a push
// notification's FCM data payload to an in-app deep-link route.
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/app/notification_route.dart';

void main() {
  group('notificationRouteForData', () {
    test('routes to the chat when chatId is present', () {
      expect(
        notificationRouteForData({'type': 'new_message', 'chatId': 'c123'}),
        '/chat/c123',
      );
    });

    test('routes to the booking detail when only bookingId is present', () {
      expect(
        notificationRouteForData({
          'type': 'booking_requested',
          'bookingId': 'b9',
        }),
        '/bookings/b9',
      );
    });

    test('prefers the chat route when both ids are present', () {
      expect(
        notificationRouteForData({'chatId': 'c1', 'bookingId': 'b1'}),
        '/chat/c1',
      );
    });

    test('a listing or account notice opens the provider dashboard', () {
      for (final t in [
        'service_approved',
        'service_rejected',
        'provider_suspended',
      ]) {
        expect(notificationRouteForData({'type': t}), '/provider');
      }
      expect(
        notificationRouteForData({
          'type': 'service_approved',
          'bookingId': 'b1',
        }),
        '/bookings/b1',
      );
    });

    test('returns null when no recognizable target is present', () {
      expect(notificationRouteForData({'type': 'generic'}), isNull);
      expect(notificationRouteForData({}), isNull);
    });

    test('ignores empty-string ids', () {
      expect(notificationRouteForData({'chatId': '', 'bookingId': ''}), isNull);
      expect(
        notificationRouteForData({'chatId': '', 'bookingId': 'b2'}),
        '/bookings/b2',
      );
    });
  });

  group('isAlreadyOnScreen', () {
    const data = {'type': 'new_message', 'chatId': 'c1'};

    test('skips the banner of a message whose chat is open', () {
      expect(isAlreadyOnScreen(data, '/chat/c1'), isTrue);
    });

    test('keeps it for another chat or another screen', () {
      expect(isAlreadyOnScreen(data, '/chat/c2'), isFalse);
      expect(isAlreadyOnScreen(data, '/chats'), isFalse);
    });

    test('keeps every other kind of notification', () {
      expect(
        isAlreadyOnScreen({
          'type': 'booking_accepted',
          'chatId': 'c1',
        }, '/chat/c1'),
        isFalse,
      );
    });
  });
}
