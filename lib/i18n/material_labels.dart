import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_strings.dart';

// ── Labels of Flutter's own text menu in the app language ────────────────────
//
// The copy menu that appears on a text selection (Copy, Select all, …) takes
// its labels from MaterialLocalizations, or CupertinoLocalizations on iOS.
// The app does not use flutter_localizations, so both were English even in
// the German UI. That package would translate every Material string into
// some eighty languages and grow the web build accordingly; the app needs a
// handful in two languages. So: the English defaults, with the menu labels
// taken from t().
//
// The getters call t() each time a menu is built, so a language switch
// applies without reloading the delegates. Everything else stays English as
// before (tooltips such as "Back", picker texts) — the app shows hardly any
// of it.

class AppMaterialLocalizations extends DefaultMaterialLocalizations {
  const AppMaterialLocalizations();

  @override
  String get copyButtonLabel => t('ctx_copy');
  @override
  String get cutButtonLabel => t('ctx_cut');
  @override
  String get pasteButtonLabel => t('ctx_paste');
  @override
  String get selectAllButtonLabel => t('ctx_select_all');
  @override
  String get shareButtonLabel => t('ctx_share');
  @override
  String get searchWebButtonLabel => t('ctx_search_web');
  @override
  String get lookUpButtonLabel => t('ctx_look_up');

  static const LocalizationsDelegate<MaterialLocalizations> delegate = _MaterialDelegate();
}

class AppCupertinoLocalizations extends DefaultCupertinoLocalizations {
  const AppCupertinoLocalizations();

  @override
  String get copyButtonLabel => t('ctx_copy');
  @override
  String get cutButtonLabel => t('ctx_cut');
  @override
  String get pasteButtonLabel => t('ctx_paste');
  @override
  String get selectAllButtonLabel => t('ctx_select_all');
  @override
  String get shareButtonLabel => t('ctx_share');
  @override
  String get searchWebButtonLabel => t('ctx_search_web');
  @override
  String get lookUpButtonLabel => t('ctx_look_up');

  static const LocalizationsDelegate<CupertinoLocalizations> delegate = _CupertinoDelegate();
}

// MaterialApp lists its own default delegates after these; for each type the
// first delegate wins, so these replace the defaults.

class _MaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(const AppMaterialLocalizations());
  @override
  bool shouldReload(_MaterialDelegate old) => false;
}

class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(const AppCupertinoLocalizations());
  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}
