// Non-web stub for the Web Audio alarm tone.
//
// Android rings through its notification channel instead (custom tone,
// alarm stream, repeated until cancelled - see notification_service.dart),
// so every entry point here is a no-op. Same pattern as
// web_notifications_stub.dart.

/// One scheduled ringing period, in wall-clock time.
typedef AlarmSoundWindow = ({DateTime start, DateTime stop});

class AlarmSound {
  static String? lastError;
  static bool get isReady => false;
  static Future<void> prime() async {}
  static void schedule(List<AlarmSoundWindow> windows) {}
  static void silence(DateTime now) {}
  static void cancelAll() {}
  static Future<void> startTest(Duration duration) async {}
  static void stopTest() {}
}
