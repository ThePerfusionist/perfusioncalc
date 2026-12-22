// Opening links outside the app (v0.4.48)
// =========================================
// Used by the info dialog: the repository opens in the browser, the contact
// address in the mail program.
//
// canLaunchUrl() is deliberately not called first. On Android 11+ it answers
// "no" for everything not declared under <queries> in the manifest, although
// launching would work. Launching and handling the failure needs no manifest
// entry and no permission: the app only hands the address to the system.

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:url_launcher/url_launcher.dart';

/// Replaceable in tests, where no browser or mail program exists.
@visibleForTesting
Future<bool> Function(Uri uri) externalLinkLauncher = _launch;

Future<bool> _launch(Uri uri) => launchUrl(
  uri,
  // The real browser, not a tab embedded in the app.
  mode: LaunchMode.externalApplication,
  // Web: a mailto: opened in a new window leaves an empty tab behind.
  // In the same window the browser hands it over and the app stays put.
  webOnlyWindowName: uri.scheme == 'mailto' ? '_self' : null,
);

/// Opens [uri] outside the app. Returns false if nothing could open it, for
/// example on a phone without a mail program. On the web a missing mail
/// program cannot be detected; the result there is always true.
Future<bool> openExternalLink(Uri uri) async {
  try {
    return await externalLinkLauncher(uri);
  } catch (e) {
    debugPrint('[ExternalLink] could not open $uri: $e');
    return false;
  }
}
