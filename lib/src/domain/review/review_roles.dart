import '../enums/reviewer_role.dart';
import '../models/review.dart';

/// Reviews a user received in one role only: as a provider they are written by
/// clients, as a client by providers. One account works in both modes, and a
/// good provider is not thereby a good client. The rules make reviewerRole
/// match the author's side of the booking; a historical review without one
/// reads as written by a client.
List<Review> reviewsReceivedAs(
  Iterable<Review> reviews, {
  required bool asProvider,
}) {
  final author = asProvider ? ReviewerRole.client : ReviewerRole.provider;
  return reviews.where((r) => r.reviewerRole == author).toList();
}
