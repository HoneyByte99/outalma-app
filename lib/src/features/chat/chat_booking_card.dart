import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/service/service_providers.dart';
import '../../domain/models/booking.dart';
import '../shared/service_title.dart';
import '../shared/schedule_label.dart';

/// Recap of the booking a chat belongs to, at the head of the thread, so the
/// conversation opens on what was asked, when and where.
class ChatBookingCard extends ConsumerWidget {
  const ChatBookingCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final serviceTitle = ref
        .watch(serviceDetailProvider(booking.serviceId))
        .titleOrNull(AppLocalizations.of(context)!);
    final address = booking.addressSnapshot?['address'] as String?;
    final message = booking.requestMessage.trim();
    final hasVoice =
        booking.audioMessageUrl != null && booking.audioMessageUrl!.isNotEmpty;

    return Container(
      key: const Key('chatBookingCard'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        color: oc.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: oc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.chatBookingCardLabel,
            style: text.labelMedium?.copyWith(
              color: oc.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (serviceTitle != null) ...[
            const SizedBox(height: 4),
            Text(
              serviceTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleSmall?.copyWith(
                color: oc.primaryText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (booking.scheduledAt != null) ...[
            const SizedBox(height: 10),
            _Line(
              icon: Icons.calendar_today_outlined,
              label: formatSchedule(
                booking.scheduledAt!,
                locale,
                l10n.serviceTimeZoneHint,
              ),
            ),
          ],
          if (address != null && address.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Line(icon: Icons.location_on_outlined, label: address),
          ],
          if (message.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: oc.primary.withValues(alpha: 0.4),
                    width: 3,
                  ),
                ),
              ),
              child: Text(
                message,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(
                  color: oc.primaryText,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if (hasVoice) ...[
            const SizedBox(height: 8),
            _Line(
              icon: Icons.mic_none_rounded,
              label: l10n.chatBookingVoiceAttached,
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () =>
                  context.push(AppRoutes.bookingDeepLink(booking.id)),
              child: Text(l10n.chatBookingSeeDetails),
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: oc.icons),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
          ),
        ),
      ],
    );
  }
}
