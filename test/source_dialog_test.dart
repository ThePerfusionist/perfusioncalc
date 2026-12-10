// Tests for copying text out of the source dialog (v0.4.41)
// ==========================================================
// Maintainer report: in the Android app and the phone browser, text in the
// source dialog could be marked, but a long press brought up no menu with
// "Kopieren". Every line was a SelectableText inside a SelectionArea; that
// made each line its own read-only text field, which (a) does not take part
// in the area, so a selection stopped at the end of its line, and (b) in
// the browser leaves its menu to the browser. Now the lines are plain Text
// and the SelectionArea alone handles selection and menu.
//
// What a widget test can show: the long press opens Flutter's own menu on
// Android and iOS, Copy puts the marked text on the clipboard, a drag runs
// across lines and references with line breaks in the copied text, the
// "[n]" labels stay out, and the menu speaks the app language. What it cannot show is a real phone browser —
// that needs a look on the device after the deploy.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/i18n/material_labels.dart';
import 'package:perfusion_calc/main.dart';
import 'package:perfusion_calc/widgets/common.dart';

const _refs = [
  SourceRef(
    num: 1,
    authors: 'Rosenthal TB',
    title: 'The effect of temperature on the pH of blood and plasma in vitro',
    journal: 'J Biol Chem. 1948;173:25-30',
    doi: '10.1016/S0021-9258(18)57269-4',
  ),
  SourceRef(
    num: 2,
    authors: 'Severinghaus JW',
    title: 'Simple, accurate equations for human blood O2 dissociation computations',
    journal: 'J Appl Physiol. 1979;46:599-602',
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboard;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleNotifier.instance.setLocale(AppLocale.en);
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      if (call.method == 'Clipboard.hasStrings') return <String, Object>{'value': false};
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// Opens the source dialog with the app's own localization delegates.
  Future<void> openDialog(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [
        AppMaterialLocalizations.delegate,
        AppCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: Center(child: SourceButton(refs: _refs))),
    ));
    await tester.tap(find.byType(SourceButton));
    await tester.pumpAndSettle();
  }

  Finder textOf(String s) => find.textContaining(s, findRichText: true).first;

  testWidgets('No SelectableText left in the dialog', (tester) async {
    await openDialog(tester);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byType(SelectionArea), findsOneWidget);
  });

  testWidgets('Android: long press opens the menu, Copy copies the word', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await openDialog(tester);
      await tester.longPress(textOf('Rosenthal'));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Select all'), findsOneWidget);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard, 'Rosenthal');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('iOS: long press opens the menu too', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await openDialog(tester);
      await tester.longPress(textOf('Severinghaus'));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard, 'Severinghaus');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('A drag runs across lines and references, without the [n] labels', (tester) async {
    // Until v0.4.40 the same drag copied only "Rosenthal TB": each line was
    // its own SelectableText island.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await openDialog(tester);
      final start = tester.getTopLeft(textOf('Rosenthal')) + const Offset(2, 5);
      final end = tester.getBottomRight(textOf('J Appl Physiol')) - const Offset(2, 3);
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 600)); // long press
      await gesture.moveTo(end);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      // One line per line, a blank line between references. Without the
      // separators a SelectionArea glues neighbouring Texts together
      // ("Rosenthal TBThe effect …").
      expect(clipboard, startsWith(
          'Rosenthal TB\n'
          'The effect of temperature on the pH of blood and plasma in vitro\n'
          'J Biol Chem. 1948;173:25-30\n'
          '10.1016/S0021-9258(18)57269-4\n'
          '\n'
          'Severinghaus JW\n'
          'Simple, accurate equations for human blood O2 dissociation computations\n'
          'J Appl Physiol'));
      expect(clipboard, isNot(contains('[1]')));
      expect(clipboard, isNot(contains('[2]')));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Select all, then Copy: the whole list, formatted', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await openDialog(tester);
      await tester.longPress(textOf('Rosenthal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard,
          'Rosenthal TB\n'
          'The effect of temperature on the pH of blood and plasma in vitro\n'
          'J Biol Chem. 1948;173:25-30\n'
          '10.1016/S0021-9258(18)57269-4\n'
          '\n'
          'Severinghaus JW\n'
          'Simple, accurate equations for human blood O2 dissociation computations\n'
          'J Appl Physiol. 1979;46:599-602');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('The menu speaks German in the German UI', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await LocaleNotifier.instance.setLocale(AppLocale.de);
      await openDialog(tester);
      await tester.longPress(textOf('Rosenthal'));
      await tester.pumpAndSettle();
      expect(find.text('Kopieren'), findsOneWidget);
      expect(find.text('Alles auswählen'), findsOneWidget);
      expect(find.text('Copy'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('Menu labels follow a language switch without reloading', () async {
    const material = AppMaterialLocalizations();
    const cupertino = AppCupertinoLocalizations();
    await LocaleNotifier.instance.setLocale(AppLocale.de);
    expect(material.copyButtonLabel, 'Kopieren');
    expect(cupertino.copyButtonLabel, 'Kopieren');
    await LocaleNotifier.instance.setLocale(AppLocale.en);
    expect(material.copyButtonLabel, 'Copy');
    expect(cupertino.selectAllButtonLabel, 'Select all');
  });

  testWidgets('The app registers the delegates', (tester) async {
    await tester.pumpWidget(const PerfusionCalcApp());
    await tester.pump();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.localizationsDelegates, contains(AppMaterialLocalizations.delegate));
    expect(app.localizationsDelegates, contains(AppCupertinoLocalizations.delegate));
  });
}
