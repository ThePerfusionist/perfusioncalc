// Update check, native part: which release is the latest on GitHub?
//
// GitHub answers releases/latest with a redirect to releases/tag/vX.Y.Z. That
// address already is the answer, so the redirect is not followed and nothing
// is downloaded: one request to one host, no body, no cookie kept. The web
// site is no substitute, it carries a new version before the APK exists.
//
// The request says nothing about the device: the user agent is the bare name
// of the app, without version, model or Android release.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'update_platform.dart';

UpdatePlatform createUpdatePlatform() => GitHubReleases();

bool get runsOnAndroid => Platform.isAndroid;

class GitHubReleases extends UpdatePlatform {
  @visibleForTesting
  static final latestRelease =
      Uri.https('github.com', '/ThePerfusionist/perfusioncalc/releases/latest');

  final Uri _address;
  GitHubReleases([Uri? address]) : _address = address ?? latestRelease;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<String> fetchLatestVersion() async {
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..userAgent = 'PerfusionCalc';
    try {
      final request = await client.headUrl(_address).timeout(_timeout);
      request.followRedirects = false;
      final response = await request.close().timeout(_timeout);
      return versionFromRedirect(response.headers.value(HttpHeaders.locationHeader));
    } finally {
      client.close(force: true);
    }
  }

  /// Accepts the address of a release of this repository and nothing else. A
  /// public Wi-Fi that redirects to its login page is not an answer.
  @visibleForTesting
  static String versionFromRedirect(String? location) {
    final match = RegExp(r'^https://github\.com/ThePerfusionist/perfusioncalc'
            r'/releases/tag/v(\d+\.\d+\.\d+)$')
        .firstMatch(location ?? '');
    if (match == null) throw FormatException('no release', location);
    return match.group(1)!;
  }

  /// Nothing to prepare: the browser downloads the APK, Android installs it.
  @override
  Future<bool> prepare(String version) async => true;

  @override
  void reload() {}
}
