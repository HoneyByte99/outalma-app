import 'package:flutter_test/flutter_test.dart';
import 'package:outalma_app/src/domain/enums/reviewer_role.dart';
import 'package:outalma_app/src/domain/models/review.dart';
import 'package:outalma_app/src/domain/review/review_roles.dart';

Review _r(String id, ReviewerRole role) => Review(
  id: id,
  bookingId: 'b$id',
  reviewerId: 'x',
  revieweeId: 'me',
  reviewerRole: role,
  rating: 5,
  createdAt: DateTime.utc(2026, 1, 1),
);

void main() {
  final received = [
    _r('1', ReviewerRole.client),
    _r('2', ReviewerRole.provider),
    _r('3', ReviewerRole.client),
  ];

  test('as a provider: only what clients wrote', () {
    expect(reviewsReceivedAs(received, asProvider: true).map((r) => r.id), [
      '1',
      '3',
    ]);
  });

  test('as a client: only what providers wrote', () {
    expect(reviewsReceivedAs(received, asProvider: false).map((r) => r.id), [
      '2',
    ]);
  });
}
