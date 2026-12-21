// Re-dose alarm: one state machine for every tab and every platform
// =================================================================
//
// WHAT IT DOES (v0.4.47)
// When the configured interval since the last recorded delivery elapses,
// an alarm EPISODE begins. It has two phases:
//
//   ringing   the app's own tone repeats, for at most [kRingLimit]
//             (5 minutes) - "after five minutes the user should have
//             acted, there is no need to ring forever" (maintainer)
//   quiet     the tone has stopped, the banner stays: "something happened"
//             must remain visible until someone acknowledges it
//
// The episode ends only by a tap: "Delivery now" (records the new delivery
// and restarts the interval) or "Stop alarm" (acknowledges without a new
// delivery). Nothing ends it on a timer.
//
// WHO PRODUCES THE SOUND
// Not this class. Android schedules the whole episode with the OS the
// moment the delivery is recorded (notification_service.dart): an insistent
// notification with the app's tone, removed by the system after the ring
// limit. The web build places the tone on the AudioContext clock in advance
// (alarm_sound_web.dart). Both therefore ring on time even when no Dart code
// runs - app in the background, tab throttled. This class keeps the
// in-app side in step: it shows the banner, and when the user acknowledges
// it cancels the notification / stops the web tone.
//
// WHY IT IS NOT IN THE CARDIOPLEGIA SCREEN ANY MORE
// The screen's State is disposed as soon as another tab is shown
// (TabBarView keeps no state alive), and it took the in-app alert with it:
// on web the reminder did not fire at all while the user was on another
// tab, and leaving the tab dismissed the banner. The episode now lives here,
// the banner is drawn above the whole app (widgets/in_app_alert.dart), and
// the timestamp stays in PatientData as before.
//
// TESTABILITY
// The clock and every side effect are injected ([AlarmOutputs]), so the
// state machine is tested without platform channels or real time
// (test/cardioplegia_alarm_test.dart).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../i18n/app_strings.dart';
import '../models/cardioplegia_alarm_settings.dart';
import '../models/patient_data.dart';
import 'notification_service.dart';

import 'alarm_sound_stub.dart'
    if (dart.library.js_interop) 'alarm_sound_web.dart';

enum CardioplegiaAlarmPhase { ringing, quiet }

/// One raised alarm. [occurrence] counts the trigger points since the
/// delivery (1 = first interval); 0 marks the test alarm.
@immutable
class CardioplegiaAlarmEpisode {
  final int occurrence;
  final DateTime dueAt;
  final Duration ringFor;

  const CardioplegiaAlarmEpisode({
    required this.occurrence,
    required this.dueAt,
    required this.ringFor,
  });

  bool get isTest => occurrence == 0;

  /// True when the episode was meant to ring at all (sound or vibration on).
  bool get rings => ringFor > Duration.zero;

  CardioplegiaAlarmPhase phaseAt(DateTime now) =>
      now.difference(dueAt) < ringFor
          ? CardioplegiaAlarmPhase.ringing
          : CardioplegiaAlarmPhase.quiet;
}

/// Everything the controller does to the outside world. The default
/// implementation talks to the notification plugin, Web Audio and the
/// haptics channel; tests record the calls instead.
class AlarmOutputs {
  const AlarmOutputs();

  Future<void> schedule({
    required DateTime from,
    required CardioplegiaAlarmSettings settings,
    required Duration ringFor,
    required int acknowledgedUpTo,
  }) =>
      CardioplegiaNotifications.instance.scheduleReminders(
        from: from,
        intervalMinutes: settings.triggerMinutes,
        repeat: settings.repeat,
        sound: settings.sound,
        vibration: settings.vibration,
        ringFor: ringFor,
        title: t('cardio_alarm_notif_title'),
        body: t('cardio_alarm_notif_body'),
        followUpTitle: t('cardio_alarm_followup_title'),
        followUpBody: (due) =>
            t('cardio_alarm_followup_body').replaceAll('{time}', formatClock(due)),
        acknowledgedUpTo: acknowledgedUpTo,
      );

  Future<void> cancelScheduled() => CardioplegiaNotifications.instance.cancelAll();

  Future<void> cancelUpTo(int occurrence) =>
      CardioplegiaNotifications.instance.cancelOccurrencesUpTo(occurrence);

  Future<void> showTest({
    required CardioplegiaAlarmSettings settings,
    required Duration ringFor,
  }) =>
      CardioplegiaNotifications.instance.showTestAlarm(
        sound: settings.sound,
        vibration: settings.vibration,
        ringFor: ringFor,
        title: t('cardio_alarm_test_title'),
        body: t('cardio_alarm_test_body'),
      );

  Future<void> cancelTest() => CardioplegiaNotifications.instance.cancelTestAlarm();

  /// Web only (a no-op elsewhere): browsers cannot schedule notifications.
  Future<void> notifyNow() => CardioplegiaNotifications.instance.showNow(
        title: t('cardio_alarm_notif_title'),
        body: t('cardio_alarm_notif_body'),
      );

  void haptic() => unawaited(HapticFeedback.heavyImpact());

  Future<void> primeSound() => AlarmSound.prime();
  void scheduleSound(List<AlarmSoundWindow> windows) => AlarmSound.schedule(windows);
  void silenceSound(DateTime now) => AlarmSound.silence(now);
  void cancelSound() => AlarmSound.cancelAll();
  Future<void> startTestSound(Duration duration) => AlarmSound.startTest(duration);
  void stopTestSound() => AlarmSound.stopTest();
}

/// 24-hour HH:MM in local time, for "due since 14:05".
String formatClock(DateTime t) {
  final l = t.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.hour)}:${two(l.minute)}';
}

class CardioplegiaAlarm extends ChangeNotifier {
  static final CardioplegiaAlarm instance = CardioplegiaAlarm._(
      DateTime.now, const AlarmOutputs(), CardioplegiaAlarmSettings.instance);

  CardioplegiaAlarm._(this._clock, this._out, this._settings);

  @visibleForTesting
  factory CardioplegiaAlarm.forTesting({
    required DateTime Function() clock,
    required AlarmOutputs outputs,
    CardioplegiaAlarmSettings? settings,
  }) =>
      CardioplegiaAlarm._(
          clock, outputs, settings ?? CardioplegiaAlarmSettings.instance);

  /// The longest an alarm rings before it falls silent.
  static const Duration kRingLimit = Duration(minutes: 5);

  /// How long one occurrence rings: the ring limit, but never into the next
  /// occurrence when "repeat" is on with an interval shorter than that -
  /// two overlapping loops would play at once. Zero when neither sound nor
  /// vibration is wanted.
  static Duration ringDuration({
    required double triggerMinutes,
    required bool repeat,
    required bool sound,
    required bool vibration,
  }) {
    if (!sound && !vibration) return Duration.zero;
    final interval = Duration(seconds: (triggerMinutes * 60).round());
    return repeat && interval < kRingLimit ? interval : kRingLimit;
  }

  /// Trigger point [n] (1-based) after a delivery at [lastDose]. Same
  /// arithmetic as the OS schedule in scheduleReminders(), so the in-app
  /// episode and the notification agree on which occurrence is which.
  static DateTime occurrenceTime(DateTime lastDose, double triggerMinutes, int n) =>
      lastDose.add(Duration(seconds: (triggerMinutes * 60 * n).round()));

  final DateTime Function() _clock;
  final AlarmOutputs _out;
  final CardioplegiaAlarmSettings _settings;

  PatientData? _patient;
  bool _listening = false;

  /// Trigger points already raised for the current delivery.
  int _raised = 0;
  CardioplegiaAlarmEpisode? _episode;
  CardioplegiaAlarmPhase? _shownPhase;

  CardioplegiaAlarmEpisode? get episode => _episode;
  CardioplegiaAlarmPhase? get phase => _episode?.phaseAt(_clock());
  DateTime? get lastDeliveryAt => _patient?.cardioplegiaLastDoseAt;
  DateTime now() => _clock();

  /// Whether something has to call [tick] regularly: a delivery is being
  /// timed with the alarm on, or an episode is on screen.
  bool get needsTicking =>
      _episode != null ||
      (_settings.enabled && _patient?.cardioplegiaLastDoseAt != null);

  // ── Wiring ──────────────────────────────────────────────────────────────

  /// Binds the case data. Called by MainScreen, which owns PatientData.
  void attach(PatientData patient) {
    _patient = patient;
    if (!_listening) {
      _settings.addListener(_onSettingsChanged);
      _listening = true;
    }
  }

  void detach() {
    if (_listening) {
      _settings.removeListener(_onSettingsChanged);
      _listening = false;
    }
    _patient = null;
  }

  void _onSettingsChanged() {
    final last = _patient?.cardioplegiaLastDoseAt;
    if (!_settings.enabled) {
      if (_episode != null && !_episode!.isTest) _clearEpisode();
    } else if (last != null) {
      // A changed interval moves the trigger points. Occurrences that are
      // no longer in the past count as not raised yet - otherwise
      // lengthening 10 -> 15 min at minute 12 would skip the 15-min alarm,
      // because the 10-min one had already been counted.
      final due = _dueCount(last);
      if (_raised > due) _raised = due;
    }
    unawaited(reschedule());
    notifyListeners();
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  /// "Delivery now", from the timer card or the banner.
  Future<void> recordDelivery([PatientData? patient]) async {
    // First, while the tap's user activation is still fresh: browsers only
    // start audio after a gesture.
    final primed = _out.primeSound();
    if (patient != null) _patient = patient;
    final pd = _patient;
    if (pd == null) return;
    pd.cardioplegiaLastDoseAt = _clock();
    _raised = 0;
    _clearEpisode(notify: false);
    notifyListeners();
    await reschedule();
    await primed;
  }

  /// "Reset" on the timer card: no delivery is being timed any more.
  Future<void> resetDelivery([PatientData? patient]) async {
    if (patient != null) _patient = patient;
    _patient?.cardioplegiaLastDoseAt = null;
    _raised = 0;
    _clearEpisode(notify: false);
    notifyListeners();
    await reschedule();
  }

  /// "Stop alarm": acknowledges the episode on screen without recording a
  /// delivery. Stops the tone; with "repeat" the next interval still rings.
  Future<void> acknowledge() async {
    final ep = _episode;
    if (ep == null) return;
    // A test episode is torn down by _clearEpisode() itself.
    _clearEpisode(notify: false);
    notifyListeners();
    if (!ep.isTest) {
      _out.silenceSound(_clock());
      await _out.cancelUpTo(ep.occurrence);
    }
  }

  /// The test button: the real alarm, now. Ignored while a real episode is
  /// on screen - the user is being alarmed already.
  Future<void> startTest() async {
    if (_episode != null && !_episode!.isTest) return;
    final primed = _out.primeSound();
    final ringFor = ringDuration(
      triggerMinutes: _settings.triggerMinutes,
      repeat: false,
      sound: _settings.sound,
      vibration: _settings.vibration,
    );
    _out.stopTestSound();
    _episode = CardioplegiaAlarmEpisode(occurrence: 0, dueAt: _clock(), ringFor: ringFor);
    _shownPhase = _episode!.phaseAt(_clock());
    notifyListeners();
    if (_settings.vibration) _out.haptic();
    await primed;
    if (_settings.sound) await _out.startTestSound(ringFor);
    await _out.showTest(settings: _settings, ringFor: ringFor);
  }

  /// Unlocks audio from a user gesture (web) without changing anything.
  Future<void> primeSound() => _out.primeSound();

  /// Brings what the OS and the audio clock hold in line with the current
  /// delivery and settings. Called on every change of either.
  Future<void> reschedule() async {
    final last = _patient?.cardioplegiaLastDoseAt;
    if (!_settings.enabled || last == null) {
      _out.cancelSound();
      await _out.cancelScheduled();
      return;
    }
    final ringFor = _ringFor();
    final acknowledgedUpTo = _acknowledgedUpTo();
    await _out.schedule(
      from: last,
      settings: _settings,
      ringFor: ringFor,
      acknowledgedUpTo: acknowledgedUpTo,
    );
    if (_settings.sound) {
      _out.scheduleSound(soundWindows(
        lastDose: last,
        triggerMinutes: _settings.triggerMinutes,
        repeat: _settings.repeat,
        ringFor: ringFor,
        now: _clock(),
        acknowledgedUpTo: acknowledgedUpTo,
      ));
    } else {
      _out.cancelSound();
    }
  }

  /// The ringing periods the web tone has to cover: one per scheduled
  /// occurrence, the same count the OS schedule uses. Occurrences already
  /// acknowledged and periods already over are left out.
  @visibleForTesting
  static List<AlarmSoundWindow> soundWindows({
    required DateTime lastDose,
    required double triggerMinutes,
    required bool repeat,
    required Duration ringFor,
    required DateTime now,
    int acknowledgedUpTo = 0,
  }) {
    if (ringFor <= Duration.zero) return const [];
    final count = repeat ? CardioplegiaNotifications.maxScheduledOccurrences : 1;
    return [
      for (var n = acknowledgedUpTo + 1; n <= count; n++)
        if (occurrenceTime(lastDose, triggerMinutes, n).add(ringFor).isAfter(now))
          (
            start: occurrenceTime(lastDose, triggerMinutes, n),
            stop: occurrenceTime(lastDose, triggerMinutes, n).add(ringFor),
          ),
    ];
  }

  // ── Clock ───────────────────────────────────────────────────────────────

  /// Advances the state machine. Idempotent and cheap; the banner host
  /// calls it every second while [needsTicking].
  void tick() {
    final now = _clock();
    final last = _patient?.cardioplegiaLastDoseAt;
    if (_settings.enabled && last != null) {
      final due = _dueCount(last);
      if (due > _raised) {
        _raised = due;
        final ep = CardioplegiaAlarmEpisode(
          occurrence: due,
          dueAt: occurrenceTime(last, _settings.triggerMinutes, due),
          ringFor: _ringFor(),
        );
        _episode = ep;
        _shownPhase = ep.phaseAt(now);
        // Only announce what is actually ringing now. When the app comes
        // back long after the trigger point (background, killed and
        // restored), the banner appears quietly; the OS has rung already.
        if (_shownPhase == CardioplegiaAlarmPhase.ringing) {
          if (_settings.vibration) _out.haptic();
          unawaited(_out.notifyNow());
        }
        notifyListeners();
        return;
      }
    }
    final ep = _episode;
    if (ep != null) {
      final p = ep.phaseAt(now);
      if (p != _shownPhase) {
        _shownPhase = p;
        notifyListeners();
      }
    }
  }

  // ── Internals ───────────────────────────────────────────────────────────

  int _dueCount(DateTime last) => CardioplegiaAlarmSettings.expectedFireCount(
        elapsed: _clock().difference(last),
        enabled: _settings.enabled,
        triggerMinutes: _settings.triggerMinutes,
        repeat: _settings.repeat,
      );

  Duration _ringFor() => ringDuration(
        triggerMinutes: _settings.triggerMinutes,
        repeat: _settings.repeat,
        sound: _settings.sound,
        vibration: _settings.vibration,
      );

  /// Occurrences that must not ring again after a reschedule: the one on
  /// screen counts as acknowledged only once the user has acknowledged it,
  /// so a settings change during ringing keeps it ringing.
  int _acknowledgedUpTo() {
    final ep = _episode;
    if (ep != null && !ep.isTest) return ep.occurrence - 1;
    return _raised;
  }

  void _clearEpisode({bool notify = true}) {
    final ep = _episode;
    _episode = null;
    _shownPhase = null;
    if (ep != null && ep.isTest) {
      _out.stopTestSound();
      // Not awaited: clearing must stay synchronous for the callers that
      // notify right after it; a failed cancel is logged by the service.
      unawaited(_out.cancelTest());
    }
    if (notify) notifyListeners();
  }
}
