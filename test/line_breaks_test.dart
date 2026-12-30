// Line breaks (v0.4.52)
// =====================
// The maintainer found "Kreisl.-Stillstand" with its last letter on a line of
// its own. Nobody sees that in a review: whether a word fits depends on the
// phone and on its text size. So these tests open the whole app at the usual
// widths and text sizes and look at every line break Flutter makes.
//
// Not allowed: a break inside a word, a unit or a range, and a break between
// a number and its unit or its sign. Breaks after a hyphen or a slash between
// two words are fine.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderObject, RenderParagraph;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/i18n/glossary.dart';
import 'package:perfusion_calc/main.dart';
import 'package:perfusion_calc/models/bga_model.dart';
import 'package:perfusion_calc/models/cardioplegia_settings.dart';
import 'package:perfusion_calc/models/example_case.dart';
import 'package:perfusion_calc/models/favourite_tabs.dart';
import 'package:perfusion_calc/models/intro_state.dart';
import 'package:perfusion_calc/models/unit_settings.dart';
import 'package:perfusion_calc/models/update_check.dart';
import 'package:perfusion_calc/screens/hypothermia_screen.dart';
import 'package:perfusion_calc/utils/line_breaks.dart';
import 'package:perfusion_calc/widgets/common.dart' show SourceButton;
import 'package:perfusion_calc/widgets/reference_table.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shown_text.dart';
import 'update_check_test.dart' show FakePlatform;

/// The lines of [p] as they are drawn. RenderParagraph does not tell, so the
/// same text is laid out once more with the same settings.
List<String> _lines(RenderParagraph p) {
  final text = p.text.toPlainText();
  final painter = TextPainter(
    text: p.text,
    textAlign: p.textAlign,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
    strutStyle: p.strutStyle,
    maxLines: p.maxLines,
  )..layout(maxWidth: p.softWrap ? p.constraints.maxWidth : double.infinity);
  final lines = <String>[];
  for (var pos = 0; pos < text.length;) {
    var end = painter.getLineBoundary(TextPosition(offset: pos)).end;
    if (end <= pos) end = pos + 1;
    // A line break in the text itself belongs to the line it ends.
    if (end < text.length && text[end] == '\n') end++;
    lines.add(text.substring(pos, end));
    pos = end;
  }
  painter.dispose();
  return lines;
}

final _number = RegExp(r'(^|[\s(≈<>≤≥–−\ufeff\u00a0])[\d.,]*\d$');
final _unit =
    RegExp(r'^(°C|%|mmHg|kPa|mmol|mg|kg|g|ml|l|min|mm|cm|Ch)(?![A-Za-zäöüß])(?!/\ufeff?kg/)');

/// What is wrong with the break between two lines, null if nothing.
String? _fault(String line, String next) {
  if (line.endsWith('\n') || line.endsWith('\u200b')) return null;
  final before = line.trimRight(), after = next.trimLeft();
  if (RegExp(r'\d[–-]$').hasMatch(before) && RegExp(r'^\d').hasMatch(after)) {
    return 'inside a range';
  }
  if (RegExp(r'(^|[^a-z])(ml|l|mmol|mg|g|kg|min|s|%)/$').hasMatch(before)) {
    return 'inside a unit';
  }
  if (before == line && after == next) {
    return RegExp(r'[-–/]$').hasMatch(before) ? null : 'inside a word';
  }
  if (_number.hasMatch(before) && _unit.hasMatch(after)) return 'before a unit';
  if (RegExp(r'[<>≤≥≈]$').hasMatch(before)) return 'after a sign';
  return null;
}

/// Every faulty break currently on screen.
void _collect(WidgetTester tester, String where, Set<String> faults) {
  void visit(RenderObject o) {
    if (o is RenderParagraph && o.hasSize) {
      final lines = _lines(o);
      for (var i = 0; i + 1 < lines.length; i++) {
        final fault = _fault(lines[i], lines[i + 1]);
        if (fault != null) {
          faults.add('$where, $fault: "${plainText(lines[i])}" | "${plainText(lines[i + 1])}"');
        }
      }
    }
    o.visitChildren(visit);
  }

  visit(tester.binding.rootElement!.renderObject!);
}

/// Walks through the whole app: guide, disclaimer, info, menu, abbreviations,
/// then every tab empty, with the example patient, with its help and its
/// sources.
///
/// [otherUnits]: mmol/l, kPa and Wood units, where the working has more lines.
Future<void> _walk(WidgetTester tester, AppLocale loc, double width, double scale,
    {bool otherUnits = false}) async {
  SharedPreferences.setMockInitialValues({
    'app_locale': loc.name,
    if (otherUnits)
      for (final kind in UnitKind.values) kind.prefsKey: kind.units.last.symbol,
  });
  await UnitSettings.instance.load();
  await LocaleNotifier.instance.load();
  await FavouriteTabs.instance.load();
  await IntroState.instance.load();
  await CardioplegiaSettings.instance.load();
  // Tall, so that lists build all their entries.
  tester.view.physicalSize = Size(width, 5000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const PerfusionCalcApp());
  await tester.pumpAndSettle();

  final faults = <String>{};
  Future<void> tap(Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  _collect(tester, 'language', faults);
  await tap(find.textContaining(loc == AppLocale.de ? 'Deutsch' : 'English'));
  _collect(tester, 'guide 1', faults);
  for (var page = 2; page <= 4; page++) {
    await tap(find.text(t('intro_next')));
    _collect(tester, 'guide $page', faults);
  }
  await tap(find.text(t('intro_done')));
  _collect(tester, 'disclaimer', faults);
  await tap(find.text(t('disclaimer_understand')));
  await tap(find.byTooltip(t('a11y_app_info')));
  _collect(tester, 'info', faults);
  await tap(find.text(t('close')));
  await tap(find.byTooltip(t('a11y_open_menu')));
  _collect(tester, 'menu', faults);
  await tap(find.text(t('glossary_title')));
  _collect(tester, 'abbreviations', faults);
  await tester.pageBack();
  await tester.pumpAndSettle();

  final controller = tester.widget<TabBar>(find.byType(TabBar)).controller!;
  for (var i = 0; i < MainScreen.kTabs.length; i++) {
    final key = MainScreen.kTabs[i].key;
    controller.index = i;
    await tester.pumpAndSettle();
    _collect(tester, key, faults);
    if (ExampleCase.instance.isAvailable(key)) {
      ExampleCase.instance.apply(key);
      await tester.pumpAndSettle();
      _collect(tester, key, faults);
    }
    if (key == 'tab_cardioplegia') {
      for (final protocol in ['del Nido', 'Calafiore', 'Bretschneider']) {
        await tap(find.text(protocol).first);
        _collect(tester, '$key, $protocol', faults);
      }
    }
    await tap(find.byTooltip(t('help_button')));
    _collect(tester, 'help of $key', faults);
    Navigator.of(tester.element(find.byType(TabBar))).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    if (find.byType(SourceButton).evaluate().isNotEmpty) {
      await tester.ensureVisible(find.byType(SourceButton));
      await tap(find.byType(SourceButton));
      _collect(tester, 'sources of $key', faults);
      Navigator.of(tester.element(find.byType(TabBar))).popUntil((r) => r.isFirst);
      await tester.pumpAndSettle();
    }
  }
  await _walkUpdates(tester, faults);
  expect(tester.takeException(), isNull);
  expect(faults, isEmpty, reason: faults.join('\n'));
}

/// Hints, dialogs and menu row of the update check, once for every way the
/// app is published.
Future<void> _walkUpdates(WidgetTester tester, Set<String> faults) async {
  final original = UpdateCheck.instance;
  addTearDown(() => UpdateCheck.instance = original);
  Future<void> tap(Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  await IntroState.instance.markSeen();
  for (final channel in UpdateChannel.values) {
    if (channel == UpdateChannel.none) continue;
    await tester.pumpWidget(const SizedBox());
    final server = FakePlatform('10.12.34');
    final check = UpdateCheck.instance = UpdateCheck(
        channel: channel, platform: server, buildDate: '2020-01-01');
    final where = 'updates, ${channel.name}';
    await tester.pumpWidget(const PerfusionCalcApp());
    await tester.pumpAndSettle();
    await tap(find.text(t('disclaimer_understand')));
    _collect(tester, '$where, strip', faults);
    if (channel == UpdateChannel.apk) {
      await tap(find.text(t('update_yes')));
      _collect(tester, '$where, switching on', faults);
      await tap(find.text(t('update_on_confirm')));
      _collect(tester, '$where, strip', faults);
      await tap(find.byTooltip(t('a11y_open_menu')));
      await tap(find.text(t('intro_menu')));
      _collect(tester, '$where, guide, yes', faults);
      await tap(find.text(t('update_no')));
      _collect(tester, '$where, guide, no', faults);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    await tap(find.byTooltip(t('a11y_open_menu')));
    _collect(tester, '$where, menu', faults);
    if (check.hasSwitch) {
      await tap(find.byType(Switch));
      _collect(tester, '$where, switching off', faults);
      await tap(find.text(t('update_off_keep')));
    }
    for (final answer in ['10.12.34', kAppVersion, null]) {
      server.latest = answer;
      if (find.byType(Drawer).evaluate().isEmpty) {
        await tap(find.byTooltip(t('a11y_open_menu')));
      }
      await tap(find.descendant(of: find.byType(Drawer), matching: find.byIcon(Icons.update)));
      _collect(tester, '$where, dialog, $answer', faults);
      await tap(find.text(t('close')));
    }
  }
}

Future<void> _pumpHypothermia(WidgetTester tester, double width, double scale) async {
  await LocaleNotifier.instance.setLocale(AppLocale.de);
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      home: Scaffold(body: HypothermiaScreen(bgaModel: BgaModel()))));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// The lines of the one text in the table that reads [text].
List<String> _shownLines(WidgetTester tester, String text) => _lines(
        tester.renderObject<RenderParagraph>(find.descendant(
            of: find.byType(ReferenceTable),
            matching: find.byWidgetPredicate((w) =>
                w is Text && plainText(w.data!).replaceAll('\n', ' ') == text))))
    .map((l) => plainText(l).trim())
    .toList();

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The real font, see onboarding_test.dart.
    final loader = FontLoader('Roboto');
    for (final f in ['Regular', 'Bold', 'Italic']) {
      loader.addFont(File('assets/fonts/Roboto-$f.ttf')
          .readAsBytes()
          .then((b) => b.buffer.asByteData()));
    }
    await loader.load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('tidyBreaks', () {
    final all = [
      for (final entry in Strings.all.values) ...entry.values,
      for (final e in kGlossary)
        for (final l in AppLocale.values) ...[e.abbr(l), e.term(l)],
    ];

    test('Changes no visible character in any text of the app', () {
      expect(all, isNotEmpty);
      for (final s in all) {
        expect(plainText(tidyBreaks(s)), plainText(s));
        expect(withoutTidyBreaks(tidyBreaks(s)), plainText(s));
      }
    });

    test('Applied twice it is the same as once', () {
      for (final s in all) {
        expect(tidyBreaks(tidyBreaks(s)), tidyBreaks(s));
      }
    });

    test('Keeps numbers, units and signs together', () {
      expect(tidyBreaks('45 min'), '45\u00a0min');
      expect(tidyBreaks('≤ 7 kg'), '≤\u00a07\u00a0kg');
      expect(tidyBreaks('(85 ml/kg)'), '(85\u00a0ml/\ufeffkg)');
      expect(tidyBreaks('272 ml/min/m²'), '272\u00a0ml/\ufeffmin/\ufeffm²');
      expect(tidyBreaks('90–100 mmHg'), '90–\ufeff100\u00a0mmHg');
      expect(tidyBreaks('36 – 32 °C'), '36\u00a0–\ufeff\u00a032\u00a0°C');
      expect(tidyBreaks('z. B. 90'), 'z.\u00a0B.\u00a090');
      expect(tidyBreaks('Hb-Anstieg'), 'Hb-\ufeffAnstieg');
      expect(tidyBreaks('doi: 10.1177/02676'), 'doi: 10.1177/\u200b02676');
      expect(tidyBreaks('Oldeen et al. 2020'), 'Oldeen\u00a0et\u00a0al.\u00a02020');
    });

    test('Leaves ordinary text alone', () {
      for (final s in ['in 12 Reitern', '5 große Kanülen', 'KCl-Konzentration', 'und/oder', '']) {
        expect(tidyBreaks(s), s);
      }
    });
  });

  group('Hypothermia table', () {
    testWidgets('The heading that was split breaks after its hyphen only', (tester) async {
      await _pumpHypothermia(tester, 360, 1.15);
      expect(_shownLines(tester, 'Kreisl.-Stillstand'), ['Kreisl.-', 'Stillstand']);
      expect(_shownLines(tester, '36 – 32 °C'), ['36 – 32 °C']);
    });

    testWidgets('A column that has to wrap does so in every row', (tester) async {
      await _pumpHypothermia(tester, 360, 1);
      expect(_shownLines(tester, '32 °C = 3–9 min'), ['32 °C =', '3–9 min']);
      expect(_shownLines(tester, '28 °C = 9–15 min'), ['28 °C =', '9–15 min']);
      expect(_shownLines(tester, '18 °C = 45 min'), ['18 °C =', '45 min']);
      expect(_shownLines(tester, '15 °C = 60 min'), ['15 °C =', '60 min']);
    });

    testWidgets('With enough room everything is on one line', (tester) async {
      await _pumpHypothermia(tester, 600, 1);
      expect(_shownLines(tester, 'Kreisl.-Stillstand'), hasLength(1));
      expect(_shownLines(tester, '28 °C = 9–15 min'), hasLength(1));
      expect(_shownLines(tester, 'Sehr tief'), hasLength(1));
    });

    testWidgets('Small phone, double text size: still no split word', (tester) async {
      await _pumpHypothermia(tester, 320, 2);
      expect(_shownLines(tester, 'Kreisl.-Stillstand'), ['Kreisl.-', 'Stillstand']);
      expect(_shownLines(tester, 'Bereich'), ['Bereich']);
      // The table ends where the page does.
      expect(tester.getSize(find.byType(Table).first).width, lessThanOrEqualTo(300));
    });
  });

  // Written out instead of a loop: consistency_check.py counts the tests in
  // the source. 320 dp is a small phone, or a larger one with display zoom.
  group('No bad line break anywhere', () {
    testWidgets('German, 360 dp, normal text',
        (tester) => _walk(tester, AppLocale.de, 360, 1));
    testWidgets('German, 360 dp, text 115 %',
        (tester) => _walk(tester, AppLocale.de, 360, 1.15));
    testWidgets('German, 412 dp, text 130 %',
        (tester) => _walk(tester, AppLocale.de, 412, 1.3));
    testWidgets('German, 320 dp, text 130 %',
        (tester) => _walk(tester, AppLocale.de, 320, 1.3));
    testWidgets('English, 360 dp, text 115 %',
        (tester) => _walk(tester, AppLocale.en, 360, 1.15));
    testWidgets('English, 320 dp, text 130 %',
        (tester) => _walk(tester, AppLocale.en, 320, 1.3));
    testWidgets('German, 320 dp, text 130 %, other units',
        (tester) => _walk(tester, AppLocale.de, 320, 1.3, otherUnits: true));
    testWidgets('English, 360 dp, text 115 %, other units',
        (tester) => _walk(tester, AppLocale.en, 360, 1.15, otherUnits: true));
  });
}
