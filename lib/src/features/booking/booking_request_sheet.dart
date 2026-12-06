import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

import '../../../l10n/app_localizations.dart';
import '../../app/app_spacing.dart';
import '../../app/app_theme.dart';
import '../../app/router.dart';
import '../../application/booking/booking_providers.dart';
import '../../application/provider/provider_providers.dart';
import '../../data/services/chat_media_service.dart';
import '../../data/services/geocoding_service.dart';
import '../../data/services/saved_locations_service.dart';
import '../../data/services/senegal_location.dart';
import '../../domain/booking/bookable_hours.dart';
import '../../domain/booking/booking_submit_error.dart';
import '../../domain/booking/service_time.dart';
import '../../domain/models/blocked_slot.dart';
import '../../domain/models/provider_profile.dart';
import '../../domain/models/service_zone.dart';
import '../../domain/utils/current_position.dart';
import '../../domain/utils/service_zone_check.dart';
import '../shared/current_position_messages.dart';
import '../shared/marketplace_disclaimer.dart';

class BookingRequestSheet extends ConsumerStatefulWidget {
  const BookingRequestSheet({
    super.key,
    required this.serviceId,
    required this.providerId,
    required this.serviceTitle,
    this.serviceZones = const [],
  });

  final String serviceId;
  final String providerId;
  final String serviceTitle;

  /// The provider's declared intervention zones for this service, so step 3
  /// can refuse an out-of-zone address before the round trip (CADRAGE
  /// booking-ux point 2). Empty when the service declares none, in which case
  /// the zone gate never fires (provider discretion), exactly like the server.
  final List<ServiceZone> serviceZones;

  @override
  ConsumerState<BookingRequestSheet> createState() =>
      _BookingRequestSheetState();
}

class _BookingRequestSheetState extends ConsumerState<BookingRequestSheet> {
  int _step = 0; // 0=message, 1=schedule, 2=address
  bool _loading = false;

  final _messageController = TextEditingController();
  final _addressController = TextEditingController();
  final _messageFocus = FocusNode();
  final _addressFocus = FocusNode();

  // Voice message state
  bool _voiceMode = false;
  final _recorder = AudioRecorder();
  bool _recording = false;
  Uint8List? _recordedBytes;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  AudioPlayer? _player;
  bool _playing = false;

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  // Bookable hours for the chosen date = provider working hours minus blocked
  // periods, existing bookings, and (for today) past hours. The client picks
  // from these instead of free-typing a time.
  List<int> _availableSlots = const [];
  bool _slotsLoading = false;
  int _hourStart = kDefaultWorkingHourStart;
  int _hourEnd = kDefaultWorkingHourEnd;
  List<BlockedSlot> _blocked = const [];

  // Coordinates resolved for the CURRENT address text: from a picked
  // suggestion, "use my location", or a saved address. Cleared as soon as the
  // user edits the address text by hand, since the resolution no longer
  // applies to what is typed.
  ({double lat, double lng, String? countryCode})? _resolvedLocation;

  bool _defaultMessageSet = false;
  String _defaultMessage = '';

  /// Set once the client chose to drop the draft, so the next pop goes through.
  bool _discardConfirmed = false;

  // Point 1 (CADRAGE booking-ux): every error path of this sheet surfaces
  // through this in-sheet banner, never a ScaffoldMessenger SnackBar, which
  // draws BELOW the modal bottom sheet (so it stays invisible until the sheet
  // is closed, by which point the user has already left the screen where the
  // error could be fixed).
  String? _errorBanner;

  void _showError(String message) {
    if (mounted) setState(() => _errorBanner = message);
  }

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_onMessageChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultMessageSet) {
      _defaultMessageSet = true;
      final l10n = AppLocalizations.of(context)!;
      _defaultMessage = l10n.bookingDefaultMessage(widget.serviceTitle);
      _messageController.text = _defaultMessage;
    }
  }

  void _onMessageChanged() => setState(() {});

  @override
  void dispose() {
    _messageController.removeListener(_onMessageChanged);
    _messageController.dispose();
    _addressController.dispose();
    _messageFocus.dispose();
    _addressFocus.dispose();
    _recorder.dispose();
    _recordingTimer?.cancel();
    _player?.dispose();
    super.dispose();
  }

  // ---- Voice recording helpers ----

  Future<void> _startRecording() async {
    try {
      if (kIsWeb) {
        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.opus),
          path: '',
        );
      } else {
        if (!await _recorder.hasPermission()) return;
        // dart:io systemTemp avoids path_provider's objective_c.framework FFI
        // crash on the x86_64 iOS simulator (works on sim and device).
        final dir = Directory.systemTemp;
        final path =
            '${dir.path}/booking_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: path,
        );
      }
      _recordingSeconds = 0;
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordingSeconds++);
      });
      if (mounted) setState(() => _recording = true);
    } catch (_) {
      if (mounted) {
        setState(() => _voiceMode = false);
        _showError(AppLocalizations.of(context)!.bookingVoicePermissionDenied);
      }
    }
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    final path = await _recorder.stop();
    if (mounted) setState(() => _recording = false);
    if (path == null) return;
    try {
      final Uint8List bytes = kIsWeb
          ? (await http.get(Uri.parse(path))).bodyBytes
          : await File(path).readAsBytes();
      // Reject empty recordings (mic failure / immediate stop) so we never
      // upload a 0-byte clip that the provider cannot play. Mirrors the chat
      // guard in chat_page.dart.
      if (bytes.isEmpty) {
        if (mounted) {
          _showError(AppLocalizations.of(context)!.bookingVoiceUploadFailed);
        }
        return;
      }
      if (mounted) setState(() => _recordedBytes = bytes);
    } catch (_) {}
  }

  Future<void> _playPreview() async {
    final bytes = _recordedBytes;
    if (bytes == null) return;
    unawaited(_player?.dispose());
    final player = AudioPlayer();
    _player = player;
    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (mounted) setState(() => _playing = false);
      }
    });
    setState(() => _playing = true);
    try {
      await player.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: 'audio/mp4')),
      );
      await player.play();
    } catch (_) {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _stopPreview() async {
    await _player?.stop();
    if (mounted) setState(() => _playing = false);
  }

  void _deleteRecording() {
    unawaited(_player?.dispose());
    _player = null;
    if (mounted) {
      setState(() {
        _recordedBytes = null;
        _recording = false;
        _playing = false;
        _recordingSeconds = 0;
      });
    }
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// Whether closing the sheet would lose something the client entered.
  bool get _hasDraft =>
      _messageController.text.trim() != _defaultMessage.trim() ||
      _recordedBytes != null ||
      _selectedDate != null ||
      _addressController.text.trim().isNotEmpty;

  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context)!;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.bookingDiscardTitle),
        content: Text(l10n.bookingDiscardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.bookingDiscardKeep),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: ctx.oc.error),
            child: Text(l10n.bookingDiscardConfirm),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() => _discardConfirmed = true);
    Navigator.of(context).pop();
  }

  /// The appointment, once both a day and a free hour are chosen.
  DateTime? get _scheduledAt {
    final time = _selectedTime;
    if (_selectedDate == null || time == null) return null;
    return serviceInstant(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      time.hour,
      time.minute,
    );
  }

  bool get _canAdvance {
    switch (_step) {
      case 0:
        if (_voiceMode) return _recordedBytes != null;
        return _messageController.text.trim().isNotEmpty;
      case 1:
        // A day and a free hour are required: the provider plans on them,
        // and a paused provider can't be booked at all.
        if (_selectedDate == null || _selectedTime == null) return false;
        final paused =
            ref
                .read(providerProfileByIdProvider(widget.providerId))
                .valueOrNull
                ?.active ==
            false;
        return !paused;
      case 2:
        // The provider always travels to the client (no remote/on-site mode
        // exists on Service), so an address is mandatory: without it there is
        // neither placeId nor coordinates, and the zone gate below has no
        // signal to run against.
        return _addressController.text.trim().isNotEmpty;
      default:
        return false;
    }
  }

  /// "Ce prestataire n'intervient pas a cette adresse.", plus the zones it DOES
  /// cover, so the refusal is actionable rather than a dead end (point 2).
  String _zoneCoverageMessage(AppLocalizations l10n) {
    final names = widget.serviceZones.map((z) => z.label).join(', ');
    return l10n.bookingAddressOutsideZones(names);
  }

  /// Reads `details.code` when the server sends it (E11 form), the same
  /// extraction `FunctionsIdentitySubmitService` uses for identity refusals.
  static String? _detailsCode(Object? details) {
    if (details is Map && details['code'] is String) {
      return details['code'] as String;
    }
    return null;
  }

  /// Geocodes the hand-typed address text via the same autocomplete-then-
  /// lookup path `_StepAddress._selectSuggestion` uses for a picked
  /// suggestion, so a submitted address is always exploitable (has
  /// coordinates the zone/Senegal gates can judge) even when the user never
  /// opened or picked from the suggestion list. Returns null when nothing
  /// resolves.
  Future<({double lat, double lng, String? countryCode})?>
  _geocodeTypedAddress() async {
    final addressText = _addressController.text.trim();
    try {
      final geocoding = ref.read(geocodingServiceProvider);
      final suggestions = await geocoding.autocomplete(addressText);
      if (suggestions.isEmpty) return null;
      return await geocoding.getPlaceLatLng(suggestions.first.placeId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final successMsg = l10n.bookingSentSuccess;
    final errorMsg = l10n.errorGeneral;

    // Provider is "En pause": block the request client-side with a clear
    // message. The server (createBooking) also refuses: this is just UX.
    final providerPaused =
        ref
            .read(providerProfileByIdProvider(widget.providerId))
            .valueOrNull
            ?.active ==
        false;
    if (providerPaused) {
      _showError(l10n.bookingProviderUnavailable);
      return;
    }

    // Coordinates already resolved when the address was picked (suggestion,
    // "use my location", or a saved address). A hand-typed address that was
    // never picked from the list has none yet: geocode it now so the
    // zone/Senegal gates below always have a signal to judge by, instead of
    // silently letting an unverified address through.
    final resolved = _resolvedLocation ?? await _geocodeTypedAddress();
    if (resolved == null) {
      _showError(l10n.bookingAddressNotResolved);
      return;
    }
    if (_resolvedLocation == null && mounted) {
      setState(() => _resolvedLocation = resolved);
    }
    final lat = resolved.lat;
    final lng = resolved.lng;
    final countryCode = resolved.countryCode;

    // CADRAGE section 5: the prestation must be in Senegal. Block with an
    // explicit message when we can prove the address is elsewhere. The server
    // (createBooking) enforces the same rule as the source of truth.
    if (evaluateSenegalLocation(countryCode: countryCode, lat: lat, lng: lng) ==
        SenegalLocationResult.outside) {
      _showError(l10n.bookingAddressNotInSenegal);
      return;
    }

    // Point 2: the same zone-coverage rule the server enforces, checked here
    // BEFORE any network call, so a doomed request never leaves the device.
    if (evaluateServiceZoneCoverage(
          zones: widget.serviceZones,
          lat: lat,
          lng: lng,
        ) ==
        ServiceZoneCoverage.outside) {
      _showError(_zoneCoverageMessage(l10n));
      return;
    }

    setState(() => _loading = true);
    try {
      String requestMessage;
      String? audioMessageUrl;
      if (_voiceMode && _recordedBytes != null) {
        final media = ref.read(chatMediaServiceProvider);
        try {
          audioMessageUrl = await media.uploadBookingVoice(_recordedBytes!);
        } catch (_) {
          if (mounted) {
            _showError(l10n.bookingVoiceUploadFailed);
            setState(() => _loading = false);
          }
          return;
        }
        requestMessage = l10n.bookingVoiceMessageLabel;
      } else {
        requestMessage = _messageController.text.trim();
      }

      final useCase = ref.read(createBookingUseCaseProvider);
      await useCase(
        providerId: widget.providerId,
        serviceId: widget.serviceId,
        requestMessage: requestMessage,
        scheduledAt: _scheduledAt,
        address: _addressController.text.trim(),
        addressLat: lat,
        addressLng: lng,
        addressCountryCode: countryCode,
        audioMessageUrl: audioMessageUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMsg)));
        context.go(AppRoutes.bookings);
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        // Point 3: the zone refusal is classified from its stable
        // `details.code` and shown in French; anything else falls back to the
        // server's own message (already French for every other refusal).
        final kind = classifyBookingSubmitError(
          detailsCode: _detailsCode(e.details),
        );
        _showError(switch (kind) {
          BookingSubmitErrorKind.outsideZones => _zoneCoverageMessage(l10n),
          BookingSubmitErrorKind.slotTaken => l10n.bookingSlotTaken,
          BookingSubmitErrorKind.unknown => e.message ?? errorMsg,
        });
      }
    } catch (_) {
      if (mounted) {
        _showError(errorMsg);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// How far ahead a client may book.
  static const _bookingHorizonDays = 90;

  /// Reads the provider's hours and blocked periods. Other clients' bookings
  /// stay private (rules), so a taken hour is refused by createBooking.
  /// False, with the error shown, when they can't be read.
  Future<bool> _loadAvailability() async {
    try {
      final profile = await ref.read(
        providerProfileByIdProvider(widget.providerId).future,
      );
      final blocked = await ref.read(
        blockedSlotsForProviderProvider(widget.providerId).future,
      );
      _hourStart = profile?.effectiveHourStart ?? kDefaultWorkingHourStart;
      _hourEnd = profile?.effectiveHourEnd ?? kDefaultWorkingHourEnd;
      _blocked = blocked;
      return true;
    } catch (e) {
      debugPrint('Booking sheet: availability not loaded: $e');
      if (mounted) {
        _showError(AppLocalizations.of(context)!.bookingAvailabilityError);
      }
      return false;
    }
  }

  List<int> _hoursFor(DateTime day) => bookableHours(
    day: day,
    startHour: _hourStart,
    endHour: _hourEnd,
    blocked: _blocked,
    bookings: const [],
    now: DateTime.now(),
  );

  Future<void> _pickDate() async {
    if (_slotsLoading) return;
    setState(() => _slotsLoading = true);
    final loaded = await _loadAvailability();
    if (!mounted) return;
    setState(() => _slotsLoading = false);
    if (!loaded) return;

    // The calendar shows days at the service location, not on the device.
    final now = serviceNow();
    final today = DateTime(now.year, now.month, now.day);
    final free = bookableDays(
      first: today,
      count: _bookingHorizonDays + 1,
      startHour: _hourStart,
      endHour: _hourEnd,
      blocked: _blocked,
      bookings: const [],
      now: DateTime.now(),
    );
    if (free.isEmpty) {
      _showError(AppLocalizations.of(context)!.bookingNoAvailability);
      return;
    }
    final freeSet = free.toSet();
    final current = _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && freeSet.contains(current)
          ? current
          : free.first,
      firstDate: today,
      lastDate: today.add(const Duration(days: _bookingHorizonDays)),
      selectableDayPredicate: (day) =>
          freeSet.contains(DateTime(day.year, day.month, day.day)),
      locale: Localizations.localeOf(context),
    );
    if (picked == null || !mounted) return;
    final day = DateTime(picked.year, picked.month, picked.day);
    final hours = _hoursFor(day);
    setState(() {
      _errorBanner = null;
      _selectedDate = day;
      _availableSlots = hours;
      // A new date keeps the chosen hour only while it is still free.
      if (_selectedTime != null && !hours.contains(_selectedTime!.hour)) {
        _selectedTime = null;
      }
    });
  }

  void _selectSlot(int hour) {
    setState(() => _selectedTime = TimeOfDay(hour: hour, minute: 0));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    // A tap above the sheet or a back gesture asks before dropping a draft;
    // the drag-to-close is off (showAppSheet enableDrag) for the same reason.
    return PopScope(
      canPop: _discardConfirmed || !_hasDraft,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Container(
        decoration: BoxDecoration(
          color: oc.cardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header, outside the scroll view so it never moves.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.bookingRequestTitle,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ),
                                _StepIndicator(current: _step, total: 3),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.serviceTitle,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: oc.secondaryText),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('bookingSheetClose'),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorBanner != null) ...[
                        _ErrorBanner(
                          message: _errorBanner!,
                          onDismiss: () => setState(() => _errorBanner = null),
                        ),
                        const SizedBox(height: 16),
                      ],
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _buildStepContent(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Footer, outside the scroll view: always above the keyboard.
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  bottomPadding > 0 ? 8 : 16,
                ),
                child: // Navigation buttons
                Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _loading
                              ? null
                              : () => setState(() {
                                  _step--;
                                  _errorBanner = null;
                                }),
                          child: Text(l10n.bookingBack),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: _step < 2
                          ? ElevatedButton(
                              onPressed: _canAdvance
                                  ? () => setState(() {
                                      _step++;
                                      _errorBanner = null;
                                    })
                                  : null,
                              child: Text(l10n.bookingContinue),
                            )
                          : ElevatedButton(
                              onPressed: (_loading || !_canAdvance)
                                  ? null
                                  : _submit,
                              child: _loading
                                  ? SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: oc.cardSurface,
                                      ),
                                    )
                                  : Text(l10n.bookingSend),
                            ),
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

  Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return _StepMessage(
          controller: _messageController,
          focus: _messageFocus,
          voiceMode: _voiceMode,
          onToggleMode: (v) => setState(() {
            _voiceMode = v;
            // Reset voice state when switching modes
            if (!v) _deleteRecording();
          }),
          recording: _recording,
          recordedBytes: _recordedBytes,
          recordingSeconds: _recordingSeconds,
          playing: _playing,
          onStartRecording: _startRecording,
          onStopRecording: _stopRecording,
          onPlay: _playPreview,
          onStopPlay: _stopPreview,
          onDeleteRecording: _deleteRecording,
          formatDuration: _formatDuration,
        );
      case 1:
        return _StepSchedule(
          selectedDate: _selectedDate,
          selectedHour: _selectedTime?.hour,
          availableHours: _availableSlots,
          slotsLoading: _slotsLoading,
          providerUnavailable:
              ref
                  .watch(providerProfileByIdProvider(widget.providerId))
                  .valueOrNull
                  ?.active ==
              false,
          onPickDate: _pickDate,
          onSelectHour: _selectSlot,
        );
      case 2:
        return _StepAddress(
          controller: _addressController,
          focus: _addressFocus,
          resolvedLocation: _resolvedLocation,
          onLocationResolved: (loc) => setState(() => _resolvedLocation = loc),
          onError: _showError,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

// ---------------------------------------------------------------------------
// Step indicator
// ---------------------------------------------------------------------------

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        final isActive = i <= current;
        return Container(
          width: i == current ? 20 : 8,
          height: 8,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: isActive ? oc.primary : oc.border,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Error banner (point 1): every error path of this sheet renders here,
// inside the sheet itself, never a SnackBar the sheet would draw over.
// ---------------------------------------------------------------------------

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Container(
      key: const Key('bookingErrorBanner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oc.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: oc.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 20, color: oc.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: oc.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.close_rounded, size: 18, color: oc.error),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 1: Message (text or voice)
// ---------------------------------------------------------------------------

class _StepMessage extends StatelessWidget {
  const _StepMessage({
    required this.controller,
    required this.focus,
    required this.voiceMode,
    required this.onToggleMode,
    required this.recording,
    required this.recordedBytes,
    required this.recordingSeconds,
    required this.playing,
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onPlay,
    required this.onStopPlay,
    required this.onDeleteRecording,
    required this.formatDuration,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool voiceMode;
  final ValueChanged<bool> onToggleMode;
  final bool recording;
  final Uint8List? recordedBytes;
  final int recordingSeconds;
  final bool playing;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final VoidCallback onPlay;
  final VoidCallback onStopPlay;
  final VoidCallback onDeleteRecording;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.bookingStep1Title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.bookingStep1Subtitle,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
        ),
        const SizedBox(height: 12),

        // Toggle: Texte / Vocal
        Container(
          decoration: BoxDecoration(
            color: oc.inputFill,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            children: [
              _ModeChip(
                label: AppLocalizations.of(context)!.bookingModeText,
                icon: Icons.text_fields_rounded,
                selected: !voiceMode,
                onTap: () => onToggleMode(false),
              ),
              _ModeChip(
                label: AppLocalizations.of(context)!.bookingModeVoice,
                icon: Icons.mic_none_rounded,
                selected: voiceMode,
                onTap: () => onToggleMode(true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (!voiceMode)
          TextFormField(
            controller: controller,
            focusNode: focus,
            maxLines: 5,
            maxLength: 500,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(hintText: l10n.bookingStep1Hint),
          )
        else
          _VoiceRecorder(
            recording: recording,
            recordedBytes: recordedBytes,
            recordingSeconds: recordingSeconds,
            playing: playing,
            onStartRecording: onStartRecording,
            onStopRecording: onStopRecording,
            onPlay: onPlay,
            onStopPlay: onStopPlay,
            onDelete: onDeleteRecording,
            formatDuration: formatDuration,
          ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    return Expanded(
      child: Semantics(
        label: label,
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            decoration: BoxDecoration(
              color: selected ? oc.cardSurface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: oc.shadow,
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? oc.primary : oc.secondaryText,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: selected ? oc.primary : oc.secondaryText,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceRecorder extends StatelessWidget {
  const _VoiceRecorder({
    required this.recording,
    required this.recordedBytes,
    required this.recordingSeconds,
    required this.playing,
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onPlay,
    required this.onStopPlay,
    required this.onDelete,
    required this.formatDuration,
  });

  final bool recording;
  final Uint8List? recordedBytes;
  final int recordingSeconds;
  final bool playing;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final VoidCallback onPlay;
  final VoidCallback onStopPlay;
  final VoidCallback onDelete;
  final String Function(int) formatDuration;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final l10n = AppLocalizations.of(context)!;

    if (recordedBytes != null) {
      // Playback / delete UI
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: oc.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: oc.primary.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            // Play / stop button
            GestureDetector(
              onTap: playing ? onStopPlay : onPlay,
              child: Semantics(
                button: true,
                label: playing
                    ? l10n.bookingVoiceStopLabel
                    : l10n.bookingVoicePlayLabel,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: oc.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    color: oc.background,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.bookingVoiceMessageLabel,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    formatDuration(recordingSeconds),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                  ),
                ],
              ),
            ),
            // Delete button
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: oc.error),
              onPressed: onDelete,
              tooltip: AppLocalizations.of(context)!.bookingDeleteRecording,
            ),
          ],
        ),
      );
    }

    // Record UI
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 8),
          GestureDetector(
            onTap: recording ? onStopRecording : onStartRecording,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: recording
                    ? oc.error.withValues(alpha: 0.12)
                    : oc.primary.withValues(alpha: 0.10),
                shape: BoxShape.circle,
                border: Border.all(
                  color: recording ? oc.error : oc.primary,
                  width: 2,
                ),
              ),
              child: Icon(
                recording ? Icons.stop_rounded : Icons.mic_rounded,
                size: 32,
                color: recording ? oc.error : oc.primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            recording
                ? formatDuration(recordingSeconds)
                : AppLocalizations.of(context)!.bookingRecordPrompt,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: recording ? oc.error : oc.secondaryText,
              fontWeight: recording ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: Schedule
// ---------------------------------------------------------------------------

class _StepSchedule extends StatelessWidget {
  const _StepSchedule({
    required this.selectedDate,
    required this.selectedHour,
    required this.availableHours,
    required this.slotsLoading,
    required this.providerUnavailable,
    required this.onPickDate,
    required this.onSelectHour,
  });

  final DateTime? selectedDate;
  final int? selectedHour;
  final List<int> availableHours;
  final bool slotsLoading;
  final bool providerUnavailable;
  final VoidCallback onPickDate;
  final ValueChanged<int> onSelectHour;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final dateFmt = DateFormat('EEE d MMMM yyyy', 'fr_FR');
    final dateLabel = selectedDate != null
        ? dateFmt.format(selectedDate!)
        : l10n.bookingStep2PickDate;

    // Provider paused their whole catalogue, surface it plainly and hide the
    // date/slot picker (the request would be refused anyway).
    if (providerUnavailable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bookingStep2Title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: oc.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: oc.warning.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.pause_circle_outline, size: 20, color: oc.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.bookingProviderUnavailable,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: oc.warning,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.bookingStep2Title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.bookingStep2Subtitle,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
        ),
        const SizedBox(height: 16),

        // Date picker button
        _PickerButton(
          icon: Icons.calendar_today_outlined,
          label: dateLabel,
          filled: selectedDate != null,
          onTap: onPickDate,
        ),

        // Slot picker: only the provider's free hours, no free typing.
        if (selectedDate != null) ...[
          const SizedBox(height: AppSpacing.m),
          Text.rich(
            TextSpan(
              text: l10n.bookingPickSlot,
              style: Theme.of(context).textTheme.labelLarge,
              children: [
                TextSpan(
                  text: '  ${l10n.serviceTimeZoneHint}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (slotsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (availableHours.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: oc.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: oc.warning.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.event_busy_rounded, size: 18, color: oc.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.bookingNoSlots,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: oc.warning,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in availableHours)
                  ChoiceChip(
                    label: Text('${h.toString().padLeft(2, '0')}:00'),
                    selected: selectedHour == h,
                    onSelected: (_) => onSelectHour(h),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oc = context.oc;
    final radius = BorderRadius.circular(12);
    return Material(
      color: filled ? oc.primary.withValues(alpha: 0.06) : oc.inputFill,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: filled ? oc.primary.withValues(alpha: 0.3) : oc.border,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: filled ? oc.primary : oc.icons),
              const SizedBox(width: 10),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: filled ? oc.primary : oc.secondaryText,
                  fontWeight: filled ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: Address
// ---------------------------------------------------------------------------

class _StepAddress extends ConsumerStatefulWidget {
  const _StepAddress({
    required this.controller,
    required this.focus,
    required this.resolvedLocation,
    required this.onLocationResolved,
    required this.onError,
  });

  final TextEditingController controller;
  final FocusNode focus;

  /// Coordinates resolved for the CURRENT text in [controller], owned by the
  /// parent sheet so the submit-time zone/Senegal gates (point 2) and the
  /// "save this address" affordance here read the same value.
  final ({double lat, double lng, String? countryCode})? resolvedLocation;

  /// Called with newly resolved coordinates (a suggestion pick, "use my
  /// location", or a saved address), or null when the user edits the address
  /// by hand and the previous resolution no longer applies.
  final ValueChanged<({double lat, double lng, String? countryCode})?>
  onLocationResolved;

  /// Point 1: failures from this step (GPS denied, service off) surface
  /// through the sheet's banner, never a SnackBar a bottom sheet would hide.
  final ValueChanged<String> onError;

  @override
  ConsumerState<_StepAddress> createState() => _StepAddressState();
}

class _StepAddressState extends ConsumerState<_StepAddress> {
  List<PlaceSuggestion> _suggestions = [];
  bool _geoLoading = false;

  Future<void> _onChanged(String input) async {
    // Manual edits invalidate the previously resolved location.
    widget.onLocationResolved(null);
    if (input.trim().length < 3) {
      setState(() => _suggestions = []);
      return;
    }
    try {
      final geocoding = ref.read(geocodingServiceProvider);
      final results = await geocoding.autocomplete(input);
      if (mounted) setState(() => _suggestions = results);
    } catch (_) {}
  }

  Future<void> _selectSuggestion(PlaceSuggestion s) async {
    widget.controller.text = s.description;
    setState(() => _suggestions = []);
    try {
      final geocoding = ref.read(geocodingServiceProvider);
      final coords = await geocoding.getPlaceLatLng(s.placeId);
      if (coords == null || !mounted) return;
      widget.onLocationResolved((
        lat: coords.lat,
        lng: coords.lng,
        countryCode: coords.countryCode,
      ));
    } catch (_) {
      // Non-blocking: the address text is kept, only the coordinates are
      // missing, so the zone/Senegal gates simply have no signal to judge by.
    }
  }

  Future<void> _useMyLocation() async {
    setState(() => _geoLoading = true);
    try {
      final result = await resolveCurrentPosition();
      if (!mounted) return;
      final position = result.position;
      if (position == null) {
        widget.onError(
          currentPositionFailureMessage(
            result.failure!,
            AppLocalizations.of(context)!,
          ),
        );
        return;
      }
      final geocoding = ref.read(geocodingServiceProvider);
      final label = await geocoding.reverseGeocode(
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      widget.controller.text =
          label ?? AppLocalizations.of(context)!.locationMyPosition;
      setState(() => _suggestions = []);
      widget.onLocationResolved((
        lat: position.latitude,
        lng: position.longitude,
        countryCode: null,
      ));
    } finally {
      if (mounted) setState(() => _geoLoading = false);
    }
  }

  void _applySavedLocation(SavedLocation loc) {
    widget.controller.text = loc.address;
    setState(() => _suggestions = []);
    widget.onLocationResolved((lat: loc.lat, lng: loc.lng, countryCode: null));
  }

  void _saveCurrentAddress() {
    final loc = widget.resolvedLocation;
    final address = widget.controller.text.trim();
    if (loc == null || address.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.locationAddressName,
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(hintText: l10n.locationAddressHint),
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
                          address: address,
                          lat: loc.lat,
                          lng: loc.lng,
                          // No radius concept for a booking address; matches
                          // the default the home page's own filter starts at.
                          radiusKm: 30,
                        ),
                      );
                  Navigator.of(ctx).pop();
                },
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
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oc = context.oc;
    final savedLocations = ref.watch(savedLocationsProvider);
    final canSave =
        widget.resolvedLocation != null &&
        widget.controller.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.bookingAddressLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.bookingStep3Subtitle,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: oc.secondaryText),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('bookingAddressField'),
          controller: widget.controller,
          focusNode: widget.focus,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: l10n.bookingStep3Hint,
            prefixIcon: Icon(
              Icons.location_on_outlined,
              size: 20,
              color: oc.icons,
            ),
          ),
          onChanged: _onChanged,
        ),
        if (widget.controller.text.trim().isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            key: const Key('bookingAddressRequiredHint'),
            l10n.bookingAddressRequiredHint,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: oc.error),
          ),
        ],
        if (_suggestions.isNotEmpty) ...[
          const SizedBox(height: 4),
          Container(
            constraints: const BoxConstraints(maxHeight: 150),
            decoration: BoxDecoration(
              color: oc.cardSurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
              border: Border.all(color: oc.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.zero,
              itemCount: _suggestions.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: oc.border.withValues(alpha: 0.5)),
              itemBuilder: (_, i) {
                final s = _suggestions[i];
                return Semantics(
                  label: s.description,
                  button: true,
                  child: InkWell(
                    onTap: () => _selectSuggestion(s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.m,
                        vertical: AppSpacing.l,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: oc.secondaryText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.description,
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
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
                  side: BorderSide(color: oc.primary.withValues(alpha: 0.4)),
                ),
              ),
            ),
            if (canSave) ...[
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: l10n.bookingSaveAddress,
                child: IconButton(
                  onPressed: _saveCurrentAddress,
                  icon: Icon(Icons.bookmark_add_outlined, color: oc.primary),
                  tooltip: l10n.bookingSaveAddress,
                ),
              ),
            ],
          ],
        ),
        if (savedLocations.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          Text(
            l10n.locationMyAddresses,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final loc in savedLocations)
                ActionChip(
                  avatar: const Icon(Icons.star_rounded, size: 16),
                  label: Text(loc.label),
                  onPressed: () => _applySavedLocation(loc),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        const MarketplaceDisclaimer(),
      ],
    );
  }
}
