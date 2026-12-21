// Tests for the re-dose alarm (v0.4.47)
// =====================================
// Maintainer request: a continuous alarm with the app's own tone instead of
// the one-off notification sound, which the user has to stop by hand; the
// tone stops by itself after 5 minutes, but the notice on screen stays so
// the user still sees "something happened" afterwards.
//
// What each group pins down:
//   * the arithmetic shared with the OS schedule (ring time, trigger points,
//     the web tone's ringing periods),
//   * the state machine: ringing -> quiet after the ring limit, and NOTHING
//     ends an episode except a tap,
//   * the banner: above every route and dialog, stays after the tone has
//     stopped, and its two buttons do what they say.
//
// The clock and every side effect are injected, so no test waits five real
// minutes and none needs a platform channel.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/models/cardioplegia_alarm_settings.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/utils/alarm_sound_stub.dart';
import 'package:perfusion_calc/utils/cardioplegia_alarm.dart';
import 'package:perfusion_calc/widgets/in_app_alert.dart';

/// Records what the controller asks of the outside world.
class FakeOutputs extends AlarmOutputs {
  final List<String> calls = [];
  List<AlarmSoundWindow> lastWindows = const [];
  DateTime? scheduledFrom;
  int? acknowledgedUpTo;
  Duration? scheduledRingFor;

  int count(String name) => calls.where((c) => c == name).length;

  @override
  Future<void> schedule({
    required DateTime from,
    required CardioplegiaAlarmSettings settings,
    required Duration ringFor,
    required int acknowledgedUpTo,
  }) async {
    calls.add('schedule');
    scheduledFrom = from;
    scheduledRingFor = ringFor;
    this.acknowledgedUpTo = acknowledgedUpTo;
  }

  @override
  Future<void> cancelScheduled() async => calls.add('cancelScheduled');
  @override
  Future<void> cancelUpTo(int occurrence) async => calls.add('cancelUpTo:$occurrence');
  @override
  Future<void> showTest({
    required CardioplegiaAlarmSettings settings,
    required Duration ringFor,
  }) async =>
      calls.add('showTest');
  @override
  Future<void> cancelTest() async => calls.add('cancelTest');
  @override
  Future<void> notifyNow() async => calls.add('notifyNow');
  @override
  void haptic() => calls.add('haptic');
  @override
  Future<void> primeSound() async => calls.add('primeSound');
  @override
  void scheduleSound(List<AlarmSoundWindow> windows) {
    calls.add('scheduleSound');
    lastWindows = windows;
  }

  @override
  void silenceSound(DateTime now) => calls.add('silenceSound');
  @override
  void cancelSound() => calls.add('cancelSound');
  @override
  Future<void> startTestSound(Duration duration) async => calls.add('startTestSound');
  @override
  void stopTestSound() => calls.add('stopTestSound');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final st = CardioplegiaAlarmSettings.instance;
  final t0 = DateTime(2026, 12, 21, 10, 0, 0);

  late DateTime now;
  late FakeOutputs out;
  late PatientData pd;
  late CardioplegiaAlarm alarm;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleNotifier.instance.setLocale(AppLocale.en);
    await st.setEnabled(true);
    await st.setTriggerMinutes(15);
    await st.setSound(true);
    await st.setVibration(true);
    await st.setRepeat(false);
    now = t0;
    out = FakeOutputs();
    pd = PatientData();
    alarm = CardioplegiaAlarm.forTesting(clock: () => now, outputs: out);
    alarm.attach(pd);
  });

  tearDown(() async {
    alarm.detach();
    await st.setEnabled(false);
  });

  /// Records a delivery at [t0] and moves the clock [after] past it.
  Future<void> deliveredAndWaited(Duration after) async {
    await alarm.recordDelivery();
    now = t0.add(after);
    alarm.tick();
  }

  group('Arithmetic shared with the OS schedule', () {
    test('Rings for 5 minutes by default', () {
      expect(CardioplegiaAlarm.kRingLimit, const Duration(minutes: 5));
      expect(
          CardioplegiaAlarm.ringDuration(
              triggerMinutes: 15, repeat: false, sound: true, vibration: true),
          const Duration(minutes: 5));
    });

    test('With "repeat" it never rings into the next interval', () {
      expect(
          CardioplegiaAlarm.ringDuration(
              triggerMinutes: 3, repeat: true, sound: true, vibration: false),
          const Duration(minutes: 3));
      // Without repeat there is no next interval to collide with.
      expect(
          CardioplegiaAlarm.ringDuration(
              triggerMinutes: 3, repeat: false, sound: true, vibration: false),
          const Duration(minutes: 5));
    });

    test('Neither sound nor vibration: nothing rings', () {
      expect(
          CardioplegiaAlarm.ringDuration(
              triggerMinutes: 15, repeat: false, sound: false, vibration: false),
          Duration.zero);
    });

    test('Trigger points are multiples of the interval after the delivery', () {
      expect(CardioplegiaAlarm.occurrenceTime(t0, 15, 1), t0.add(const Duration(minutes: 15)));
      expect(CardioplegiaAlarm.occurrenceTime(t0, 17.5, 2), t0.add(const Duration(minutes: 35)));
    });

    test('Web tone: one ringing period without repeat', () {
      final w = CardioplegiaAlarm.soundWindows(
          lastDose: t0, triggerMinutes: 15, repeat: false,
          ringFor: const Duration(minutes: 5), now: t0);
      expect(w, hasLength(1));
      expect(w.single.start, t0.add(const Duration(minutes: 15)));
      expect(w.single.stop, t0.add(const Duration(minutes: 20)));
    });

    test('Web tone: as many periods as the OS schedules, minus acknowledged and past ones', () {
      final all = CardioplegiaAlarm.soundWindows(
          lastDose: t0, triggerMinutes: 15, repeat: true,
          ringFor: const Duration(minutes: 5), now: t0);
      expect(all, hasLength(12));
      // At minute 33: the first period is over, the second rings now.
      final later = CardioplegiaAlarm.soundWindows(
          lastDose: t0, triggerMinutes: 15, repeat: true,
          ringFor: const Duration(minutes: 5),
          now: t0.add(const Duration(minutes: 33)));
      expect(later.first.start, t0.add(const Duration(minutes: 30)));
      // The second one acknowledged: it must not ring again.
      final acked = CardioplegiaAlarm.soundWindows(
          lastDose: t0, triggerMinutes: 15, repeat: true,
          ringFor: const Duration(minutes: 5),
          now: t0.add(const Duration(minutes: 33)), acknowledgedUpTo: 2);
      expect(acked.first.start, t0.add(const Duration(minutes: 45)));
    });

    test('Web tone: nothing to schedule when nothing rings', () {
      expect(
          CardioplegiaAlarm.soundWindows(
              lastDose: t0, triggerMinutes: 15, repeat: true,
              ringFor: Duration.zero, now: t0),
          isEmpty);
    });

    test('"Due since" uses a 24-hour clock', () {
      expect(formatClock(DateTime(2026, 1, 1, 7, 5)), '07:05');
      expect(formatClock(DateTime(2026, 1, 1, 23, 59)), '23:59');
    });
  });

  group('Episode', () {
    test('Nothing before the trigger point', () async {
      await deliveredAndWaited(const Duration(minutes: 14, seconds: 59));
      expect(alarm.episode, isNull);
    });

    test('At the trigger point it rings, with haptics and the web notification', () async {
      await deliveredAndWaited(const Duration(minutes: 15));
      expect(alarm.episode, isNotNull);
      expect(alarm.episode!.occurrence, 1);
      expect(alarm.phase, CardioplegiaAlarmPhase.ringing);
      expect(out.count('haptic'), 1);
      expect(out.count('notifyNow'), 1);
      // Repeated ticks do not raise it again.
      alarm.tick();
      alarm.tick();
      expect(out.count('notifyNow'), 1);
    });

    test('After 5 minutes the tone stops, but the episode stays', () async {
      await deliveredAndWaited(const Duration(minutes: 15));
      now = t0.add(const Duration(minutes: 19, seconds: 59));
      alarm.tick();
      expect(alarm.phase, CardioplegiaAlarmPhase.ringing);

      var notified = 0;
      alarm.addListener(() => notified++);
      now = t0.add(const Duration(minutes: 20));
      alarm.tick();
      expect(alarm.phase, CardioplegiaAlarmPhase.quiet);
      expect(notified, 1, reason: 'the banner must learn about the phase change');

      // An hour later it is still there - nothing ends it on a timer.
      now = t0.add(const Duration(minutes: 80));
      alarm.tick();
      expect(alarm.episode, isNotNull);
      expect(alarm.phase, CardioplegiaAlarmPhase.quiet);
    });

    test('"Stop alarm" ends it and silences tone and notification', () async {
      await deliveredAndWaited(const Duration(minutes: 16));
      await alarm.acknowledge();
      expect(alarm.episode, isNull);
      expect(out.calls, containsAll(['silenceSound', 'cancelUpTo:1']));
      // The delivery is still being timed; acknowledging is not a delivery.
      expect(pd.cardioplegiaLastDoseAt, t0);
      now = t0.add(const Duration(minutes: 40));
      alarm.tick();
      expect(alarm.episode, isNull, reason: 'without repeat it does not come back');
    });

    test('"Delivery now" records the delivery and restarts the interval', () async {
      await deliveredAndWaited(const Duration(minutes: 17));
      now = t0.add(const Duration(minutes: 17));
      await alarm.recordDelivery();
      expect(alarm.episode, isNull);
      expect(pd.cardioplegiaLastDoseAt, now);
      expect(out.scheduledFrom, now);
      expect(out.lastWindows.single.start, now.add(const Duration(minutes: 15)));

      final delivered = now;
      now = delivered.add(const Duration(minutes: 14));
      alarm.tick();
      expect(alarm.episode, isNull);
      now = delivered.add(const Duration(minutes: 15));
      alarm.tick();
      expect(alarm.episode, isNotNull);
    });

    test('Recording a delivery unlocks audio first (browser gesture rule)', () async {
      await alarm.recordDelivery();
      expect(out.calls.first, 'primeSound');
    });

    test('With repeat the next interval rings again after acknowledging', () async {
      await st.setRepeat(true);
      await deliveredAndWaited(const Duration(minutes: 15));
      await alarm.acknowledge();
      now = t0.add(const Duration(minutes: 29));
      alarm.tick();
      expect(alarm.episode, isNull);
      now = t0.add(const Duration(minutes: 30));
      alarm.tick();
      expect(alarm.episode!.occurrence, 2);
      expect(alarm.phase, CardioplegiaAlarmPhase.ringing);
    });

    test('Back after a long time in the background: shown quietly, not announced', () async {
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 40));
      alarm.tick();
      expect(alarm.episode, isNotNull);
      expect(alarm.phase, CardioplegiaAlarmPhase.quiet);
      expect(out.count('notifyNow'), 0);
      expect(out.count('haptic'), 0);
    });

    test('Switching the alarm off removes the episode and the schedule', () async {
      await deliveredAndWaited(const Duration(minutes: 15));
      await st.setEnabled(false);
      expect(alarm.episode, isNull);
      expect(out.calls, contains('cancelScheduled'));
      expect(alarm.needsTicking, isFalse);
    });

    test('Lengthening the interval does not skip the new trigger point', () async {
      await st.setTriggerMinutes(10);
      await deliveredAndWaited(const Duration(minutes: 10));
      expect(alarm.episode!.occurrence, 1);
      await alarm.acknowledge();
      now = t0.add(const Duration(minutes: 12));
      await st.setTriggerMinutes(15);
      now = t0.add(const Duration(minutes: 15));
      alarm.tick();
      expect(alarm.episode, isNotNull,
          reason: 'the 10-min alarm already counted must not swallow the 15-min one');
    });

    test('Sound off: no tone is scheduled, the episode is still raised', () async {
      await st.setSound(false);
      out.calls.clear();
      await deliveredAndWaited(const Duration(minutes: 15));
      expect(out.calls, contains('cancelSound'));
      expect(out.calls, isNot(contains('scheduleSound')));
      expect(alarm.episode, isNotNull);
    });

    test('Rescheduling keeps an unacknowledged occurrence, drops acknowledged ones', () async {
      await st.setRepeat(true);
      await deliveredAndWaited(const Duration(minutes: 16));
      await alarm.reschedule();
      expect(out.acknowledgedUpTo, 0, reason: 'occurrence 1 is still on screen');
      await alarm.acknowledge();
      await alarm.reschedule();
      expect(out.acknowledgedUpTo, 1);
    });

    test('Needs a clock only while timing or showing something', () async {
      expect(alarm.needsTicking, isFalse);
      await alarm.recordDelivery();
      expect(alarm.needsTicking, isTrue);
      await alarm.resetDelivery();
      expect(alarm.needsTicking, isFalse);
    });
  });

  group('Test alarm', () {
    test('Rings like the real one and is stopped by "Stop alarm"', () async {
      await alarm.startTest();
      expect(alarm.episode!.isTest, isTrue);
      expect(alarm.phase, CardioplegiaAlarmPhase.ringing);
      expect(out.calls, containsAll(['primeSound', 'startTestSound', 'showTest']));
      await alarm.acknowledge();
      expect(alarm.episode, isNull);
      expect(out.calls, containsAll(['stopTestSound', 'cancelTest']));
    });

    test('Does not replace a real alarm that is up', () async {
      await deliveredAndWaited(const Duration(minutes: 15));
      await alarm.startTest();
      expect(alarm.episode!.isTest, isFalse);
      expect(out.count('showTest'), 0);
    });
  });

  group('Banner', () {
    Future<void> pumpHost(WidgetTester tester, {AppLocale locale = AppLocale.en}) async {
      await LocaleNotifier.instance.setLocale(locale);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => CardioplegiaAlarmHost(alarm: alarm, child: child!),
        home: const Scaffold(body: Center(child: Text('calculator'))),
      ));
    }

    final banner = find.byKey(const ValueKey('cardioplegia_alarm_banner'));

    testWidgets('Appears at the trigger point, with both actions', (tester) async {
      await pumpHost(tester);
      await alarm.recordDelivery();
      await tester.pump();
      expect(banner, findsNothing);

      now = t0.add(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));
      expect(banner, findsOneWidget);
      expect(find.text('Delivery now'), findsOneWidget);
      expect(find.text('Stop alarm'), findsOneWidget);
      expect(find.text('calculator'), findsOneWidget,
          reason: 'not a modal: the app underneath stays');
    });

    testWidgets('Stays after the tone has stopped and says so', (tester) async {
      await pumpHost(tester);
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));

      now = t0.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 1));
      expect(banner, findsOneWidget);
      expect(find.text('Not acknowledged yet \u00b7 alarm tone stopped'), findsOneWidget);
      expect(find.text('Due since 10:15'), findsOneWidget);

      // Much later, still there.
      now = t0.add(const Duration(hours: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(banner, findsOneWidget);
    });

    testWidgets('"Stop alarm" closes it', (tester) async {
      await pumpHost(tester);
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Stop alarm'));
      await tester.pump();
      expect(banner, findsNothing);
      expect(out.calls, contains('cancelUpTo:1'));
    });

    testWidgets('"Delivery now" records the delivery from any screen', (tester) async {
      await pumpHost(tester);
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 18));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Delivery now'));
      await tester.pump();
      expect(banner, findsNothing);
      expect(pd.cardioplegiaLastDoseAt, t0.add(const Duration(minutes: 18)));
    });

    testWidgets('Stays on top of other routes and dialogs', (tester) async {
      await pumpHost(tester);
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 15));
      await tester.pump(const Duration(seconds: 1));

      final ctx = tester.element(find.text('calculator'));
      showDialog<void>(context: ctx, builder: (_) => const AlertDialog(content: Text('a dialog')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('a dialog'), findsOneWidget);
      expect(banner, findsOneWidget);
      // Above the barrier, so it still takes the tap.
      await tester.tap(find.text('Stop alarm'));
      await tester.pump();
      expect(banner, findsNothing);
    });

    testWidgets('German labels', (tester) async {
      await pumpHost(tester, locale: AppLocale.de);
      await alarm.recordDelivery();
      now = t0.add(const Duration(minutes: 21));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Gabe jetzt'), findsOneWidget);
      expect(find.text('Alarm beenden'), findsOneWidget);
      expect(find.text('Noch nicht quittiert \u00b7 Alarmton beendet'), findsOneWidget);
      expect(find.text('Fällig seit 10:15'), findsOneWidget);
      await LocaleNotifier.instance.setLocale(AppLocale.en);
    });

    testWidgets('No ticking while idle', (tester) async {
      await pumpHost(tester);
      // No delivery recorded: the host must not run its periodic timer
      // (a pending timer would also fail the test at teardown).
      expect(alarm.needsTicking, isFalse);
      await tester.pump(const Duration(minutes: 30));
      expect(banner, findsNothing);
    });
  });
}
