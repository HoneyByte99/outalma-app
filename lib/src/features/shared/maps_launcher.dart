import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_sheet.dart';

/// Opens an external maps app with directions to the given coordinates.
/// Origin is left unspecified so the maps app uses the user's current GPS.
///
/// On iOS we probe Google Maps / Waze via their URL schemes; if more than one
/// is available we let the user pick. On Android the OS provides a chooser
/// for the universal `https://www.google.com/maps/dir/` URL, so we open it
/// directly.
Future<void> openDirections(
  BuildContext context, {
  required double destLat,
  required double destLng,
  String? destLabel,
}) async {
  final universal = Uri.parse(
    'https://www.google.com/maps/dir/?api=1'
    '&destination=$destLat,$destLng'
    '&travelmode=driving',
  );

  if (kIsWeb) {
    await launchUrl(universal, mode: LaunchMode.externalApplication);
    return;
  }

  if (Platform.isIOS) {
    final options = await _availableIosOptions(
      destLat: destLat,
      destLng: destLng,
      destLabel: destLabel,
    );
    if (options.isEmpty) {
      // Fall back to Apple Plans web URL (always works on iOS).
      await launchUrl(
        Uri.parse('https://maps.apple.com/?daddr=$destLat,$destLng'),
        mode: LaunchMode.externalApplication,
      );
      return;
    }
    if (options.length == 1) {
      await launchUrl(options.first.uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!context.mounted) return;
    final picked = await _pickMapsApp(context, options);
    if (picked != null) {
      await launchUrl(picked.uri, mode: LaunchMode.externalApplication);
    }
    return;
  }

  // Android (and other platforms): the OS chooser will appear for the
  // universal URL when several map apps can handle it.
  await launchUrl(universal, mode: LaunchMode.externalApplication);
}

/// Opens an external maps app *showing* a location (not directions). Used for
/// a service's intervention zone, which the client views rather than travels
/// to. On iOS we open Apple Plans directly via its web scheme (always handled
/// by the Maps app); elsewhere the Google Maps universal "search" URL, which
/// the OS routes to Google Maps or the browser.
Future<void> openLocation(
  BuildContext context, {
  required double lat,
  required double lng,
  String? label,
}) async {
  final Uri uri;
  if (!kIsWeb && Platform.isIOS) {
    uri = Uri.parse(
      'https://maps.apple.com/?ll=$lat,$lng&q=${Uri.encodeComponent(label?.isNotEmpty == true ? label! : '$lat,$lng')}',
    );
  } else {
    uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class _MapsOption {
  const _MapsOption({
    required this.label,
    required this.icon,
    required this.uri,
  });
  final String label;
  final IconData icon;
  final Uri uri;
}

Future<List<_MapsOption>> _availableIosOptions({
  required double destLat,
  required double destLng,
  String? destLabel,
}) async {
  final results = <_MapsOption>[];

  // Apple Plans is always present on iOS.
  results.add(
    _MapsOption(
      label: 'Plans (Apple)',
      icon: Icons.map_outlined,
      uri: Uri.parse('https://maps.apple.com/?daddr=$destLat,$destLng'),
    ),
  );

  final googleScheme = Uri.parse(
    'comgooglemaps://?daddr=$destLat,$destLng&directionsmode=driving',
  );
  if (await canLaunchUrl(googleScheme)) {
    results.add(
      _MapsOption(
        label: 'Google Maps',
        icon: Icons.navigation_outlined,
        uri: googleScheme,
      ),
    );
  }

  final wazeScheme = Uri.parse('waze://?ll=$destLat,$destLng&navigate=yes');
  if (await canLaunchUrl(wazeScheme)) {
    results.add(
      _MapsOption(
        label: 'Waze',
        icon: Icons.alt_route_outlined,
        uri: wazeScheme,
      ),
    );
  }

  return results;
}

Future<_MapsOption?> _pickMapsApp(
  BuildContext context,
  List<_MapsOption> options,
) {
  return showAppSheet<_MapsOption>(
    context: context,
    useSafeArea: false,
    showDragHandle: true,
    // isScrollControlled drops the SDK's 9/16 cap: a keyboard still open when
    // this sheet opens used to leave it 84 px on a 375x667 device, less than
    // the title plus a single 56 px option. The usable height becomes
    // 667 - 291 = 376 px.
    isScrollControlled: true,
    builder: (ctx) {
      return SafeArea(
        // The drag handle sits outside this builder, so the whole body may
        // scroll. It stays the safety net for a long list of map apps, a
        // taller keyboard or a large text scale, where a fixed Column would
        // overflow.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ouvrir avec',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final opt in options)
                ListTile(
                  leading: Icon(opt.icon),
                  title: Text(opt.label),
                  onTap: () => Navigator.of(ctx).pop(opt),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
