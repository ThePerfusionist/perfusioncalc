// First-start state of the short guide
// =====================================
// One persisted flag: has the guide been shown on this device? It decides
// only whether the guide opens by itself at start-up; the menu can open it
// at any time. Same persisted-singleton pattern as TransfusionSettings.
//
// The disclaimer is deliberately NOT covered by this flag: it keeps
// appearing on every start, after the guide (v0.4.49).

import 'package:shared_preferences/shared_preferences.dart';

class IntroState {
  static const _kSeen = 'intro_seen';

  static final IntroState instance = IntroState._();
  IntroState._();

  /// Without a stored value the guide has not been shown yet.
  bool _seen = false;
  bool get seen => _seen;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _seen = p.getBool(_kSeen) ?? false;
    } catch (_) {
      // Storage unavailable: nothing could be remembered either, so the
      // guide would come up on every single start. Treat it as seen.
      _seen = true;
    }
  }

  Future<void> markSeen() async {
    _seen = true;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kSeen, true);
    } catch (_) {
      // Not persisted -> the guide is shown once more on the next start.
    }
  }
}
