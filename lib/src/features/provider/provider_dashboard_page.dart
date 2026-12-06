import '../shared/network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_shell.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/identity/identity_verification_providers.dart';
import '../../application/provider/provider_providers.dart';
import '../../application/service/service_providers.dart';
import '../shared/service_price_label.dart';
import '../review/rating_summary.dart';
import '../shared/mode_badge.dart';
import '../../domain/enums/category_id.dart';
import '../../domain/enums/identity_status.dart';
import '../../domain/models/provider_profile.dart';
import '../shared/category_icon.dart';
import '../shared/user_avatar.dart';
import '../../domain/models/service.dart';
import '../shared/app_sheet.dart';
import '../shared/soft_top_edge.dart';
import '../shared/large_title_app_bar.dart';

class ProviderDashboardPage extends ConsumerWidget {
  const ProviderDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final profileAsync = ref.watch(currentProviderProfileProvider);
    final servicesAsync = ref.watch(providerServicesProvider);

    // Resolve the dashboard state with explicit priority: profile setup
    // first, then "create first service" if there are none, then the normal
    // services dashboard. Only the screen for the current state shows a
    // strong CTA - no competing primary actions (security review A.3).
    // Every provider is available by default. The hub card carries a self-
    // service availability toggle (Disponible/En pause) that hides the whole
    // catalogue at once; per-listing on/off lives on each service tile. Profile
    // details (bio / working hours) are edited via the hub's edit pencil.
    final profile = profileAsync.valueOrNull;
    // MVP defensive filter: only surface services whose category is part of the
    // MVP home-help pool. The service form already prevents creating anything
    // else, but legacy/off-MVP data must not leak into the provider's view.
    final visibleServices = (servicesAsync.valueOrNull ?? const <Service>[])
        .where((s) => s.categoryId.visibleInClientFilter)
        .toList();
    final servicesCount = visibleServices.length;

    return Scaffold(
      backgroundColor: oc.background,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          LargeTitleSliverAppBar(
            title: l10n.dashboardTitle,
            actions: const [ModeBadge(), BellIconButton(), SizedBox(width: 4)],
          ),
        ],
        body: SoftTopEdge(
          overlap: LargeTitleSliverAppBar.foldedHeight(context),
          child: CustomScrollView(
            slivers: [
              // Operational dashboard. No service yet : profile card +
              // create-first-service CTA.
              if (servicesCount == 0)
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      if (profile != null) _ProviderHubCard(profile: profile),
                      servicesAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(),
                        ),
                        error: (_, __) =>
                            _ErrorState(message: l10n.dashboardServicesError),
                        data: (_) => const _EmptyServices(),
                      ),
                    ],
                  ),
                )
              // Has services : profile card + stats + services list.
              else ...[
                if (profile != null)
                  SliverToBoxAdapter(child: _ProviderHubCard(profile: profile)),
                const SliverToBoxAdapter(child: _ProviderStatsRow()),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.xl,
                    AppSpacing.s,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.dashboardMyServices,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        // In the header rather than a floating button, which
                        // covered the switch of a service tile.
                        TextButton.icon(
                          key: const Key('dashboard-add-service'),
                          onPressed: () => context.push(AppRoutes.serviceNew),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          label: Text(l10n.dashboardAdd),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    0,
                    AppSpacing.xl,
                    AppSpacing.xxxl,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _ServiceTile(
                        service: visibleServices[i],
                        // When the provider is paused, every listing is hidden from
                        // clients regardless of its own published flag - reflect
                        // that on the tile so the hub/listing hierarchy is clear.
                        providerPaused: profile != null && !profile.active,
                      ),
                      childCount: servicesCount,
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profile card
// ---------------------------------------------------------------------------

/// "Mon activité" - the provider hub. Identity row (avatar + name + verified +
/// rating + edit) over an availability control: a pill toggle distinct from the
/// per-listing switches below. "Disponible" → listings visible & bookable;
/// "En pause" → the whole catalogue is hidden (non-destructive, instant resume).
class _ProviderHubCard extends ConsumerStatefulWidget {
  const _ProviderHubCard({required this.profile});

  final ProviderProfile profile;

  @override
  ConsumerState<_ProviderHubCard> createState() => _ProviderHubCardState();
}

class _ProviderHubCardState extends ConsumerState<_ProviderHubCard> {
  /// Optimistic availability - reflects the tap immediately, reverts on error.
  bool? _pending;

  @override
  void didUpdateWidget(covariant _ProviderHubCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pending != null && widget.profile.active == _pending) _pending = null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;

    final available = _pending ?? widget.profile.active;
    final auth = ref.watch(authNotifierProvider).valueOrNull;
    final appUser = auth is AuthAuthenticated ? auth.user : null;
    // D6-a/E7: the badge reflects the server-owned identity verdict on the
    // provider's own profile, not a verified phone number.
    final publishedCount =
        ref
            .watch(providerServicesProvider)
            .valueOrNull
            ?.where((s) => s.published && s.categoryId.visibleInClientFilter)
            .length ??
        0;
    // Toggling "Disponible" only makes sense once at least one listing is live.
    final canToggle = publishedCount > 0;
    final accent = available ? oc.success : oc.warning;

    // The state accent rings the WHOLE card instead of the 3px top strip it
    // used to paint. What blocked a per-side accent was a border whose sides
    // DIFFER, which Flutter refuses to combine with a borderRadius; a uniform
    // Border.all has never had that limitation, so the strip was a workaround
    // that ended up reading as a decorative tab rather than as a state.
    // alpha 0.55: at full saturation a 1.5px ring of `success` around the hero
    // card of the page competes with the availability pill and the CTA; muted
    // to 0.55 over cardSurface it lands on #73CEB5 (light) / #278458 (dark),
    // still unmistakably the state colour next to the #CDD8DE / #2B323D
    // neutral border, but "legerement" as asked.
    // canToggle false keeps the previous behaviour exactly (the strip was
    // transparent then): no accent at all, the card falls back to oc.border at
    // the 1px every other card on this page uses.
    final borderWidth = canToggle ? 1.5 : 1.0;
    final borderColor = canToggle ? accent.withValues(alpha: 0.55) : oc.border;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Container(
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        // A border insets its child, so the clip radius has to be the OUTER
        // radius minus the border width, otherwise the rows paint into the
        // ring at the corners and fray it.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16 - borderWidth),
          child: Column(
            children: [
              // Row 1 - identity. The whole row opens the profile editor (like
              // tapping a service tile), the pencil is just the affordance.
              Semantics(
                button: true,
                label: l10n.hubEditProfile,
                child: InkWell(
                  onTap: () =>
                      GoRouter.of(context).push(AppRoutes.providerOnboarding),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
                    child: Row(
                      children: [
                        UserAvatar(
                          displayName: appUser?.displayName ?? '',
                          photoPath: appUser?.photoPath,
                          avatarId: appUser?.avatarId,
                          radius: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      (appUser?.displayName.isNotEmpty ?? false)
                                          ? appUser!.displayName
                                          : l10n.hubFallbackName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              // explainBasis, even with no list underneath: on
                              // the current catalogue 13 of the 15 rated
                              // providers read "Nouveau" about THEMSELVES here,
                              // and a bare floor on your own dashboard reads as
                              // a verdict with no explanation.
                              RatingSummary(
                                userId: widget.profile.uid,
                                source: RatingSource.provider,
                                explainBasis: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: oc.secondaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(height: 1, color: oc.border),
              // Row 2 - availability (the whole row is the tap target)
              Semantics(
                button: canToggle,
                label: available ? l10n.hubSemanticsOn : l10n.hubSemanticsOff,
                child: InkWell(
                  onTap: canToggle
                      ? () => _onToggle(available, publishedCount)
                      : null,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.storefront_rounded,
                          size: 22,
                          color: canToggle ? accent : oc.secondaryText,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                available ? l10n.hubAvailable : l10n.hubPaused,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: canToggle
                                          ? accent
                                          : oc.secondaryText,
                                    ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                canToggle
                                    ? (available
                                          ? l10n.hubAvailableSub
                                          : l10n.hubPausedSub)
                                    : l10n.hubNoServicesHint,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: oc.secondaryText),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AvailabilityPill(
                          available: available,
                          enabled: canToggle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Divider(height: 1, color: oc.border),
              // Row 3: identity verification (E6). The whole row opens the
              // status/entry screen; it carries the current state at a glance.
              _IdentityHubLine(
                onOpen: () =>
                    GoRouter.of(context).push(AppRoutes.identityStatus),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onToggle(bool currentlyAvailable, int publishedCount) async {
    if (currentlyAvailable) {
      final confirmed = await _showPauseSheet(publishedCount);
      if (confirmed != true) return;
      await _apply(false);
    } else {
      await _apply(true);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final oc = context.oc;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.hubResumed)),
              ],
            ),
            backgroundColor: oc.success,
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  Future<void> _apply(bool value) async {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _pending = value);
    try {
      await ref
          .read(providerRepositoryProvider)
          .setActive(widget.profile.uid, value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending = null);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.hubToggleError), backgroundColor: oc.error),
      );
    }
  }

  Future<bool?> _showPauseSheet(int count) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return showAppSheet<bool>(
      context: context,
      useSafeArea: false,
      showDragHandle: true,
      // isScrollControlled drops the SDK's 9/16 cap: with a keyboard open the
      // usable height goes from 84 px to 667 - 291 = 376 px on a 375x667
      // device, which fits this sheet's own ~289 px.
      isScrollControlled: true,
      // The drag handle sits outside this builder, so the whole body may
      // scroll. It stays the safety net for what 376 px still does not fit
      // (a taller keyboard, a large text scale): a fixed Column would
      // overflow instead.
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.storefront_rounded, size: 48, color: oc.warning),
                const SizedBox(height: 16),
                Text(
                  l10n.hubPauseTitle,
                  style: Theme.of(ctx).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  count > 0
                      ? l10n.hubPauseBody(count)
                      : l10n.hubPauseBodyNoCount,
                  style: Theme.of(
                    ctx,
                  ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: oc.warning,
                      foregroundColor: context.oc.onFill,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(l10n.hubPauseCta),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom availability pill - deliberately NOT a [Switch], so a provider never
/// confuses this whole-account control with the per-listing switches below.
class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({required this.available, required this.enabled});

  final bool available;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final track = !enabled
        ? oc.border
        : available
        ? oc.success
        : oc.warning.withValues(alpha: 0.28);
    return Container(
      width: 72,
      height: 36,
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(18),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        alignment: available ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Icon(
              available ? Icons.storefront_rounded : Icons.pause_rounded,
              size: 16,
              color: !enabled
                  ? oc.secondaryText
                  : available
                  ? oc.success
                  : oc.warning,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Service tile
// ---------------------------------------------------------------------------

class _ServiceTile extends ConsumerStatefulWidget {
  const _ServiceTile({required this.service, this.providerPaused = false});

  final Service service;

  /// When the provider is "En pause", every listing is hidden from clients
  /// regardless of its own `published` flag - the footer reflects that.
  final bool providerPaused;

  @override
  ConsumerState<_ServiceTile> createState() => _ServiceTileState();
}

class _ServiceTileState extends ConsumerState<_ServiceTile> {
  /// Optimistic published state: the value the provider just requested, held
  /// until the Firestore stream catches up (often slow on Senegal networks).
  /// `null` means "track the source of truth".
  bool? _pending;

  @override
  void didUpdateWidget(covariant _ServiceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Stream has caught up to our optimistic value - stop overriding it.
    if (_pending != null && widget.service.published == _pending) {
      _pending = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    final priceLabel = servicePriceLabel(service, l10n);
    // A rejected/pending service can't be toggled live by the provider - the
    // moderation flow governs it.
    final moderationLocked =
        service.status == 'rejected' || service.status == 'pending_review';
    final published = _pending ?? service.published;

    // A Material, not a coloured DecoratedBox, so the ListTile ripple shows.
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: oc.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: oc.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: service.photos.isNotEmpty
                      ? AppNetworkImage(
                          url: service.photos.first,
                          fit: BoxFit.cover,
                          errorWidget: _iconFallback(oc),
                        )
                      : _iconFallback(oc),
                ),
              ),
              title: Text(
                service.title,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Row(
                children: [
                  Flexible(
                    child: Text(
                      priceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: oc.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _CategoryChip(categoryId: service.categoryId),
                  ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Only moderation states (pending/rejected) - the active/
                  // inactive state is the toggle below.
                  _ServiceStatusBadge(service: service),
                  Icon(Icons.chevron_right_rounded, color: oc.icons, size: 20),
                ],
              ),
              onTap: () => context.push(AppRoutes.serviceEdit(service.id)),
            ),
            // On/off footer - status (dot + label) on the left, control on the
            // right. Hidden entirely under moderation: the trailing badge already
            // explains why, and a disabled switch reads as "broken". No divider -
            // this is a light footer of the same card, not a separate section.
            if (!moderationLocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Paused → a pause icon (not a colour-only dot) so the
                        // state reads without relying on colour alone.
                        if (widget.providerPaused)
                          Icon(
                            Icons.pause_circle_outline,
                            size: 14,
                            color: oc.warning,
                          )
                        else
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: published ? oc.success : oc.border,
                            ),
                          ),
                        const SizedBox(width: 6),
                        Text(
                          widget.providerPaused
                              ? l10n.serviceMaskedPaused
                              : published
                              ? l10n.serviceActive
                              : l10n.serviceInactive,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: widget.providerPaused
                                    ? oc.warning
                                    : published
                                    ? oc.success
                                    : oc.secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                    Semantics(
                      label: published
                          ? l10n.serviceToggleDeactivate(service.title)
                          : l10n.serviceToggleActivate(service.title),
                      // Disabled while the whole profile is paused - a live-looking
                      // switch that does nothing visible to clients would confuse.
                      child: Switch(
                        value: published,
                        onChanged: widget.providerPaused
                            ? null
                            : (v) => _setPublished(v),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _setPublished(bool value) async {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final messenger = ScaffoldMessenger.of(context);
    // Reflect the choice immediately; revert if the write fails.
    setState(() => _pending = value);
    try {
      await ref
          .read(serviceRepositoryProvider)
          .update(
            widget.service.copyWith(
              published: value,
              updatedAt: DateTime.now(),
            ),
          );
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending = null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.serviceFormSaveError),
          backgroundColor: oc.error,
        ),
      );
    }
  }

  Widget _iconFallback(OutalmaColors oc) {
    return ColoredBox(
      color: oc.primary.withValues(alpha: 0.08),
      child: Icon(
        _categoryIcon(widget.service.categoryId),
        size: 22,
        color: oc.primary,
      ),
    );
  }

  IconData _categoryIcon(CategoryId categoryId) => categoryId.icon;
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.categoryId});

  final CategoryId categoryId;

  static Map<CategoryId, String> get _labels => {
    for (final c in CategoryId.values) c: c.label,
  };

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: oc.border,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        _labels[categoryId] ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: oc.secondaryText),
      ),
    );
  }
}

/// Effective service state for the provider: combines the moderation [status]
/// (server-managed) with the [published] flag. Icon + colour so the state reads
/// without relying on text alone.
class _ServiceStatusBadge extends StatelessWidget {
  const _ServiceStatusBadge({required this.service});

  final Service service;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;

    // Only the moderation states need a badge - the live/offline state is shown
    // by the activate/deactivate toggle on the card.
    final (label, color, icon) = switch (service.status) {
      'rejected' => (l10n.serviceStatusRejected, oc.error, Icons.block_rounded),
      'pending_review' => (
        l10n.serviceStatusPending,
        oc.warning,
        Icons.hourglass_top_rounded,
      ),
      _ => (null, oc.secondaryText, Icons.circle),
    };
    if (label == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty + error states
// ---------------------------------------------------------------------------

class _EmptyServices extends StatelessWidget {
  const _EmptyServices();
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.add_box_outlined, size: 56, color: oc.icons),
            const SizedBox(height: 16),
            Text(
              l10n.serviceEmptyTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.serviceEmptyBody,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => GoRouter.of(context).push(AppRoutes.serviceNew),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.serviceCreate),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends ConsumerWidget {
  const _ErrorState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_outlined, size: 40, color: oc.icons),
            const SizedBox(height: AppSpacing.m),
            Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.m),
            TextButton(
              onPressed: () {
                ref.invalidate(currentProviderProfileProvider);
                ref.invalidate(providerServicesProvider);
              },
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider stats row (B.5) - KPIs for the provider dashboard.
// ---------------------------------------------------------------------------

class _ProviderStatsRow extends ConsumerWidget {
  const _ProviderStatsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    // Watch the AsyncValue (M3): while the history loads or if it errors, show a
    // skeleton or an error+retry rather than "0 / 0 / -", which reads as a real
    // "no activity" and is simply wrong when the numbers just have not arrived.
    final statsAsync = ref.watch(providerStatsAsyncProvider);

    Widget tile({
      required IconData icon,
      required Widget value,
      required String label,
    }) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: oc.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: oc.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: oc.primary),
              const SizedBox(height: 6),
              SizedBox(
                height: 28,
                child: Align(alignment: Alignment.centerLeft, child: value),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
    }

    Widget valueText(String v) => Text(
      v,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    // A muted placeholder bar for the loading state, so the tile has a shape but
    // no misleading number.
    Widget skeleton() => Container(
      width: 32,
      height: 18,
      decoration: BoxDecoration(
        color: oc.secondaryText.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
    );

    final content = statsAsync.when(
      loading: () => Row(
        children: [
          tile(
            icon: Icons.event_available_rounded,
            value: skeleton(),
            label: l10n.dashboardStatsUpcomingWeek,
          ),
          const SizedBox(width: AppSpacing.s),
          tile(
            icon: Icons.calendar_today_outlined,
            value: skeleton(),
            label: l10n.dashboardStatsThisMonth,
          ),
          const SizedBox(width: AppSpacing.s),
          tile(
            icon: Icons.check_circle_outline_rounded,
            value: skeleton(),
            label: l10n.dashboardStatsAcceptanceRate,
          ),
        ],
      ),
      error: (_, __) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: oc.border),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: oc.icons),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.errorGeneral,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(providerBookingHistoryProvider),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
      data: (stats) {
        final r = stats.acceptanceRate;
        final acceptance = r == null ? '-' : '${(r * 100).round()}%';
        return Row(
          children: [
            tile(
              icon: Icons.event_available_rounded,
              value: valueText('${stats.upcomingThisWeek}'),
              label: l10n.dashboardStatsUpcomingWeek,
            ),
            const SizedBox(width: AppSpacing.s),
            tile(
              icon: Icons.calendar_today_outlined,
              value: valueText('${stats.bookingsThisMonth}'),
              label: l10n.dashboardStatsThisMonth,
            ),
            const SizedBox(width: AppSpacing.s),
            tile(
              icon: Icons.check_circle_outline_rounded,
              value: valueText(acceptance),
              label: l10n.dashboardStatsAcceptanceRate,
            ),
          ],
        );
      },
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.l,
        AppSpacing.xl,
        0,
      ),
      child: content,
    );
  }
}

/// Third hub line: the identity verification entry (E6).
///
/// It watches the public trust projection for a state at a glance (verified,
/// under way, or not verified) and routes to the full status screen for the
/// story the projection cannot carry. Loading and read errors collapse to a
/// neutral "verify" affordance rather than a false negative: the same failure
/// mode the trust signal uses (design section 2).
class _IdentityHubLine extends ConsumerWidget {
  const _IdentityHubLine({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    // Read the provider's OWN private file (M7), not the public trust projection:
    // the projection collapses rejected/revoked to "not started", so on their own
    // hub a refused provider would see the neutral "verify" CTA with no signal
    // that action is required. The private record distinguishes those states.
    final record = ref.watch(myIdentityVerificationProvider).valueOrNull;
    final status = record?.status ?? IdentityStatus.none;

    final IconData icon;
    final Color accent;
    final String label;
    final String subtitle;
    switch (status) {
      case IdentityStatus.approved:
        icon = Icons.verified_rounded;
        accent = oc.trustVerifiedText;
        label = l10n.trustVerifiedLabel;
        subtitle = l10n.hubIdentityVerifiedSub;
      case IdentityStatus.pending:
        icon = Icons.schedule_rounded;
        accent = oc.trustPendingText;
        label = l10n.trustPendingLabel;
        subtitle = l10n.hubIdentityPendingSub;
      case IdentityStatus.rejected:
        icon = Icons.error_outline;
        accent = oc.trustRejectedText;
        label = l10n.identityStatusRejectedTitle;
        subtitle = l10n.hubIdentityActionRequiredSub;
      case IdentityStatus.revoked:
        icon = Icons.error_outline;
        accent = oc.trustRejectedText;
        label = l10n.identityStatusRevokedTitle;
        subtitle = l10n.hubIdentityActionRequiredSub;
      case IdentityStatus.none:
        // Not a state, an INVITATION, and the glyph has to say so. The shield
        // is the reward of this flow (it is the badge a verified profile
        // wears), so drawing it greyed out here announced a verdict: "your
        // badge is off". Same reason the client surfaces show no badge at all
        // until the identity is verified (decided 01/09). The ID-card glyph
        // names what the provider is being asked to SUPPLY rather than what
        // they have not earned, and it is already the icon of the capture flow
        // this row opens (identity_guide_page, identity_capture_widgets), so
        // the row and its destination read as one action.
        // oc.primary and not secondaryText: grey is this card's disabled and
        // metadata colour, and it is what made the row read as an extinguished
        // badge. primary is the app's action colour (#1B3A4B light, #6FE8CC
        // dark) and carries no trust semantics, unlike the trust* colours
        // which would falsely suggest a verdict has been reached.
        // The icon slot itself is kept: the storefront row above aligns its
        // text at 48px (22px icon + 10px gap + 16px padding), and dropping the
        // glyph would pull this text back to 16px and break the card.
        icon = Icons.badge_outlined;
        accent = oc.primary;
        label = l10n.hubIdentityVerifyCta;
        subtitle = l10n.hubIdentityVerifySub;
    }

    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onOpen,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Label in primaryText, accent lives in the icon only
                    // (design section 3): the coloured-label grammar fails A1.
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: oc.primaryText,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: oc.secondaryText),
            ],
          ),
        ),
      ),
    );
  }
}
