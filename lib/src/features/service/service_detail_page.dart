import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/service/service_providers.dart';
import '../../application/user/user_providers.dart';
import '../../domain/enums/active_mode.dart';
import '../../application/user/public_profile_providers.dart';
import '../../domain/enums/category_id.dart';
import '../../domain/models/service.dart';
import '../shared/category_icon.dart';
import '../shared/service_price_label.dart';
import '../auth/auth_prompt.dart';
import '../booking/booking_request_sheet.dart';
import '../shared/app_logo.dart';
import '../shared/network_image.dart';
import '../shared/marketplace_disclaimer.dart';
import '../../application/review/review_providers.dart';
import '../shared/gender_icon.dart';
import '../shared/identity_trust_signal.dart';
import 'service_zones_map.dart';
import '../shared/user_avatar.dart';
import '../shared/app_sheet.dart';

class ServiceDetailPage extends ConsumerWidget {
  const ServiceDetailPage({
    super.key,
    required this.serviceId,
    this.autoOpenBooking = false,
  });

  final String serviceId;

  /// Set from `?book=1` when a visitor signed in from the booking gate. The
  /// booking sheet reopens by itself, so the account they just created does not
  /// cost them a second hunt for the button they already pressed.
  final bool autoOpenBooking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serviceAsync = ref.watch(serviceDetailProvider(serviceId));

    return serviceAsync.when(
      loading: () => const _ServiceDetailLoading(),
      error: (_, __) => _ServiceDetailError(
        onRetry: () => ref.invalidate(serviceDetailProvider(serviceId)),
      ),
      data: (service) {
        if (service == null) return const _ServiceDetailError();
        return _ServiceDetailContent(
          service: service,
          autoOpenBooking: autoOpenBooking,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Content
// ---------------------------------------------------------------------------

class _ServiceDetailContent extends ConsumerWidget {
  const _ServiceDetailContent({
    required this.service,
    this.autoOpenBooking = false,
  });

  final Service service;
  final bool autoOpenBooking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final uid = ref.watch(authNotifierProvider).valueOrNull is AuthAuthenticated
        ? (ref.watch(authNotifierProvider).valueOrNull as AuthAuthenticated)
              .user
              .id
        : null;
    final isOwner = uid != null && uid == service.providerId;
    final priceLabel = servicePriceLabel(service, l10n);

    return Scaffold(
      backgroundColor: oc.background,
      body: CustomScrollView(
        slivers: [
          // ---- Collapsible hero header ----
          SliverAppBar(
            expandedHeight: 240,
            pinned: true,
            backgroundColor: oc.background,
            leading: Padding(
              padding: const EdgeInsets.all(AppSpacing.s),
              child: CircleAvatar(
                radius: 24,
                backgroundColor: oc.surface.withValues(alpha: 0.9),
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  color: oc.primaryText,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              if (!isOwner)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.s),
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: oc.surface.withValues(alpha: 0.9),
                    child: IconButton(
                      tooltip: l10n.bookingReport,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        Icons.flag_outlined,
                        size: 18,
                        color: oc.primaryText,
                      ),
                      onPressed: () => uid == null
                          ? showAuthPrompt(
                              context,
                              reason: l10n.reportRequiresLogin,
                              redirect: AppRoutes.serviceDetail(service.id),
                            )
                          : context.push(
                              AppRoutes.report(type: 'service', id: service.id),
                            ),
                    ),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.none,
              background: _HeroGallery(
                photos: service.photos,
                fallback: _heroFallback(oc),
              ),
            ),
          ),

          // ---- Body ----
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                80,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category badge
                  _CategoryBadge(categoryId: service.categoryId),
                  const SizedBox(height: AppSpacing.m),

                  // Title
                  Text(
                    service.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.s),

                  // Price
                  Text(
                    priceLabel,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: oc.primary),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Provider info
                  _ProviderRow(providerId: service.providerId),
                  const SizedBox(height: AppSpacing.xl),

                  // Description
                  if (service.description != null &&
                      service.description!.isNotEmpty) ...[
                    Text(
                      l10n.serviceDescription,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.s),
                    _ExpandableText(text: service.description!),
                    const SizedBox(height: AppSpacing.xl),
                  ],

                  // Service zones
                  if (service.serviceZones.isNotEmpty) ...[
                    Text(
                      l10n.serviceZonesLabel,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.s),
                    ServiceZonesMap(zones: service.serviceZones),
                    const SizedBox(height: AppSpacing.s),
                    for (final zone in service.serviceZones)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: oc.secondaryText,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                zone.radiusKm > 0
                                    ? '${zone.label}, ${zone.radiusKm} km'
                                    : zone.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: oc.secondaryText),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),

      // ---- Sticky bottom bar ----
      bottomNavigationBar: isOwner
          ? _EditBottomBar(serviceId: service.id)
          : _BookingBottomBar(
              service: service,
              autoOpenBooking: autoOpenBooking,
            ),
    );
  }

  Widget _heroFallback(OutalmaColors oc) {
    return ColoredBox(
      color: oc.border,
      child: const Center(child: AppLogo(height: 100)),
    );
  }
}

// ---------------------------------------------------------------------------
// Hero gallery - swipeable photo carousel with page indicators
// ---------------------------------------------------------------------------

class _HeroGallery extends StatefulWidget {
  const _HeroGallery({required this.photos, required this.fallback});

  final List<String> photos;
  final Widget fallback;

  @override
  State<_HeroGallery> createState() => _HeroGalleryState();
}

class _HeroGalleryState extends State<_HeroGallery> {
  // viewportFraction < 1 lets the next photo peek in from the right - the
  // primary visual cue that the hero is swipeable (no text needed).
  final _controller = PageController(viewportFraction: 0.92);
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;

    // Empty state - no photos uploaded.
    if (photos.isEmpty) return widget.fallback;

    // Single photo - no carousel chrome needed.
    if (photos.length == 1) {
      return AppNetworkImage(
        url: photos.first,
        fit: BoxFit.cover,
        width: double.infinity,
        errorWidget: widget.fallback,
      );
    }

    final l10n = AppLocalizations.of(context)!;
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          label: l10n.servicePhotoCounter(_current + 1, photos.length),
          child: PageView.builder(
            controller: _controller,
            itemCount: photos.length,
            onPageChanged: (i) => setState(() => _current = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(right: 2),
              child: AppNetworkImage(
                url: photos[i],
                fit: BoxFit.cover,
                width: double.infinity,
                errorWidget: widget.fallback,
              ),
            ),
          ),
        ),
        // Page indicator dots - anchored to the bottom of the hero.
        Positioned(
          left: 0,
          right: 0,
          bottom: AppSpacing.m,
          child: _PageDots(count: photos.length, current: _current),
        ),
      ],
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    // A dark pill behind the dots guarantees contrast against any photo
    // (bright walls, tiles, sky) without per-background contrast math.
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppSpacing.radiusXLarge),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == current ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == current
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category badge
// ---------------------------------------------------------------------------

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.categoryId});

  final CategoryId categoryId;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: oc.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
      ),
      child: Text(
        categoryId.labelOf(l10n),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: oc.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Provider row
// ---------------------------------------------------------------------------

class _ProviderRow extends ConsumerWidget {
  const _ProviderRow({required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    // The public projection, NOT users/{uid}: this screen is reachable without
    // an account, and `users` is gated on signedIn(). The trust state still
    // comes from provider_trust (E1), and nothing else on this card needs the
    // provider profile: one document read less per provider shown.
    final user = ref.watch(publicProfileByIdProvider(providerId)).valueOrNull;

    return Semantics(
      label: '${user?.displayName ?? ''} - ${l10n.serviceViewProfile}',
      button: true,
      // The rating link inside is its own target. Without this the two can
      // merge into a single announced button, and the reviews become
      // unreachable to a screen reader (budget line A5).
      explicitChildNodes: true,
      child: InkWell(
        onTap: () => context.push(AppRoutes.providerProfile(providerId)),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.m),
          decoration: BoxDecoration(
            color: oc.cardSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
            border: Border.all(color: oc.border),
          ),
          child: Row(
            children: [
              UserAvatar(
                displayName: user?.displayName ?? '',
                photoPath: user?.photoPath,
                avatarId: user?.avatarId,
                radius: 22,
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.serviceProviderLabel,
                      style: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: oc.secondaryText),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user?.displayName ?? '-',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: oc.primaryText,
                                  fontWeight: FontWeight.w600,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Same pictogram as the catalogue card, same rule: a
                        // provider whose gender is unknown gets nothing here.
                        GenderIcon(gender: user?.gender, size: 16),
                        const SizedBox(width: 4),
                        // Beside the name, as a badge: the full mention used to
                        // sit under it and read "Identite non verifiee" by
                        // default, teaching every client that nobody is
                        // trustworthy. A trust signal is only ever positive, so
                        // this renders for a VERIFIED provider and for nobody
                        // else: no muted glyph stands in for the other states.
                        IdentityTrustSignal(
                          providerId: providerId,
                          style: TrustSignalStyle.badge,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // The rating was on the card and missing HERE, on the very
                    // screen where the client decides. It is its own tap
                    // target, 44 high, opening the reviews of this provider.
                    ProviderRatingLink(providerId: providerId),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    l10n.serviceViewProfile,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: oc.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: oc.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Expandable description text
// ---------------------------------------------------------------------------

class _ExpandableText extends StatefulWidget {
  const _ExpandableText({required this.text});

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;
  static const _maxLines = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _expanded ? null : _maxLines,
          overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: oc.secondaryText,
            height: 1.5,
          ),
        ),
        if (widget.text.length > 200) ...[
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            button: true,
            expanded: _expanded,
            label: _expanded ? l10n.seeLess : l10n.seeMore,
            excludeSemantics: true,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.s,
                  horizontal: AppSpacing.xs,
                ),
                child: Text(
                  _expanded ? l10n.seeLess : l10n.seeMore,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: oc.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Sticky booking bottom bar
// ---------------------------------------------------------------------------

class _BookingBottomBar extends ConsumerStatefulWidget {
  const _BookingBottomBar({
    required this.service,
    this.autoOpenBooking = false,
  });

  final Service service;
  final bool autoOpenBooking;

  @override
  ConsumerState<_BookingBottomBar> createState() => _BookingBottomBarState();
}

class _BookingBottomBarState extends ConsumerState<_BookingBottomBar> {
  @override
  void initState() {
    super.initState();
    // Resuming the intention the sign-in interrupted. This bar is built only
    // once the service has loaded, so by the first frame everything the sheet
    // needs is here. Guarded on auth: `?book=1` is just a query parameter, and
    // a visitor who abandoned the sign-in must not land on a booking form.
    if (widget.autoOpenBooking) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ref.read(authNotifierProvider).valueOrNull is AuthAuthenticated) {
          _openBookingSheet(context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.m,
        AppSpacing.xl,
        AppSpacing.m + bottomPadding,
      ),
      decoration: BoxDecoration(
        color: oc.cardSurface,
        border: Border(top: BorderSide(color: oc.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MarketplaceDisclaimer(dense: true),
          const SizedBox(height: AppSpacing.m),
          ElevatedButton(
            onPressed: () => _onBook(context),
            child: Text(l10n.serviceBook),
          ),
        ],
      ),
    );
  }

  /// The one gate on this screen. A visitor with no account gets the invitation
  /// sheet carrying a return path that reopens THIS booking, so the account is
  /// asked for at the moment it becomes necessary and not before.
  ///
  /// The button stays enabled and keeps its label: a disabled button, or one
  /// reading "Sign in to book", would tell a visitor the service is out of
  /// reach before they have read the price.
  void _onBook(BuildContext context) {
    final service = widget.service;
    if (ref.read(authNotifierProvider).valueOrNull is! AuthAuthenticated) {
      showAuthPrompt(
        context,
        reason: AppLocalizations.of(context)!.bookingRequiresLogin,
        redirect: Uri(
          path: AppRoutes.serviceDetail(service.id),
          queryParameters: {'book': '1'},
        ).toString(),
      );
      return;
    }
    _openBookingSheet(context);
  }

  void _openBookingSheet(BuildContext context) {
    final service = widget.service;
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      maxHeightFraction: sheetFractionTall,
      enableDrag: false,
      builder: (_) => BookingRequestSheet(
        serviceId: service.id,
        providerId: service.providerId,
        serviceTitle: service.title,
        serviceZones: service.serviceZones,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Owner edit bottom bar
// ---------------------------------------------------------------------------

class _EditBottomBar extends ConsumerWidget {
  const _EditBottomBar({required this.serviceId});

  final String serviceId;

  // Editing is a provider screen: switch first, or the router sends a client back home.
  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    if (ref.read(activeModeProvider) != ActiveMode.provider) {
      await ref
          .read(authNotifierProvider.notifier)
          .switchMode(ActiveMode.provider);
    }
    unawaited(router.push(AppRoutes.serviceEdit(serviceId)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.m,
        AppSpacing.xl,
        AppSpacing.m + bottomPadding,
      ),
      decoration: BoxDecoration(
        color: oc.cardSurface,
        border: Border(top: BorderSide(color: oc.border)),
      ),
      child: ElevatedButton.icon(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(l10n.serviceEditListing),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading state - animated shimmer skeleton
// ---------------------------------------------------------------------------

class _ServiceDetailLoading extends StatefulWidget {
  const _ServiceDetailLoading();

  @override
  State<_ServiceDetailLoading> createState() => _ServiceDetailLoadingState();
}

class _ServiceDetailLoadingState extends State<_ServiceDetailLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final shimmer = Color.lerp(oc.border, oc.surface, _anim.value)!;
        return Scaffold(
          backgroundColor: oc.background,
          appBar: AppBar(leading: const BackButton()),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 240, color: shimmer),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 16,
                      width: 80,
                      decoration: BoxDecoration(
                        color: shimmer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSmall,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    Container(
                      height: 24,
                      width: 200,
                      decoration: BoxDecoration(
                        color: shimmer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSmall,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Container(
                      height: 20,
                      width: 100,
                      decoration: BoxDecoration(
                        color: shimmer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Error state
// ---------------------------------------------------------------------------

class _ServiceDetailError extends StatelessWidget {
  const _ServiceDetailError({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 56, color: oc.icons),
              const SizedBox(height: AppSpacing.l),
              Text(
                l10n.serviceNotFound,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.s),
              if (onRetry != null)
                ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l10n.retry),
                )
              else
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.back),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The provider's rating, and a way into their reviews.
///
/// A tap target of its own (44 high, budget line A2) rather than a link nested
/// inside the "see profile" row, which would swallow it into one announced
/// button and leave the reviews unreachable to a screen reader.
@visibleForTesting
class ProviderRatingLink extends ConsumerWidget {
  const ProviderRatingLink({super.key, required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final async = ref.watch(providerRatingProvider(providerId));
    if (!async.hasValue) return const SizedBox(height: 44);
    final rating = async.value!;

    return Semantics(
      button: true,
      label: rating.isNew
          ? '${l10n.serviceSeeReviews}, ${l10n.ratingNew}'
          : '${l10n.serviceSeeReviews}, ${l10n.reviewsCount(rating.count)}',
      child: InkWell(
        onTap: () =>
            context.push(AppRoutes.userReviews(providerId, asProvider: true)),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Icon(
                rating.isNew ? Icons.star_border_rounded : Icons.star_rounded,
                size: 16,
                color: rating.isNew ? oc.secondaryText : oc.star,
              ),
              const SizedBox(width: 4),
              Text(
                rating.isNew
                    ? l10n.ratingNew
                    : '${rating.average!.toStringAsFixed(1)} '
                          '(${rating.count})',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: oc.secondaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              // Flexible: at 375 px the row shares its width with "Voir le
              // profil", and at a raised text scale it would overflow outright.
              Flexible(
                child: Text(
                  l10n.serviceSeeReviews,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: oc.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
