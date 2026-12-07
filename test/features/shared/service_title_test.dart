import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/l10n/app_localizations.dart';
import 'package:outalma_app/src/domain/enums/booking_status.dart';
import 'package:outalma_app/src/domain/enums/category_id.dart';
import 'package:outalma_app/src/domain/enums/price_type.dart';
import 'package:outalma_app/src/domain/models/booking.dart';
import 'package:outalma_app/src/domain/models/service.dart';
import 'package:outalma_app/src/features/shared/service_title.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));
  final service = Service(
    id: 's1',
    providerId: 'p1',
    categoryId: CategoryId.menage,
    title: 'Ménage complet',
    photos: const [],
    priceType: PriceType.hourly,
    price: 2500,
    published: true,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  test('a listing that exists shows its title', () {
    expect(AsyncValue<Service?>.data(service).titleOr(l10n), 'Ménage complet');
  });

  test('a deleted listing says so instead of a blank', () {
    expect(
      const AsyncValue<Service?>.data(null).titleOr(l10n),
      'Annonce supprimée',
    );
  });

  test('a listing still loading is not called deleted', () {
    expect(const AsyncValue<Service?>.loading().titleOr(l10n), '---');
  });

  Booking cancelled(String by, String reason) => Booking(
    id: 'b1',
    customerId: 'c1',
    providerId: 'p1',
    serviceId: 's1',
    status: BookingStatus.cancelled,
    requestMessage: '',
    createdAt: DateTime.utc(2026),
    cancelledBy: by,
    cancelReason: reason,
  );

  test('only a system cancellation for a removed listing reads as one', () {
    expect(cancelled('system', 'service_removed').serviceRemoved, isTrue);
    expect(cancelled('system', 'service_removed').expired, isFalse);
    expect(cancelled('c1', 'service_removed').serviceRemoved, isFalse);
    expect(cancelled('system', 'expired').serviceRemoved, isFalse);
  });
}
