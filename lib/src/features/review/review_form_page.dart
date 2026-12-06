import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/booking/booking_providers.dart';
import '../../application/review/review_providers.dart';
import '../../application/service/service_providers.dart';
import '../../application/user/public_profile_providers.dart';
import '../../domain/enums/booking_status.dart';
import '../../domain/enums/category_id.dart';
import '../../domain/enums/reviewer_role.dart';
import '../../domain/review/review_window.dart';
import '../shared/app_sheet.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the review form as a sheet over the booking; true once sent.
Future<bool> showReviewSheet(BuildContext context, String bookingId) async {
  final sent = await showAppSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ReviewFormPage(bookingId: bookingId, asSheet: true),
  );
  return sent == true;
}

/// The form to leave a bilateral review after a booking is done: a sheet
/// from the booking, a page from a notification link.
///
/// The page resolves the booking to determine reviewer/reviewee ids and role.
class ReviewFormPage extends ConsumerWidget {
  const ReviewFormPage({
    super.key,
    required this.bookingId,
    this.asSheet = false,
  });

  final String bookingId;
  final bool asSheet;

  Widget _state(BuildContext context, Widget body) {
    if (asSheet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Center(heightFactor: 1, child: body),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.reviewTitle)),
      body: Center(child: body),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final bookingAsync = ref.watch(bookingDetailProvider(bookingId));

    return bookingAsync.when(
      loading: () => _state(context, const CircularProgressIndicator()),
      error: (_, __) => _state(context, Text(l10n.reviewBookingNotFound)),
      data: (booking) {
        if (booking == null || booking.status != BookingStatus.done) {
          return _state(context, Text(l10n.reviewOnlyAfterDone));
        }
        if (!canReviewBooking(booking, DateTime.now())) {
          return _state(
            context,
            Text(l10n.reviewClosed, textAlign: TextAlign.center),
          );
        }

        final authState = ref.read(authNotifierProvider).valueOrNull;
        if (authState is! AuthAuthenticated) {
          return _state(context, const SizedBox.shrink());
        }

        final uid = authState.user.id;
        final isClient = uid == booking.customerId;
        final reviewerId = uid;
        final revieweeId = isClient ? booking.providerId : booking.customerId;
        final role = isClient ? ReviewerRole.client : ReviewerRole.provider;
        // Capture the service category so the review can be read in context.
        final service = ref
            .watch(serviceDetailProvider(booking.serviceId))
            .valueOrNull;
        final revieweeName = ref
            .watch(publicProfileByIdProvider(revieweeId))
            .valueOrNull
            ?.displayName
            .trim();

        return _ReviewForm(
          bookingId: bookingId,
          reviewerId: reviewerId,
          revieweeId: revieweeId,
          reviewerRole: role,
          categoryId: service?.categoryId,
          revieweeName: revieweeName,
          serviceTitle: service?.title,
          asSheet: asSheet,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Form widget
// ---------------------------------------------------------------------------

class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({
    required this.bookingId,
    required this.reviewerId,
    required this.revieweeId,
    required this.reviewerRole,
    required this.categoryId,
    required this.revieweeName,
    required this.serviceTitle,
    required this.asSheet,
  });

  final String bookingId;
  final String reviewerId;
  final String revieweeId;
  final ReviewerRole reviewerRole;
  final CategoryId? categoryId;
  final String? revieweeName;
  final String? serviceTitle;
  final bool asSheet;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  // No preset: a default score would bias every review upwards.
  int? _rating;
  final _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final rating = _rating;
    if (_submitting || rating == null) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(createReviewUseCaseProvider)
          .call(
            bookingId: widget.bookingId,
            reviewerId: widget.reviewerId,
            revieweeId: widget.revieweeId,
            reviewerRole: widget.reviewerRole,
            rating: rating,
            comment: _commentController.text,
            categoryId: widget.categoryId,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.reviewError),
            backgroundColor: context.oc.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final name = widget.revieweeName;
    // Says who is reviewed and for which service, so nobody rates blind.
    final headingLabel = (name != null && name.isNotEmpty)
        ? l10n.reviewAbout(name)
        : widget.reviewerRole == ReviewerRole.client
        ? l10n.reviewEvaluateProvider
        : l10n.reviewEvaluateClient;
    final label = text.labelMedium?.copyWith(
      color: oc.secondaryText,
      fontWeight: FontWeight.w600,
    );

    final heading = [
      Text(headingLabel, style: text.headlineSmall),
      if (widget.serviceTitle != null) ...[
        const SizedBox(height: 4),
        Text(
          widget.serviceTitle!,
          style: text.bodyMedium?.copyWith(color: oc.primaryText),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        l10n.reviewHelp,
        style: text.bodySmall?.copyWith(color: oc.secondaryText),
      ),
    ];

    final fields = [
      Text(l10n.reviewRating, style: label),
      const SizedBox(height: 12),
      _StarRating(
        value: _rating ?? 0,
        onChanged: (v) => setState(() => _rating = v),
      ),
      if (_rating == null) ...[
        const SizedBox(height: 8),
        Text(
          l10n.reviewRatingHint,
          style: text.bodySmall?.copyWith(color: oc.secondaryText),
        ),
      ],
      const SizedBox(height: 28),
      Text(l10n.reviewComment, style: label),
      const SizedBox(height: 8),
      TextField(
        key: const Key('review-comment'),
        controller: _commentController,
        minLines: 3,
        maxLines: 6,
        // The rules refuse a longer comment.
        maxLength: 1000,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: l10n.reviewCommentHint),
      ),
    ];

    final submit = ElevatedButton(
      onPressed: _submitting || _rating == null ? null : _submit,
      child: _submitting
          ? SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: oc.cardSurface,
              ),
            )
          : Text(l10n.reviewSubmit),
    );

    if (widget.asSheet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...heading,
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(top: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: fields,
                ),
              ),
            ),
            const SizedBox(height: 16),
            submit,
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(
        title: Text(l10n.reviewTitle),
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...heading,
            const SizedBox(height: 32),
            ...fields,
            const SizedBox(height: 32),
            SizedBox(width: double.infinity, child: submit),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Star rating widget
// ---------------------------------------------------------------------------

class _StarRating extends StatelessWidget {
  const _StarRating({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: List.generate(5, (i) {
        final filled = i < value;
        return Semantics(
          button: true,
          selected: filled,
          label: l10n.reviewStarLabel(i + 1),
          child: GestureDetector(
            onTap: () => onChanged(i + 1),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Icon(
                filled ? Icons.star_rounded : Icons.star_outline_rounded,
                size: 40,
                color: filled ? oc.star : oc.border,
              ),
            ),
          ),
        );
      }),
    );
  }
}
