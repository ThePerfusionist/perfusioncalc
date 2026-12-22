// Favourite tabs
// ==============
// The tabs the user has starred in the menu. They move to the front of the
// tab bar, in the order they were starred, and the first one is what the
// app opens with. Same persisted-singleton pattern as TransfusionSettings.
//
// Only tab KEYS are stored, never positions: a position would point at a
// different tab as soon as a release adds or reorders one.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavouriteTabs extends ChangeNotifier {
  static const _kKeys = 'favourite_tabs';

  static final FavouriteTabs instance = FavouriteTabs._();
  FavouriteTabs._();

  List<String> _keys = const [];
  List<String> get keys => List.unmodifiable(_keys);

  bool contains(String tabKey) => _keys.contains(tabKey);

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _keys = p.getStringList(_kKeys) ?? const [];
    } catch (_) {
      // Unavailable, or an entry of a foreign type -> no favourites.
      _keys = const [];
    }
  }

  Future<void> toggle(String tabKey) async {
    _keys = _keys.contains(tabKey)
        ? [for (final k in _keys) if (k != tabKey) k]
        : [..._keys, tabKey];
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_kKeys, _keys);
    } catch (_) {
      // Persisting failed -> the choice still applies for this session.
    }
  }

  /// [canonical] with the favourites moved to the front.
  ///
  /// Always a permutation of [canonical], whatever is stored: unknown keys
  /// (a tab removed in a later release) and duplicates are dropped. The
  /// TabController length depends on that.
  static List<String> order(List<String> canonical, List<String> favourites) {
    final front = <String>[];
    for (final k in favourites) {
      if (canonical.contains(k) && !front.contains(k)) front.add(k);
    }
    return [...front, for (final k in canonical) if (!front.contains(k)) k];
  }
}
