import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'firebase_options.dart';
import 'src/app/app.dart';
import 'src/application/auth/auth_providers.dart';
import 'src/application/onboarding/onboarding_provider.dart';
import 'src/core/utils/crash_reporting.dart';
import 'src/data/firebase_emulators.dart';

/// Background / terminated FCM handler. The notification itself is displayed by
/// the OS (our pushes carry a `notification` block), so this is a no-op beyond
/// ensuring Firebase is initialised in the background isolate. Registering it
/// is required for FCM to wake the app without warnings and enables future
/// data-only handling.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: firebaseOptionsFor(DefaultFirebaseOptions.currentPlatform),
  );
}

Future<void> main() async {
  final reportCrashes = crashReportingAvailable(isWeb: kIsWeb);
  // Catch all uncaught async errors. runZonedGuarded is intentionally
  // fire-and-forget; errors are forwarded to the second callback.
  // ignore: unawaited_futures
  runZonedGuarded(
    () async {
      final binding = WidgetsFlutterBinding.ensureInitialized();
      FlutterNativeSplash.preserve(widgetsBinding: binding);

      // flutter_svg caches 100 parsed pictures by default, and the skin tone
      // is part of the cache key, so the avatar picker alone can address
      // 28 x 6 combinations. 150 covers a full sweep of the visible grid plus
      // the avatars on whatever surface the user came from. Deliberately not
      // 240: holding every combination in memory would be paying for a
      // curiosity on the low-end device that matters here.
      svg.cache.maximumSize = 150;

      final results = await Future.wait([
        Firebase.initializeApp(
          options: firebaseOptionsFor(DefaultFirebaseOptions.currentPlatform),
        ),
        initializeDateFormatting('fr_FR'),
        readOnboardingDone(),
      ]);

      await connectFirebaseEmulators();

      // Register the background message handler once Firebase is ready.
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );

      final onboardingDone = results[2] as bool;

      if (reportCrashes) {
        final crashlytics = FirebaseCrashlytics.instance;
        // Disable Crashlytics collection in debug builds. On the x86_64 (Rosetta)
        // iOS simulator, Crashlytics' on-demand stack unwinding segfaults the
        // process whenever an error is recorded, so recordError() itself crashes
        // the app. Off in debug keeps the simulator usable; stays on in release.
        await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);

        // Flutter framework errors (widget build failures, layout overflows, etc.)
        FlutterError.onError = (details) {
          FlutterError.presentError(details);
          crashlytics.recordFlutterFatalError(details);
        };

        // Platform-level errors (native crashes, unhandled platform exceptions)
        PlatformDispatcher.instance.onError = (error, stack) {
          crashlytics.recordError(error, stack, fatal: true);
          return true; // prevents app termination
        };
      }

      final container = ProviderContainer(
        overrides: [onboardingDoneProvider.overrideWith((_) => onboardingDone)],
      );
      // The splash stays until the session is known, so a signed-in user never
      // sees the guest home first; a slow network cannot hold it past 4 s.
      var splashGone = false;
      void dropSplash() {
        if (splashGone) return;
        splashGone = true;
        FlutterNativeSplash.remove();
      }

      container.listen(authNotifierProvider, (_, next) {
        if (!next.isLoading) dropSplash();
      }, fireImmediately: true);
      Timer(const Duration(seconds: 4), dropSplash);
      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const OutalmaServiceApp(),
        ),
      );
    },
    (error, stack) {
      if (reportCrashes) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      } else {
        debugPrint('[main] uncaught error: $error\n$stack');
      }
    },
  );
}
