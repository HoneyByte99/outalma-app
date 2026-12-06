import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/auth/auth_providers.dart';
import '../../application/auth/auth_state.dart';
import '../../application/home/location_providers.dart';
import '../../application/review/review_providers.dart';
import '../../application/service/service_providers.dart';
import '../../application/user/public_profile_providers.dart';
import '../../application/user/user_providers.dart';
import '../shared/soft_top_edge.dart';
import '../shared/current_position_messages.dart';
import '../shared/service_location_label.dart';
import '../shared/service_price_label.dart';
import '../../data/services/geocoding_service.dart';
import '../../data/services/saved_locations_service.dart';
import '../../domain/enums/active_mode.dart';
import '../../domain/enums/category_id.dart';
import '../../domain/utils/current_position.dart';
import '../auth/email_verification_banner.dart';
import '../../domain/models/service.dart';
import '../../domain/utils/distance.dart';
import '../../app/app_spacing.dart';
import '../shared/category_icon.dart';
import '../shared/category_filter_bar.dart';
import '../shared/gender_icon.dart';
import '../shared/identity_trust_signal.dart';
import '../shared/scroll_safe_center.dart';
import '../shared/empty_state_view.dart';
import '../shared/mode_badge.dart';
import '../shared/network_image.dart';
import '../shared/user_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../domain/utils/text_search.dart';
import '../shared/app_sheet.dart';

// ---------------------------------------------------------------------------
// Filter state - local to this page subtree
// ---------------------------------------------------------------------------

final _selectedCategoryProvider = StateProvider<CategoryId?>((ref) => null);
final _searchQueryProvider = StateProvider<String>((ref) => '');

bool _serviceMatchesLocation(Service service, LocationFilter filter) {
  for (final zone in service.serviceZones) {
    if (zone.latitude == 0 && zone.longitude == 0) continue;
    final dist = haversineKm(
      filter.lat,
      filter.lng,
      zone.latitude,
      zone.longitude,
    );
    if (dist <= filter.radiusKm + zone.radiusKm) return true;
  }
  return false;
}

// ---------------------------------------------------------------------------
// HomePage
// ---------------------------------------------------------------------------

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with SingleTickerProviderStateMixin {
  /// Focus of the search field. While it has focus the greeting and the email
  /// banner fold away to give the results grid room: the keyboard squeezes
  /// the grid to ~130 px on a small phone. Focus rather than the keyboard
  /// inset, because this page sits inside AppShell's Scaffold body, where
  /// the bottom inset is already removed from the MediaQuery.
  final _searchFocus = FocusNode();

  /// How long the greeting takes to fold away. Deliberately shorter than the
  /// ~250 ms the keyboard takes to slide in: the room has to be there before
  /// the keyboard finishes covering the grid, or the user sees the grid
  /// squeezed for a beat and then jump.
  static const _greetingFoldDuration = Duration(milliseconds: 150);

  /// How much of the search bar shows above the categories: like the tab bar, it leaves on scroll down and comes back on scroll up.
  late final _searchReveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  /// Height of the search bar, measured once laid out.
  double _searchHeight = 62;

  final _outer = ScrollController();

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_keepSearchWhileFocused);
    _searchReveal.addStatusListener(_settleFade);
  }

  @override
  void dispose() {
    _searchFocus.removeListener(_keepSearchWhileFocused);
    _searchFocus.dispose();
    _searchReveal.dispose();
    _outer.dispose();
    super.dispose();
  }

  void _keepSearchWhileFocused() {
    if (_searchFocus.hasFocus) _searchReveal.forward();
  }

  /// The fade reads the scroll extent of the frame before: once more after the search settles.
  void _settleFade(AnimationStatus status) {
    if (status.isAnimating) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// How much of the grid the pinned header covers. Once folded the header
  /// covers it all; when the search comes back the grid is pushed down instead.
  double _headerCover(double extent) {
    if (!_outer.hasClients) return extent;
    final p = _outer.position;
    if (!p.hasContentDimensions) return extent;
    return (extent - (p.maxScrollExtent - p.pixels)).clamp(0.0, extent);
  }

  void _onSearchHeight(double height) {
    if (mounted && height != _searchHeight) {
      setState(() => _searchHeight = height);
    }
  }

  bool _onScroll(ScrollUpdateNotification n) {
    final delta = n.scrollDelta ?? 0;
    // Only the finger counts: a bounce back from the bottom must not bring the bar.
    if (n.dragDetails == null ||
        delta == 0 ||
        n.metrics.axis != Axis.vertical ||
        n.metrics.outOfRange ||
        _searchFocus.hasFocus) {
      return false;
    }
    // The grid moves down only once the greeting is gone.
    if (delta > 0 && n.depth == 1 && n.metrics.pixels > 0) {
      _searchReveal.reverse();
    } else if (delta < 0) {
      _searchReveal.forward();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final isAuthenticated = authState is AuthAuthenticated;
    final displayName = isAuthenticated ? authState.user.displayName : '';

    return Scaffold(
      backgroundColor: oc.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: const _LocationPill(),
        // A visitor with no account has no mode to switch and no notifications
        // to read. Offering the client/provider toggle would advertise a
        // provider mode they cannot enter, and the bell would badge a private
        // collection they cannot query: a sign-in entry replaces both.
        actions: isAuthenticated
            ? const [ModeBadge(), BellIconButton(), SizedBox(width: 4)]
            : const [_GuestSignInAction(), SizedBox(width: 4)],
      ),
      // The greeting scrolls away with the grid, as under an iOS large title; search and categories stay pinned.
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: _onScroll,
        child: ListenableBuilder(
          listenable: Listenable.merge([_searchReveal, _outer]),
          builder: (context, _) => _scrollView(
            context,
            isAuthenticated: isAuthenticated,
            displayName: displayName,
          ),
        ),
      ),
    );
  }

  Widget _scrollView(
    BuildContext context, {
    required bool isAuthenticated,
    required String displayName,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final header = _PinnedSearchAndCategories(
      background: oc.background,
      searchHeight: _searchHeight,
      reveal: Curves.easeOut.transform(_searchReveal.value),
      search: _ReportHeight(
        onHeight: _onSearchHeight,
        child: _SearchBar(focusNode: _searchFocus),
      ),
    );
    return NestedScrollView(
      controller: _outer,
      headerSliverBuilder: (context, _) => [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Greeting and email nudge fold away while the user searches.
              ListenableBuilder(
                listenable: _searchFocus,
                builder: (context, _) => AnimatedSize(
                  duration: _greetingFoldDuration,
                  alignment: Alignment.topLeft,
                  child: Visibility(
                    visible: !_searchFocus.hasFocus,
                    maintainState: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Greeting - compact single line
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.l,
                            AppSpacing.m,
                            AppSpacing.l,
                            AppSpacing.s,
                          ),
                          child: Text(
                            isAuthenticated
                                ? (displayName.isNotEmpty
                                      ? l10n.homeGreeting(displayName)
                                      : l10n.homeGreetingNoName)
                                // "Bonjour" to nobody in particular reads like a bug. Say
                                // what the screen is for instead.
                                : l10n.homeGuestGreeting,
                            // Same voice as the large titles of the other tabs.
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // Non-blocking email verification nudge (email accounts only).
                        const EmailVerificationBanner(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SliverPersistentHeader(pinned: true, delegate: header),
      ],
      body: SoftTopEdge(
        overlap: _headerCover(header.extent),
        child: const _ServiceGrid(),
      ),
    );
  }
}

/// Search bar and category chips pinned under the toolbar while the grid
/// scrolls. The search part folds to nothing as [reveal] goes to 0.
class _PinnedSearchAndCategories extends SliverPersistentHeaderDelegate {
  const _PinnedSearchAndCategories({
    required this.background,
    required this.searchHeight,
    required this.reveal,
    required this.search,
  });

  final Color background;
  final double searchHeight;
  final double reveal;
  final Widget search;

  static const double categoriesExtent =
      AppSpacing.minTouchTarget + AppSpacing.l;

  double get extent => categoriesExtent + searchHeight * reveal;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    // Anchored at the bottom: the categories stay put while the search above them folds.
    return ColoredBox(
      color: background,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.bottomCenter,
                heightFactor: reveal,
                child: Opacity(opacity: reveal, child: search),
              ),
              const SizedBox(
                height: categoriesExtent,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: _CategoryChipsRow(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_PinnedSearchAndCategories old) =>
      old.background != background ||
      old.searchHeight != searchHeight ||
      old.reveal != reveal;
}

/// Reports its child's height after each layout that changes it.
class _ReportHeight extends SingleChildRenderObjectWidget {
  const _ReportHeight({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReportHeight(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderReportHeight r) =>
      r.onHeight = onHeight;
}

class _RenderReportHeight extends RenderProxyBox {
  _RenderReportHeight(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) return;
    _reported = height;
    SchedulerBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}

// ---------------------------------------------------------------------------
// Guest sign-in action - replaces the mode badge + bell in the AppBar
// ---------------------------------------------------------------------------

class _GuestSignInAction extends StatelessWidget {
  const _GuestSignInAction();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: TextButton.icon(
        // push, not go: the visitor keeps the catalogue behind the sign-in and
        // can back out of it without losing their place.
        onPressed: () => context.push(AppRoutes.signIn),
        icon: const Icon(Icons.login_rounded, size: 18),
        label: Text(l10n.guestSignIn),
        style: TextButton.styleFrom(
          foregroundColor: oc.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Location pill - compact AppBar location indicator
// ---------------------------------------------------------------------------

class _LocationPill extends ConsumerWidget {
  const _LocationPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final filter = ref.watch(locationFilterProvider);
    final label = filter != null
        ? '${filter.label}, ${filter.radiusKm.round()} km'
        : l10n.locationAllAreas;

    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        onTap: () => _showLocationSheet(context, ref),
        borderRadius: BorderRadius.circular(AppSpacing.radiusXLarge),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: oc.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXLarge),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.location_on, size: 16, color: oc.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: oc.primary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: oc.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLocationSheet(BuildContext context, WidgetRef ref) {
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.oc.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXLarge),
        ),
      ),
      maxHeightFraction: sheetFractionTall,
      builder: (_) => const _LocationSheet(),
    );
  }
}

// ---------------------------------------------------------------------------
// Location bottom sheet - search + radius + favorites
// ---------------------------------------------------------------------------

class _LocationSheet extends ConsumerStatefulWidget {
  const _LocationSheet();

  @override
  ConsumerState<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends ConsumerState<_LocationSheet> {
  final _controller = TextEditingController();
  List<PlaceSuggestion> _suggestions = [];
  late double _radiusKm;
  Timer? _radiusDebounce;

  @override
  void initState() {
    super.initState();
    final filter = ref.read(locationFilterProvider);
    _radiusKm = filter?.radiusKm ?? 30;
    if (filter != null) {
      _controller.text = filter.label;
    }
  }

  @override
  void dispose() {
    _radiusDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onSearchChanged(String input) async {
    if (input.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    try {
      final geocoding = ref.read(geocodingServiceProvider);
      final results = await geocoding.autocomplete(input);
      if (mounted) setState(() => _suggestions = results);
    } catch (_) {}
  }

  Future<void> _selectSuggestion(PlaceSuggestion suggestion) async {
    _controller.text = suggestion.description;
    setState(() => _suggestions = []);

    final geocoding = ref.read(geocodingServiceProvider);
    final coords = await geocoding.getPlaceLatLng(suggestion.placeId);
    if (coords == null || !mounted) return;

    // Apply the filter but keep the sheet open so the user can adjust the radius.
    ref.read(locationFilterProvider.notifier).state = LocationFilter(
      label: suggestion.description,
      lat: coords.lat,
      lng: coords.lng,
      radiusKm: _radiusKm,
    );
  }

  void _applyFavorite(SavedLocation loc) {
    ref.read(locationFilterProvider.notifier).state = LocationFilter(
      label: loc.address,
      lat: loc.lat,
      lng: loc.lng,
      radiusKm: loc.radiusKm,
    );
    Navigator.of(context).pop();
  }

  void _clearFilter() {
    ref.read(locationFilterProvider.notifier).state = null;
    Navigator.of(context).pop();
  }

  void _saveCurrentLocation() {
    final l10n = AppLocalizations.of(context)!;
    final filter = ref.read(locationFilterProvider);
    if (filter == null) return;

    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          // Scrollable so a 200 % text scale on a small phone never clips
          // the field or the button (the SDK lifts the dialog, it does not
          // shrink its content).
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.locationAddressName,
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: l10n.locationAddressHint,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      final name = nameController.text.trim();
                      if (name.isEmpty) return;
                      ref
                          .read(savedLocationsProvider.notifier)
                          .add(
                            SavedLocation(
                              label: name,
                              address: filter.label,
                              lat: filter.lat,
                              lng: filter.lng,
                              radiusKm: filter.radiusKm,
                            ),
                          );
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.locationSaved(name))),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(l10n.save),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(l10n.cancel),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool _geoLoading = false;

  Future<void> _useMyLocation() async {
    setState(() => _geoLoading = true);
    try {
      final result = await resolveCurrentPosition();
      final position = result.position;
      if (position == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                currentPositionFailureMessage(
                  result.failure!,
                  AppLocalizations.of(context)!,
                ),
              ),
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      // Reverse geocode to get a readable label
      final geocoding = ref.read(geocodingServiceProvider);
      final label = await geocoding.reverseGeocode(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      final fallbackLabel = AppLocalizations.of(context)!.locationMyPosition;
      _controller.text = label ?? fallbackLabel;
      setState(() => _suggestions = []);

      ref.read(locationFilterProvider.notifier).state = LocationFilter(
        label: label ?? fallbackLabel,
        lat: position.latitude,
        lng: position.longitude,
        radiusKm: _radiusKm,
      );
    } finally {
      if (mounted) setState(() => _geoLoading = false);
    }
  }

  void _updateRadius(double value) {
    setState(() => _radiusKm = value);
    _radiusDebounce?.cancel();
    _radiusDebounce = Timer(const Duration(milliseconds: 300), () {
      final current = ref.read(locationFilterProvider);
      if (current != null) {
        ref.read(locationFilterProvider.notifier).state = current.copyWith(
          radiusKm: value,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final filter = ref.watch(locationFilterProvider);
    final savedLocations = ref.watch(savedLocationsProvider);

    // Handle and title stay OUTSIDE the scroll view so the sheet keeps its
    // drag-to-close gesture there. Everything else scrolls together, which is
    // what keeps the field and its suggestions reachable when the keyboard
    // shrinks the space: this sheet opens inside a shell branch, where the
    // body is already shrunk by the keyboard and bounds the sheet.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.m,
            AppSpacing.xl,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: oc.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.l),

              // Title row
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.locationTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (filter != null)
                    IconButton(
                      onPressed: _saveCurrentLocation,
                      icon: Icon(
                        Icons.star_outline_rounded,
                        color: oc.warning,
                        size: 24,
                      ),
                      tooltip: l10n.locationSaveTooltip,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.m,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search field
                TextField(
                  controller: _controller,
                  autofocus: false,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    hintText: l10n.locationSearchHint,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: oc.icons,
                    ),
                    suffixIcon: filter != null
                        ? IconButton(
                            onPressed: () {
                              _controller.clear();
                              _clearFilter();
                            },
                            icon: Icon(Icons.close, size: 18, color: oc.icons),
                          )
                        : null,
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: AppSpacing.s),

                // "Use my location" button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _geoLoading ? null : _useMyLocation,
                    icon: _geoLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.my_location_rounded,
                            size: 18,
                            color: oc.primary,
                          ),
                    label: Text(l10n.locationUseMyPosition),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      side: BorderSide(
                        color: oc.primary.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),

                // Suggestions
                if (_suggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.s),
                    decoration: BoxDecoration(
                      color: oc.cardSurface,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusMedium,
                      ),
                      border: Border.all(color: oc.border),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      // The outer scroll view owns the drag gesture.
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: _suggestions.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: oc.border.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (_, i) {
                        final s = _suggestions[i];
                        return InkWell(
                          onTap: () => _selectSuggestion(s),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 16,
                                  color: oc.secondaryText,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    s.description,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Radius slider + validate button
                if (filter != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  Row(
                    children: [
                      Icon(
                        Icons.radar_outlined,
                        size: 16,
                        color: oc.secondaryText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.locationRadius,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: oc.secondaryText),
                      ),
                      Expanded(
                        child: Slider(
                          value: _radiusKm,
                          min: 5,
                          max: 200,
                          divisions: 39,
                          activeColor: oc.primary,
                          inactiveColor: oc.border,
                          onChanged: _updateRadius,
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${_radiusKm.round()} km',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: oc.primary,
                                fontWeight: FontWeight.w600,
                              ),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.m),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(l10n.locationValidate),
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.m),

                // "Toute la France" button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _clearFilter,
                    icon: const Icon(Icons.public_outlined, size: 18),
                    label: Text(l10n.locationAllAreas),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      side: BorderSide(color: oc.border),
                    ),
                  ),
                ),

                // Saved locations
                if (savedLocations.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    l10n.locationMyAddresses,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.s),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: savedLocations.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (_, i) {
                      final loc = savedLocations[i];
                      return _SavedLocationTile(
                        location: loc,
                        onTap: () => _applyFavorite(loc),
                        onDelete: () =>
                            ref.read(savedLocationsProvider.notifier).remove(i),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SavedLocationTile extends StatelessWidget {
  const _SavedLocationTile({
    required this.location,
    required this.onTap,
    required this.onDelete,
  });

  final SavedLocation location;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.m,
          vertical: AppSpacing.s + 2,
        ),
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
          border: Border.all(color: oc.border),
        ),
        child: Row(
          children: [
            Icon(Icons.star_rounded, size: 18, color: oc.warning),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    location.label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${location.address}, ${location.radiusKm.round()} km',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onDelete,
              iconSize: 18,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              icon: Icon(Icons.close, size: 18, color: oc.secondaryText),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Search bar
// ---------------------------------------------------------------------------

class _SearchBar extends ConsumerStatefulWidget {
  const _SearchBar({required this.focusNode});

  final FocusNode focusNode;

  @override
  ConsumerState<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends ConsumerState<_SearchBar> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final query = ref.watch(_searchQueryProvider);

    // Keep controller in sync when filters are cleared externally.
    ref.listen<String>(_searchQueryProvider, (_, next) {
      if (next.isEmpty && _controller.text.isNotEmpty) {
        _controller.clear();
      }
    });

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.l,
        0,
        AppSpacing.l,
        AppSpacing.m,
      ),
      child: TextField(
        controller: _controller,
        focusNode: widget.focusNode,
        textInputAction: TextInputAction.done,
        onChanged: (v) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 150), () {
            ref.read(_searchQueryProvider.notifier).state = v.trim();
          });
        },
        decoration: InputDecoration(
          hintText: l10n.homeSearchHint,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, size: 18, color: oc.icons),
                  onPressed: () {
                    _controller.clear();
                    ref.read(_searchQueryProvider.notifier).state = '';
                  },
                )
              : null,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category chips row
// ---------------------------------------------------------------------------

class _CategoryChipsRow extends ConsumerWidget {
  const _CategoryChipsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(_selectedCategoryProvider);
    return CategoryFilterBar(
      selected: selected,
      onSelected: (value) =>
          ref.read(_selectedCategoryProvider.notifier).state = value,
    );
  }
}

// ---------------------------------------------------------------------------
// Service grid
// ---------------------------------------------------------------------------

class _ServiceGrid extends ConsumerWidget {
  const _ServiceGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedCategory = ref.watch(_selectedCategoryProvider);
    final locationFilter = ref.watch(locationFilterProvider);
    final rawQuery = ref.watch(_searchQueryProvider);
    // Folded, not just lowercased: on a phone keyboard in Senegal, typing
    // without accents is the common case, so "menage" has to find "Ménage
    // complet appartement". BOTH sides are folded below, or the mirror case
    // (accented query, unaccented title) stays broken.
    final searchQuery = foldForSearch(rawQuery);
    final servicesAsync = ref.watch(discoverableServicesProvider);

    // In client mode, a user must not discover their own provider listings.
    final isClientMode = ref.watch(activeModeProvider) == ActiveMode.client;
    final authState = ref.watch(authNotifierProvider).valueOrNull;
    final currentUid = authState is AuthAuthenticated
        ? authState.user.id
        : null;

    return servicesAsync.when(
      loading: () => const _ServiceGridLoading(),
      error: (_, __) =>
          _ErrorState(onRetry: () => ref.invalidate(serviceListProvider)),
      data: (services) {
        var filtered = selectedCategory == null
            ? services
            : services.where((s) => s.categoryId == selectedCategory).toList();

        // Client mode: hide the user's own provider services from discovery.
        if (isClientMode && currentUid != null) {
          filtered = filtered.where((s) => s.providerId != currentUid).toList();
        }

        if (locationFilter != null) {
          filtered = filtered
              .where((s) => _serviceMatchesLocation(s, locationFilter))
              .toList();
        }

        if (searchQuery.isNotEmpty) {
          filtered = filtered
              .where((s) => foldForSearch(s.title).contains(searchQuery))
              .toList();
        }

        if (filtered.isEmpty) {
          return _EmptyState(searchQuery: rawQuery);
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width > 700 ? 3 : 2;
            const spacing = AppSpacing.l;
            const hPad = AppSpacing.l;
            final cardWidth =
                (width - hPad * 2 - (columns - 1) * spacing) / columns;
            // Title (2 lines) + price (up to 2 lines, a monthly range needs
            // them) + the location line + the provider row. Sized for the worst
            // case rather than for the common one, since the grid height is
            // fixed.
            //
            // 17 of these belong to the location line (a 15 px labelSmall row
            // plus its 2 px gap). Without that share the row would not overflow
            // (the image above is Expanded and simply gives up the space) but
            // every photo in the catalogue would lose 17 px of height to a line
            // of text, which is a worse trade than a slightly taller card.
            const infoHeight = 151.0;
            final cardHeight = cardWidth + infoHeight;
            final ratio = cardWidth / cardHeight;

            // Auto-load more services when the user scrolls near the bottom
            // (B.4 pagination). We bump the page size by 30 each time, which
            // makes the underlying Firestore stream extend its limit.
            return NotificationListener<ScrollNotification>(
              onNotification: (notif) {
                if (notif is ScrollEndNotification &&
                    notif.metrics.extentAfter < 200) {
                  final currentLimit = ref.read(serviceListPageSizeProvider);
                  if (services.length >= currentLimit) {
                    // Only request more if we've actually got the previous
                    // page filled - otherwise we're at the true end.
                    ref.read(serviceListPageSizeProvider.notifier).state =
                        currentLimit + 30;
                  }
                }
                return false;
              },
              child: GridView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.l,
                  AppSpacing.s,
                  AppSpacing.l,
                  AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: spacing,
                  childAspectRatio: ratio,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  return ServiceCard(service: filtered[i]);
                },
              ),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Service card
// ---------------------------------------------------------------------------

/// Exposed for tests, like [RatingRow] below and for the same reason: what the
/// card decides to show about a provider (a name, a trust badge, a gender
/// pictogram) is only provable on the card itself, and driving the whole
/// HomePage to reach it would test the grid instead.
@visibleForTesting
class ServiceCard extends ConsumerWidget {
  const ServiceCard({super.key, required this.service});

  final Service service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oc = context.oc;
    // The public projection, NOT users/{uid}: this card is the first thing a
    // visitor with no account sees, and `users` is gated on signedIn(). Reading
    // it here is what left every card nameless and avatarless for a guest.
    final providerUser = ref
        .watch(publicProfileByIdProvider(service.providerId))
        .valueOrNull;
    final l10n = AppLocalizations.of(context)!;
    final priceLabel = servicePriceLabel(service, l10n);

    // The same filter the grid used to decide this card belongs here. Passing
    // it on is what turns a silently filtered list into an explained one: the
    // distance was already computed above, and thrown away.
    final filter = ref.watch(locationFilterProvider);
    final locationLabel = serviceLocationLabel(
      service,
      l10n,
      origin: filter == null ? null : (lat: filter.lat, lng: filter.lng),
    );

    return Semantics(
      label: service.title,
      button: true,
      child: GestureDetector(
        onTap: () => context.push(AppRoutes.serviceDetail(service.id)),
        child: Container(
          decoration: BoxDecoration(
            color: oc.cardSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
            border: Border.all(color: oc.border),
            boxShadow: [
              BoxShadow(
                color: oc.shadow,
                blurRadius: 16,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image - takes all remaining space
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppSpacing.radiusLarge),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      service.photos.isNotEmpty
                          ? AppNetworkImage(
                              url: service.photos.first,
                              fit: BoxFit.cover,
                              errorWidget: _iconPlaceholder(oc),
                            )
                          : _iconPlaceholder(oc),
                      Positioned(
                        top: AppSpacing.s,
                        left: AppSpacing.s,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusSmall,
                            ),
                          ),
                          child: Text(
                            service.categoryId.labelOf(l10n),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Info - intrinsic height, never overflows
              // Info block \u2014 hierarchy A.4: title dominant, price+rating
              // secondary on one row, provider name as discreet tertiary.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.m,
                  AppSpacing.s,
                  AppSpacing.m,
                  AppSpacing.m,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // The price gets the full width. Sharing a line with the
                    // rating left about 85 px at 375 px on two columns, and a
                    // monthly range needs roughly twice that: the label was
                    // truncated mid-number, "500 000 F CF...".
                    Text(
                      priceLabel,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: oc.primary,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // Where the service operates, under the price rather than
                    // beside the provider: location is a decision factor of the
                    // same kind as price, not part of the provider's identity.
                    // A pin icon carries the meaning for a client who does not
                    // read the label, which is a real part of this audience.
                    //
                    // The zone name and the distance are TWO boxes, not one
                    // string: this line has about 140 px on a 375 px phone, and
                    // an ellipsis always eats the same end. Assembled, it ate
                    // the distance, so "Dakar Ngor · 6.9 km" sat next to
                    // "Dakar Grand Yoff Extension Front de T...". The distance
                    // is what makes a client choose; the name is context they
                    // just typed into the filter.
                    if (locationLabel != null) ...[
                      const SizedBox(height: 2),
                      // One announcement for the whole line, from the assembled
                      // form, so what is visually cut is still read out. Two
                      // Texts would otherwise become two announcements, the
                      // second of them a bare "· 6.9 km".
                      Semantics(
                        label: locationLabel.spoken,
                        child: ExcludeSemantics(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final style = Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: oc.secondaryText);
                              // What is left for the two texts once the pin and
                              // the two gaps are paid for. The distance may take
                              // ALL of it, and no more: at a 200 percent text
                              // scale it is wider than the whole line on its
                              // own, and a child that simply refuses to shrink
                              // overflows the Row instead of the card growing.
                              final textRoom =
                                  (constraints.maxWidth - 12 - 2 - 2).clamp(
                                    0.0,
                                    double.infinity,
                                  );
                              return Row(
                                children: [
                                  Icon(
                                    Icons.place_outlined,
                                    size: 12,
                                    color: oc.secondaryText,
                                  ),
                                  const SizedBox(width: 2),
                                  // Flexible, not Expanded: the name gives up
                                  // the width, and when it is short the distance
                                  // stays beside it instead of drifting to the
                                  // far edge.
                                  Flexible(
                                    child: Text(
                                      locationLabel.zone,
                                      style: style,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  // Laid out before the flexible name, so it
                                  // takes what it needs and the name lives on
                                  // the remainder. That is the whole fix. Its
                                  // own ellipsis is a last resort for the case
                                  // where even the distance alone does not fit,
                                  // and there the name has already yielded
                                  // every pixel it had.
                                  if (locationLabel.detail != null) ...[
                                    const SizedBox(width: 2),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: textRoom,
                                      ),
                                      child: Text(
                                        locationLabel.detail!,
                                        style: style,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        UserAvatar(
                          displayName: providerUser?.displayName ?? '',
                          photoPath: providerUser?.photoPath,
                          avatarId: providerUser?.avatarId,
                          radius: 10,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            providerUser?.displayName.isNotEmpty == true
                                ? providerUser!.displayName
                                : '-',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: oc.secondaryText),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        // The provider's declared gender, on the line that
                        // already carries their identity. Renders nothing at
                        // all when unknown, which is every account created
                        // before the field shipped, so the line is unchanged
                        // for them and no width is reserved.
                        GenderIcon(gender: providerUser?.gender),
                        const SizedBox(width: 2),
                        // Beside the name, so a client knows before opening.
                        // Renders only when the provider is verified, which is
                        // what makes it readable at all in a catalogue where
                        // almost nobody is: see IdentityTrustSignal.
                        IdentityTrustSignal(
                          providerId: service.providerId,
                          style: TrustSignalStyle.badge,
                        ),
                        RatingRow(providerId: service.providerId),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconPlaceholder(OutalmaColors oc) {
    return ColoredBox(
      color: oc.primary.withValues(alpha: 0.08),
      child: Center(
        child: Icon(
          service.categoryId.icon,
          size: 40,
          color: oc.primary.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Rating row - stars + average or "Nouveau" badge
// ---------------------------------------------------------------------------

@visibleForTesting
class RatingRow extends ConsumerWidget {
  const RatingRow({super.key, required this.providerId});

  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;

    final async = ref.watch(providerRatingProvider(providerId));
    // An unresolved read says nothing. Rendering "Nouveau" while it is in
    // flight would flash a false claim on a provider rated 4.8, on every
    // scroll (budget line U1).
    if (!async.hasValue) return const SizedBox.shrink();
    final rating = async.value!;

    if (rating.isNew) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_outline_rounded, size: 12, color: oc.icons),
          const SizedBox(width: 3),
          Text(
            l10n.ratingNew,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: oc.secondaryText,
              fontStyle: FontStyle.italic,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 12, color: oc.star),
        const SizedBox(width: 2),
        Text(
          // The number alone on the card: the count lives on the detail and on
          // the reviews page, and every character it takes here is taken from
          // the provider's name, which has about forty pixels to begin with.
          rating.average!.toStringAsFixed(1),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: oc.secondaryText,
            fontWeight: FontWeight.w500,
            fontSize: 11,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Loading skeleton
// ---------------------------------------------------------------------------

class _ServiceGridLoading extends StatefulWidget {
  const _ServiceGridLoading();

  @override
  State<_ServiceGridLoading> createState() => _ServiceGridLoadingState();
}

class _ServiceGridLoadingState extends State<_ServiceGridLoading>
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
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 2;
        const spacing = AppSpacing.l;
        const hPad = AppSpacing.l;
        final cardWidth =
            (constraints.maxWidth - hPad * 2 - (columns - 1) * spacing) /
            columns;
        const infoHeight = 134.0;
        final ratio = cardWidth / (cardWidth + infoHeight);

        return AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final shimmer = Color.lerp(oc.border, oc.surface, _anim.value)!;
            return GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.l,
                AppSpacing.s,
                AppSpacing.l,
                AppSpacing.xxl,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
                childAspectRatio: ratio,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
                child: Container(color: shimmer),
              ),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Empty + error states
// ---------------------------------------------------------------------------

class _EmptyState extends ConsumerWidget {
  const _EmptyState({this.searchQuery = ''});

  final String searchQuery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final selectedCategory = ref.watch(_selectedCategoryProvider);

    // Contextualize the copy: a specific-task empty ("no listings for this task
    // yet") reads calmer and more informative than a generic failed-search icon.
    final (IconData icon, String message) = switch ((
      searchQuery.isNotEmpty,
      selectedCategory,
    )) {
      (true, _) => (
        Icons.search_off_outlined,
        l10n.homeSearchEmpty(searchQuery),
      ),
      (false, final CategoryId c) => (
        Icons.inbox_outlined,
        l10n.homeCategoryEmpty(c.labelOf(l10n)),
      ),
      (false, null) => (Icons.search_off_outlined, l10n.servicesEmpty),
    };

    final hasActiveFilters =
        selectedCategory != null ||
        ref.watch(_searchQueryProvider).isNotEmpty ||
        ref.watch(locationFilterProvider) != null;

    return EmptyStateView(
      icon: icon,
      message: message,
      actionLabel: hasActiveFilters ? l10n.clearFilters : null,
      onAction: hasActiveFilters
          ? () {
              ref.read(_selectedCategoryProvider.notifier).state = null;
              ref.read(_searchQueryProvider.notifier).state = '';
              ref.read(locationFilterProvider.notifier).state = null;
            }
          : null,
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return ScrollSafeCenter(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_outlined, size: 56, color: oc.icons),
            const SizedBox(height: AppSpacing.l),
            Text(
              l10n.errorLoading,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.s),
            TextButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      ),
    );
  }
}
