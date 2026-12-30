// Update check, web part: which version does our own server have, and is it in
// the offline cache yet?
//
// version.json is written by `flutter build web`. web/sw.js passes the request
// through to the network; the copy in its cache belongs to the build that is
// stored for offline use. Comparing the two tells whether a reload will start
// the new version: until the new service worker has taken over, it would only
// bring back the old one.

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'update_platform.dart';

UpdatePlatform createUpdatePlatform() => _Website();

bool get runsOnAndroid => false;

class _Website extends UpdatePlatform {
  _Website() {
    web.window.addEventListener('online', ((web.Event _) => onOnline?.call()).toJS);
  }

  static const _file = 'version.json';

  /// The complete build has to be downloaded, on a phone network if need be.
  static const _loadingTime = Duration(minutes: 5);

  @override
  Future<String> fetchLatestVersion() async {
    final response = await web.window
        .fetch(_file.toJS, web.RequestInit(cache: 'no-store'))
        .toDart
        .timeout(const Duration(seconds: 15));
    if (!response.ok) throw StateError('$_file: ${response.status}');
    return _versionIn(response);
  }

  Future<String> _versionIn(web.Response response) async {
    final json = jsonDecode((await response.text().toDart).toDart);
    if (json case {'version': final String version}) return version;
    throw const FormatException('$_file without a version');
  }

  /// The version stored for offline use, null if there is none.
  Future<String?> _cachedVersion() async {
    try {
      final hit = await web.window.caches.match(_file.toJS).toDart;
      return hit == null ? null : await _versionIn(hit);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> prepare(String version) async {
    // Private windows of some browsers have no service worker. Every start
    // comes from the server there, so there is nothing to wait for.
    if (!(web.window.navigator as JSObject).has('serviceWorker')) return true;
    final workers = web.window.navigator.serviceWorker;
    final registration = await workers.getRegistration().toDart;
    if (registration == null) return true;

    // Makes the browser look at sw.js and install the new one. Shortly after
    // a start it is already doing that by itself.
    unawaited(registration.update().toDart.then((_) {}, onError: (_) {}));

    // Looked at once a second instead of waiting for an event: the new worker
    // announces itself (controllerchange) BEFORE it has deleted the old cache,
    // and until then the old version is what caches.match() finds first.
    final giveUp = DateTime.now().add(_loadingTime);
    while (await _cachedVersion() != version) {
      if (DateTime.now().isAfter(giveUp)) return false;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return true;
  }

  @override
  void reload() => web.window.location.reload();
}
