// In-app alarm banner for the cardioplegia re-dose reminder
// ==========================================================
//
// WHY THIS EXISTS
// System notifications can be suppressed outside the app's control: Windows
// notification settings, "Do not disturb", or a browser running full screen
// all swallow them silently, with no error reported back. That is exactly
// what happened during testing - the browser accepted the notification, the
// OS never showed it. Many hospital workstations have no speaker either.
//
// This banner is drawn by the app itself, so it appears regardless of those
// settings. It complements the system notification rather than replacing it.
//
// WHAT CHANGED IN v0.4.47
// Up to v0.4.46 the banner closed itself after 30 s, on any tap and on a
// swipe, and it disappeared when the user left the cardioplegia tab. A
// reminder that can vanish unseen is the problem the alarm was meant to
// solve, so now:
//   * it stays until acknowledged - "Delivery now" or "Stop alarm" - and
//     nothing closes it on a timer, including after the tone has stopped
//     (red while ringing, amber once quiet: "not acknowledged yet"),
//   * it sits above the whole app (CardioplegiaAlarmHost wraps the
//     Navigator via MaterialApp.builder), so it is visible on every tab and
//     over dialogs,
//   * the host also drives CardioplegiaAlarm.tick() once a second - the
//     cardioplegia screen's own ticker dies with the screen.
//
// Still deliberately NOT a modal dialog: it covers only the top of the
// screen, so the calculators underneath stay usable during a case.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../utils/cardioplegia_alarm.dart';
import '../utils/duration_format.dart';
import 'common.dart';

/// Colours of the two phases. The same red and amber as the timer card's
/// "overdue" and "due" states, so the banner reads as part of the timer.
const Color kAlarmRinging = Color(0xFFE57373);
const Color kAlarmQuiet = Color(0xFFFFA726);

class CardioplegiaAlarmHost extends StatefulWidget {
  final Widget child;
  final CardioplegiaAlarm? alarm;

  const CardioplegiaAlarmHost({super.key, required this.child, this.alarm});

  @override
  State<CardioplegiaAlarmHost> createState() => _CardioplegiaAlarmHostState();
}

class _CardioplegiaAlarmHostState extends State<CardioplegiaAlarmHost> {
  CardioplegiaAlarm get _alarm => widget.alarm ?? CardioplegiaAlarm.instance;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _alarm.addListener(_onAlarmChanged);
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _alarm.removeListener(_onAlarmChanged);
    super.dispose();
  }

  void _onAlarmChanged() {
    _syncTicker();
    if (mounted) setState(() {});
  }

  /// A timer runs only while something is being timed or shown, so an idle
  /// app has no periodic wake-up.
  void _syncTicker() {
    if (_alarm.needsTicking && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        _alarm.tick();
        // Redraw only for the live "since" readout; [child] is the same
        // widget instance, so the app below is not rebuilt.
        if (mounted && _alarm.episode != null) setState(() {});
        if (!_alarm.needsTicking) {
          _ticker?.cancel();
          _ticker = null;
        }
      });
    } else if (!_alarm.needsTicking && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final episode = _alarm.episode;
    return Stack(children: [
      widget.child,
      if (episode != null) _AlarmBanner(alarm: _alarm, episode: episode),
    ]);
  }
}

class _AlarmBanner extends StatelessWidget {
  final CardioplegiaAlarm alarm;
  final CardioplegiaAlarmEpisode episode;

  const _AlarmBanner({required this.alarm, required this.episode});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final now = alarm.now();
    final ringing = episode.phaseAt(now) == CardioplegiaAlarmPhase.ringing;
    final accent = ringing ? kAlarmRinging : kAlarmQuiet;

    final title = episode.isTest
        ? t('cardio_alarm_test_title')
        : t('cardio_alarm_notif_title');
    final String message;
    if (ringing) {
      message = episode.isTest
          ? t('cardio_alarm_test_body')
          : t('cardio_alarm_notif_body');
    } else {
      // Quiet: say that nobody has reacted yet, and - only if it rang at
      // all - that the tone is over, so silence is not mistaken for "done".
      final sb = StringBuffer(t('cardio_alarm_banner_quiet'));
      if (episode.rings) sb.write(' \u00b7 ${t('cardio_alarm_banner_sound_ended')}');
      message = sb.toString();
    }
    final dueLine = episode.isTest
        ? null
        : t('cardio_alarm_banner_due_since')
            .replaceAll('{time}', formatClock(episode.dueAt));
    final last = alarm.lastDeliveryAt;
    final elapsed = episode.isTest || last == null
        ? null
        : formatElapsed(now.difference(last));

    // Cap the width so the banner does not stretch across a wide desktop
    // window; on phones it simply fills the available space.
    final width = media.size.width < 520 ? media.size.width - 16 : 480.0;

    final semantics = StringBuffer()
      ..write(t('a11y_alert_banner'))
      ..write(': ')
      ..write(title)
      ..write('. ')
      ..write(message);
    if (dueLine != null) semantics.write('. $dueLine');

    return Positioned(
      top: media.padding.top + 8,
      left: 0,
      right: 0,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: Material(
            color: Colors.transparent,
            // liveRegion: the banner appears WITHOUT any user action, which
            // is exactly the case screen readers need announced.
            child: Semantics(
              liveRegion: true,
              container: true,
              label: semantics.toString(),
              child: Container(
                key: const ValueKey('cardioplegia_alarm_banner'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: BoxDecoration(
                  color: kCardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(ringing ? Icons.alarm : Icons.notifications_paused_outlined,
                            color: accent, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(title,
                                style: TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(message,
                                style: TextStyle(
                                    color: ringing ? kTextSecondary : accent,
                                    fontSize: 12.5,
                                    fontWeight: ringing ? FontWeight.normal : FontWeight.w600)),
                            if (dueLine != null) ...[
                              const SizedBox(height: 2),
                              Text(dueLine, style: TextStyle(color: kTextMuted, fontSize: 11.5)),
                            ],
                          ]),
                        ),
                        if (elapsed != null) ...[
                          const SizedBox(width: 8),
                          Text(elapsed,
                              style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w500)),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      if (!episode.isTest) ...[
                        Expanded(
                          child: _BannerButton(
                            icon: Icons.play_arrow_rounded,
                            label: t('cardio_timer_dose_now'),
                            filled: true,
                            color: accent,
                            onTap: () => unawaited(alarm.recordDelivery()),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: _BannerButton(
                          icon: Icons.alarm_off,
                          label: t('cardio_alarm_stop'),
                          filled: episode.isTest,
                          color: accent,
                          onTap: () => unawaited(alarm.acknowledge()),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Same shape as the timer card's buttons, large enough to hit with a
/// glove on.
class _BannerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final Color color;
  final VoidCallback onTap;

  const _BannerButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: filled ? color.withValues(alpha: 0.22) : Colors.transparent,
            border: Border.all(color: color, width: 1.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kText, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ),
    );
  }
}
