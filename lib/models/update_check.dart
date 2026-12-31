// Update check (v0.4.56)
// ======================
// Decides when to look for a new version and what to tell the user. What the
// build may do depends on how it was published:
//
//   web      perfusioncalc.de, in the browser or from the home screen: asks
//            its own server on every start, and weekly while it stays open.
//   apk      Android app as an APK: asks GitHub once a week, if the user said
//            yes to it. The only build that declares the INTERNET permission.
//   play     Android app from Google Play: asks nobody. Play brings the
//            updates, and its policy allows no other way.
//   windows  offline package: asks nobody, goes by its own age.
//   none     iOS and desktop builds: no check and nothing in the menu.
//
// What leaves the device is the request itself, without the installed version
// and without anything entered: the comparison happens here. Reasoning and
// legal basis: docs/UPDATE_CHECK_PRIVACY.md.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart' show kAppVersion;
import '../utils/update_platform.dart';

enum UpdateChannel {
  web,
  apk,
  play,
  windows,
  none;

  /// Set by the release workflow, see .github/workflows/release.yml.
  static UpdateChannel get ofThisBuild => parse(const String.fromEnvironment('UPDATE_CHANNEL'),
      isWeb: kIsWeb, isAndroid: runsOnAndroid);

  /// An APK built locally behaves like the one from GitHub, so that what is
  /// tried out is what gets published. The bundle for Google Play has to say
  /// so; Gradle refuses to build it otherwise (android/app/build.gradle.kts).
  @visibleForTesting
  static UpdateChannel parse(String define, {required bool isWeb, required bool isAndroid}) {
    if (isWeb) return define == 'windows' ? windows : web;
    if (isAndroid) return define == 'play' ? play : apk;
    return none;
  }
}

/// The strip above the tabs.
enum UpdateHint {
  none,

  /// apk: may the app ask GitHub once a week? For everybody who was not asked
  /// in the short guide, above all after an update from an older version.
  question,

  /// web, apk: a newer version is ready.
  available,

  /// windows: this package is older than six months.
  outdated,
}

/// How a check ended.
enum UpdateResult { current, available, loading, failed }

class UpdateCheck extends ChangeNotifier {
  static const _kAuto = 'update_auto';
  static const _kConsent = 'update_consent';
  static const _kLastCheck = 'update_last_check';
  static const _kFound = 'update_found';
  static const _kQuietUntil = 'update_quiet_until';

  /// Which wording of `update_notice` a yes was given to: 1 up to v0.5.0, 2 names
  /// the person responsible. If a later one covers more than before (another
  /// recipient, more data), a yes to an older one no longer counts and the app
  /// has to ask again.
  static const noticeVersion = 2;

  static const interval = Duration(days: 7);

  /// Without an answer the check stays due. This is the shortest time between
  /// two attempts, and [_tick] the longest while the app is open.
  static const _retryAfter = Duration(minutes: 10);
  static const _tick = Duration(minutes: 15);

  /// Months until the offline package points out its age.
  static const packageMonths = 6;

  static UpdateCheck instance = UpdateCheck();

  UpdateCheck({
    UpdateChannel? channel,
    UpdatePlatform? platform,
    this.currentVersion = kAppVersion,
    String buildDate = const String.fromEnvironment('BUILD_DATE'),
    DateTime Function()? now,
  })  : channel = channel ?? UpdateChannel.ofThisBuild,
        buildDate = DateTime.tryParse(buildDate),
        _platform = platform ?? createUpdatePlatform(),
        _now = now ?? DateTime.now;

  final UpdateChannel channel;
  final String currentVersion;

  /// Day the offline package was built; null in every other build.
  final DateTime? buildDate;
  final UpdatePlatform _platform;
  final DateTime Function() _now;

  /// Whether this build ever asks a server.
  bool get asksServer => channel == UpdateChannel.web || channel == UpdateChannel.apk;

  /// Whether there is anything to switch off.
  bool get hasSwitch => asksServer || channel == UpdateChannel.windows;

  /// "Later" on the offline package lasts longer: its hint repeats what the
  /// user already knows, on a computer that may have no internet.
  Duration get quietPeriod =>
      channel == UpdateChannel.windows ? const Duration(days: 30) : interval;

  /// The answer of the user, null as long as there is none.
  bool? _choice;

  /// Day of the yes and wording it was given to, "2026-12-31, notice 2", so that
  /// the consent can be shown (Art. 7(1) GDPR). It stays on the device. Null
  /// after a no, and for a yes from before v0.5.1.
  String? _consent;

  /// Without an answer the APK does not ask GitHub. Web and offline package
  /// contact nobody new, so their hint is on until it is switched off.
  bool get automatic => _choice ?? channel != UpdateChannel.apk;

  /// Whether the user still has to say yes or no.
  bool get needsChoice => channel == UpdateChannel.apk && _choice == null;

  DateTime? _lastCheck;
  DateTime? _lastTry;
  DateTime? _quietUntil;
  Timer? _timer;

  String? _found;

  /// The newer version, once one has been found.
  String? get newVersion => _found;

  /// Whether [newVersion] can be started right away. On the web it has to be
  /// in the offline cache first, otherwise a reload brings back the old one.
  bool _ready = false;

  Future<void> load() async {
    if (!hasSwitch) return;
    try {
      final p = await SharedPreferences.getInstance();
      _choice = p.getBool(_kAuto);
      _consent = p.getString(_kConsent);
      _lastCheck = _time(p.getInt(_kLastCheck));
      _quietUntil = _time(p.getInt(_kQuietUntil));
      final found = p.getString(_kFound);
      if (found != null && isNewer(found, currentVersion)) {
        _found = found;
        _ready = true;
      } else if (found != null) {
        await p.remove(_kFound); // updated in the meantime
      }
    } catch (_) {
      // Storage unavailable or a value of a foreign type: the defaults hold.
    }
  }

  static DateTime? _time(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);

  UpdateHint get hint {
    if (needsChoice) return UpdateHint.question;
    if (!automatic) return UpdateHint.none;
    // A date further away than "Later" ever sets comes from a wrong clock.
    final quiet = _quietUntil;
    final now = _now();
    if (quiet != null && now.isBefore(quiet) && !quiet.isAfter(now.add(quietPeriod))) {
      return UpdateHint.none;
    }
    if (_found != null && _ready) return UpdateHint.available;
    return isPackageOld ? UpdateHint.outdated : UpdateHint.none;
  }

  bool get isPackageOld {
    final built = buildDate;
    return channel == UpdateChannel.windows &&
        built != null &&
        !_now().isBefore(DateTime(built.year, built.month + packageMonths, built.day));
  }

  // ── Checking ───────────────────────────────────────────────────────────────

  /// Starts looking while the app is open. There is no background job: a
  /// closed app asks nobody.
  void start() {
    if (!asksServer || _timer != null) return;
    _timer = Timer.periodic(_tick, (_) => unawaited(checkIfDue()));
    _platform.onOnline = () {
      _lastTry = null;
      unawaited(checkIfDue());
    };
    unawaited(checkIfDue());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _platform.onOnline = null;
  }

  bool get _isDue {
    final last = _lastCheck;
    final now = _now();
    // "In the future" only happens after the clock was wrong.
    return last == null || last.isAfter(now) || !now.isBefore(last.add(interval));
  }

  /// The automatic check. Without an answer it stays due.
  Future<void> checkIfDue() async {
    if (!asksServer || !automatic || !_isDue) return;
    final tried = _lastTry;
    if (tried != null && _now().difference(tried).abs() < _retryAfter) return;
    await checkNow();
  }

  Future<UpdateResult>? _running;

  /// Checks right away, on request of the user or because it is due. A second
  /// call while one is running gets the same answer.
  Future<UpdateResult> checkNow() => _running ??= _check().whenComplete(() => _running = null);

  Future<UpdateResult> _check() async {
    if (!asksServer) return UpdateResult.failed;
    _lastTry = _now();
    final String latest;
    try {
      latest = await _platform.fetchLatestVersion();
      if (!isVersion(latest)) throw FormatException('not a version', latest);
    } catch (e) {
      // Offline, a login page of a public Wi-Fi, GitHub not reachable.
      debugPrint('[UpdateCheck] no answer: $e');
      return UpdateResult.failed;
    }
    _lastCheck = _now();
    final newer = isNewer(latest, currentVersion);
    if (latest != _found) _ready = false;
    _found = newer ? latest : null;
    await _store();
    if (!newer) {
      notifyListeners();
      return UpdateResult.current;
    }
    if (!_ready) {
      _loadingFailed = false;
      final prepared = _platform.prepare(latest);
      // Usually there already: the browser looks for a new version itself
      // when the app starts.
      _ready = await prepared.timeout(const Duration(seconds: 3), onTimeout: () {
        unawaited(_waitFor(prepared, latest));
        return false;
      });
    }
    notifyListeners();
    return _ready ? UpdateResult.available : UpdateResult.loading;
  }

  /// web: the new version is still being written to the offline cache.
  Future<void> _waitFor(Future<bool> prepared, String version) async {
    final ready = await prepared;
    if (_found != version) return;
    _ready = ready;
    _loadingFailed = !ready;
    // Loading broke off: due again.
    if (!ready) _lastCheck = null;
    notifyListeners();
  }

  bool _loadingFailed = false;

  /// How far a check that ended with [UpdateResult.loading] has come since.
  UpdateResult get loadingProgress => _ready
      ? UpdateResult.available
      : _loadingFailed
          ? UpdateResult.failed
          : UpdateResult.loading;

  // ── Choices of the user ────────────────────────────────────────────────────

  Future<void> later() async {
    _quietUntil = _now().add(quietPeriod);
    notifyListeners();
    await _store();
  }

  /// Yes or no, from the short guide, the strip or the switch in the menu. No
  /// deletes everything the check has stored except the answer itself.
  Future<void> setAutomatic(bool value) async {
    if (_choice == value) return;
    _choice = value;
    _consent = value && channel == UpdateChannel.apk
        ? '${_now().toIso8601String().substring(0, 10)}, notice $noticeVersion'
        : null;
    _lastCheck = null;
    _lastTry = null;
    _quietUntil = null;
    if (!value) _found = null;
    notifyListeners();
    await _store();
    if (value) unawaited(checkIfDue());
  }

  void reload() => _platform.reload();

  /// Writes the current state. The web asks on every start anyway, so nothing
  /// about its checks is stored there; on Android nothing without a yes, not
  /// even after a check by hand.
  Future<void> _store() async {
    final keep = channel == UpdateChannel.apk && automatic;
    try {
      final p = await SharedPreferences.getInstance();
      Future<void> put(String key, Object? value) => switch (value) {
            final bool v => p.setBool(key, v),
            final int v => p.setInt(key, v),
            final String v => p.setString(key, v),
            _ => p.remove(key),
          };
      await put(_kAuto, _choice);
      await put(_kConsent, _consent);
      await put(_kLastCheck, keep ? _lastCheck?.millisecondsSinceEpoch : null);
      await put(_kFound, keep ? _found : null);
      await put(_kQuietUntil, _quietUntil?.millisecondsSinceEpoch);
    } catch (_) {
      // Not persisted -> the choice still applies for this session.
    }
  }

  // ── Version numbers ────────────────────────────────────────────────────────

  static final _version = RegExp(r'^(\d{1,4})\.(\d{1,4})\.(\d{1,4})$');

  static bool isVersion(String s) => _version.hasMatch(s);

  /// Compares number by number, so that 0.4.100 is newer than 0.4.99.
  static bool isNewer(String candidate, String installed) {
    final a = _version.firstMatch(candidate), b = _version.firstMatch(installed);
    if (a == null || b == null) return false;
    for (var i = 1; i <= 3; i++) {
      final diff = int.parse(a.group(i)!) - int.parse(b.group(i)!);
      if (diff != 0) return diff > 0;
    }
    return false;
  }
}
