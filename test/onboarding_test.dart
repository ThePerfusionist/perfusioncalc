// Tests for the onboarding features of v0.4.49
// =============================================
// Example patient, favourites, abbreviations, help texts, and the start-up
// order short guide -> disclaimer. The weight is on the example patient:
// example numbers must never be mistaken for, or mixed into, a real case.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/i18n/glossary.dart';
import 'package:perfusion_calc/main.dart';
import 'package:perfusion_calc/models/bga_model.dart';
import 'package:perfusion_calc/models/calafiore_syringe.dart';
import 'package:perfusion_calc/models/cardioplegia_settings.dart';
import 'package:perfusion_calc/models/example_case.dart';
import 'package:perfusion_calc/models/favourite_tabs.dart';
import 'package:perfusion_calc/models/intro_state.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/theme/app_theme.dart';
import 'package:perfusion_calc/widgets/common.dart';
import 'package:perfusion_calc/widgets/tab_help.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Starts the whole app on a phone-sized screen with [prefs] stored.
Future<void> _startApp(WidgetTester tester, Map<String, Object> prefs,
    {Size size = const Size(360, 740), double textScale = 1}) async {
  SharedPreferences.setMockInitialValues(prefs);
  await LocaleNotifier.instance.load();
  await FavouriteTabs.instance.load();
  await IntroState.instance.load();
  await CardioplegiaSettings.instance.load();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const PerfusionCalcApp());
  await tester.pumpAndSettle();
}

Future<void> _acceptDisclaimer(WidgetTester tester) async {
  await tester.tap(find.text(t('disclaimer_understand')));
  await tester.pumpAndSettle();
}

/// Opens "?" and taps the example button in it.
Future<void> _applyExample(WidgetTester tester) async {
  await tester.tap(find.byTooltip(t('help_button')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t('example_apply')));
  await tester.tap(find.text(t('example_apply')));
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester, String label) => tester
    .widget<TextField>(find.descendant(
        of: find.widgetWithText(InputCard, label), matching: find.byType(TextField)))
    .controller!
    .text;

const _seen = <String, Object>{'intro_seen': true, 'app_locale': 'de'};

void main() {
  // The real font: the test font draws every glyph as a full square, about
  // twice as wide, and would report overflows no phone has.
  setUpAll(() async {
    final loader = FontLoader('Roboto');
    for (final f in ['Regular', 'Bold']) {
      loader.addFont(File('assets/fonts/Roboto-$f.ttf')
          .readAsBytes()
          .then((b) => b.buffer.asByteData()));
    }
    await loader.load();
  });

  late PatientData pd;
  late BgaModel bga;
  final example = ExampleCase.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CardioplegiaSettings.instance.load();
    pd = PatientData();
    bga = BgaModel();
    example.attach(pd, bga);
  });
  tearDown(example.detach);

  group('Example patient', () {
    test('Exists for every calculating tab and for no other', () {
      for (final tab in MainScreen.kTabs) {
        expect(example.isAvailable(tab.key), !kNonComputingTabKeys.contains(tab.key),
            reason: tab.key);
      }
    });

    test('Fills only its own tab, and that tab then has results', () {
      for (final key in ExampleCase.fieldsFor(pd, bga).keys) {
        example.apply(key);
        final reports = buildCombinedReportCandidates(pd, bga);
        for (final report in reports) {
          final own = report.tabTitle == example.reportTitle(key);
          final results = report.sections.last.rows.map((r) => r.value);
          expect(results.any((v) => v != '—'), own, reason: '$key -> ${report.tabTitle}');
        }
        example.remove(key);
      }
    });

    test('Leaves no result row of its tab empty', () {
      for (final key in ExampleCase.fieldsFor(pd, bga).keys) {
        example.apply(key);
        final report = buildCombinedReportCandidates(pd, bga)
            .firstWhere((r) => r.tabTitle == example.reportTitle(key));
        expect(report.sections.last.rows.map((r) => r.value), everyElement(isNot('—')),
            reason: key);
        example.remove(key);
      }
    });

    test('Removing restores the previous inputs exactly, empty ones included', () {
      for (final entry in ExampleCase.fieldsFor(pd, bga).entries) {
        final fields = entry.value;
        // Every other field filled beforehand, the rest empty.
        for (var i = 0; i < fields.length; i += 2) {
          fields[i].write(1.5 + i);
        }
        final before = [for (final f in fields) f.read()];
        example.apply(entry.key);
        expect([for (final f in fields) f.read()], [for (final f in fields) f.example]);
        example.remove(entry.key);
        expect([for (final f in fields) f.read()], before, reason: entry.key);
      }
    });

    test('A value typed over the example stays, example values never do', () {
      example.apply('tab_bsa');
      pd.weight = 63;
      example.remove('tab_bsa');
      expect(pd.weight, 63);
      expect(pd.height, isNull);
      expect(pd.currentHb, isNull);
      expect(pd.primingVolume, isNull);
    });

    test('Applying twice does not take the example for the previous input', () {
      pd.weight = 63;
      example.apply('tab_bsa');
      example.apply('tab_bsa');
      example.remove('tab_bsa');
      expect(pd.weight, 63);
    });

    test('PDF titles are marked while active, and only then', () {
      String title() => buildCombinedReportCandidates(pd, bga).first.tabTitle;
      expect(title(), t('tab_bsa'));
      example.apply('tab_bsa');
      expect(title(), contains(t('example_pdf_mark')));
      example.remove('tab_bsa');
      expect(title(), t('tab_bsa'));
    });

    test('The example syringe is never written to storage', () async {
      final cfg = CardioplegiaSettings.instance;
      example.apply('tab_cardioplegia');
      expect(cfg.calafioreSyringe, ExampleCase.kSyringe);
      expect(pd.calafiorePerfusorRate(cfg.calafioreSyringe), greaterThan(0));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
      example.remove('tab_cardioplegia');
      expect(cfg.calafioreSyringe, CalafioreSyringe.empty);
    });

    test('A syringe the user has set up takes precedence', () async {
      final cfg = CardioplegiaSettings.instance;
      await cfg.setCalafioreKclVolume(50);
      await cfg.setCalafioreKclConc(1);
      final own = cfg.calafioreSyringe;
      example.apply('tab_cardioplegia');
      expect(cfg.calafioreSyringe, own);
      example.remove('tab_cardioplegia');
      expect(cfg.calafioreSyringe, own);
    });

    test('The first own syringe entry drops the whole example syringe', () async {
      final cfg = CardioplegiaSettings.instance;
      example.apply('tab_cardioplegia');
      await cfg.setCalafioreKclVolume(45);
      expect(cfg.calafioreSyringe, const CalafioreSyringe(kclVolume: 45));
    });

    test('The re-dose timer and the dose number are left alone', () {
      example.apply('tab_cardioplegia');
      expect(pd.cardioplegiaLastDoseAt, isNull);
      expect(pd.cardioplegiaCalafioreDoseNumber, isNull);
    });
  });

  group('Favourites', () {
    test('Move to the front in the order they were starred', () {
      expect(FavouriteTabs.order(['a', 'b', 'c', 'd'], ['d', 'b']), ['d', 'b', 'a', 'c']);
    });

    test('Unknown and duplicate stored keys never change the tab count', () {
      expect(FavouriteTabs.order(['a', 'b', 'c'], ['gone', 'c', 'c']), ['c', 'a', 'b']);
    });

    test('Are persisted and can be taken back', () async {
      final fav = FavouriteTabs.instance;
      await fav.load();
      await fav.toggle('tab_o2');
      await fav.load();
      expect(fav.keys, ['tab_o2']);
      await fav.toggle('tab_o2');
      await fav.load();
      expect(fav.keys, isEmpty);
    });
  });

  group('Abbreviations', () {
    test('Are unique in both languages, and every entry has both terms', () {
      for (final l in AppLocale.values) {
        final abbrs = kGlossary.map((e) => e.abbr(l)).toList();
        expect(abbrs.toSet().length, abbrs.length);
        expect(kGlossary.map((e) => e.term(l).trim()), everyElement(isNotEmpty));
        expect(glossaryFor(l).length, kGlossary.length);
      }
    });

    test('The filter ignores case, subscripts and hyphens', () {
      List<String> hits(String q) =>
          glossaryFor(AppLocale.de, q).map((e) => e.abbrDe).toList();
      expect(hits('do2i'), contains('DO₂i'));
      expect(hits('v-a'), contains('V-A'));
      expect(hits('hämatokrit'), contains('Hkt'));
      expect(hits('xyz'), isEmpty);
    });
  });

  test('Every tab has help texts that exist', () {
    expect(kTabHelp.keys.toSet(), MainScreen.kTabs.map((tab) => tab.key).toSet());
    for (final h in kTabHelp.values) {
      for (final key in [h.purpose, h.inputs, h.reading]) {
        expect(Strings.all, contains(key));
      }
    }
  });

  group('App start', () {
    testWidgets('First start: language, four pages in that language, then the disclaimer',
        (tester) async {
      await _startApp(tester, {});
      expect(find.text('Sprache wählen\nChoose your language'), findsOneWidget);
      expect(find.text('Disclaimer'), findsNothing);

      await tester.tap(find.textContaining('Deutsch'));
      await tester.pumpAndSettle();
      expect(find.text('Willkommen bei PerfusionCalc'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Navigation in der App'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Werte eingeben, Ergebnisse lesen'), findsOneWidget);
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(find.text('Gut zu wissen'), findsOneWidget);
      expect(find.text('Haftungsausschluss'), findsNothing);
      await tester.tap(find.text(Strings.of('intro_done', AppLocale.de)));
      await tester.pumpAndSettle();
      expect(find.text('Haftungsausschluss'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('intro_seen'), isTrue);
      expect(prefs.getString('app_locale'), 'de');
    });

    testWidgets('Skipping the guide still leads to the disclaimer', (tester) async {
      await _startApp(tester, {});
      await tester.tap(find.textContaining('English'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Disclaimer'), findsOneWidget);
    });

    testWidgets('System back on the first page still leads to the disclaimer',
        (tester) async {
      await _startApp(tester, {});
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Disclaimer'), findsOneWidget);
    });

    testWidgets('Later starts show the disclaimer only', (tester) async {
      await _startApp(tester, _seen);
      expect(find.text('Haftungsausschluss'), findsOneWidget);
      expect(find.text('Sprache wählen\nChoose your language'), findsNothing);
    });

    testWidgets('Guide, app bar, menu and help fit a small phone at double text size',
        (tester) async {
      await _startApp(tester, {}, size: const Size(320, 568), textScale: 2);
      await tester.tap(find.textContaining('Deutsch'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Weiter'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.text(t('intro_done')));
      await tester.pumpAndSettle();
      await _acceptDisclaimer(tester);
      await _applyExample(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(t('a11y_open_menu')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('In the running app', () {
    testWidgets('Example fills the fields, the banner removes it again', (tester) async {
      await _startApp(tester, _seen);
      await _acceptDisclaimer(tester);
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(InputCard, 'Körpergewicht'),
              matching: find.byType(TextField)),
          '63');
      await tester.pumpAndSettle();

      await _applyExample(tester);
      expect(find.text(t('example_banner')), findsOneWidget);
      expect(_fieldText(tester, 'Körpergewicht'), '80');

      await tester.tap(find.text(t('example_banner_remove')));
      await tester.pumpAndSettle();
      expect(find.text(t('example_banner')), findsNothing);
      expect(_fieldText(tester, 'Körpergewicht'), '63');
      expect(_fieldText(tester, 'Körpergröße'), '');
    });

    testWidgets('O2 tab: the CO/CI switch follows example and restored value',
        (tester) async {
      await _startApp(tester, {..._seen, 'favourite_tabs': ['tab_o2']});
      await _acceptDisclaimer(tester);
      await tester.tap(find.text('CI'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.enterText(field, '2.6');
      await tester.pumpAndSettle();

      await _applyExample(tester);
      expect(find.text(t('o2_co_label')), findsWidgets);
      expect(tester.widget<TextField>(field).controller!.text, '4.7');

      await tester.tap(find.text(t('example_banner_remove')));
      await tester.pumpAndSettle();
      expect(find.text(t('o2_ci_label')), findsWidgets);
      expect(tester.widget<TextField>(field).controller!.text, '2.6');
    });

    testWidgets('No example is offered on a reference tab', (tester) async {
      await _startApp(tester, {..._seen, 'favourite_tabs': ['tab_reference']});
      await _acceptDisclaimer(tester);
      await tester.tap(find.byTooltip(t('help_button')));
      await tester.pumpAndSettle();
      expect(find.text(t('help_reference_purpose')), findsOneWidget);
      expect(find.text(t('example_apply')), findsNothing);
    });

    testWidgets('Reference pressures are given in mmHg throughout', (tester) async {
      await _startApp(tester, {..._seen, 'favourite_tabs': ['tab_reference']});
      await _acceptDisclaimer(tester);
      expect(find.textContaining('cmH', skipOffstage: false), findsNothing);
      expect(find.text('1 – 6 mmHg', skipOffstage: false), findsOneWidget);
    });

    testWidgets('Starring a tab moves it to the front and keeps the current tab',
        (tester) async {
      await _startApp(tester, _seen);
      await _acceptDisclaimer(tester);
      List<Tab> tabs() => tester.widget<TabBar>(find.byType(TabBar)).tabs.cast<Tab>();
      TabController controller() => tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(controller().index, 0);

      await tester.tap(find.byTooltip(t('a11y_open_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('${t('fav_add')}: ${t('tab_o2')}'));
      await tester.pumpAndSettle();
      expect(tabs().length, MainScreen.kTabs.length);
      expect(controller().index, 1);
      // Closing the drawer: still the BSA tab, with its fields.
      await tester.tapAt(const Offset(350, 400));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputCard, 'Körpergröße'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Every tab builds, and its example shows results without overflow',
        (tester) async {
      await _startApp(tester, _seen);
      await _acceptDisclaimer(tester);
      final controller = tester.widget<TabBar>(find.byType(TabBar)).controller!;
      for (var i = 0; i < MainScreen.kTabs.length; i++) {
        controller.index = i;
        await tester.pumpAndSettle();
        if (ExampleCase.instance.isAvailable(MainScreen.kTabs[i].key)) {
          await _applyExample(tester);
          expect(find.text(t('example_banner')), findsOneWidget);
          // Every input inside its plausibility range: no warning icon.
          expect(find.byIcon(Icons.warning_amber_rounded, skipOffstage: false), findsNothing,
              reason: MainScreen.kTabs[i].key);
        }
        expect(tester.takeException(), isNull, reason: MainScreen.kTabs[i].key);
      }
    });

    testWidgets('Menu: the tabs get most of the height, no label wraps',
        (tester) async {
      for (final scale in [1.0, 1.3, 2.0]) {
        await _startApp(tester, _seen, textScale: scale);
        await _acceptDisclaimer(tester);
        await tester.tap(find.byTooltip(t('a11y_open_menu')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final drawer = tester.getSize(find.byType(Drawer)).height;
        final list = tester.getSize(find.descendant(
            of: find.byType(Drawer), matching: find.byType(ListView))).height;
        expect(list / drawer, greaterThan(0.7), reason: 'text scale $scale');
        for (final key in ['combined_report_short', 'intro_menu', 'glossary_title']) {
          final label = tester.renderObject<RenderParagraph>(find.descendant(
              of: find.byType(Drawer), matching: find.text(t(key))));
          expect(label.size.height, lessThan(2 * 12 * scale), reason: '$key at $scale');
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('Menu: language and theme can be switched', (tester) async {
      await _startApp(tester, _seen);
      await _acceptDisclaimer(tester);
      await tester.tap(find.byTooltip(t('a11y_open_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('Abbreviations'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.light_mode));
      await tester.pumpAndSettle();
      expect(ThemeNotifier.instance.mode, ThemeMode.light);
      await ThemeNotifier.instance.setMode(ThemeMode.dark);
    });

    testWidgets('Abbreviations open from the menu and can be filtered', (tester) async {
      await _startApp(tester, _seen);
      await _acceptDisclaimer(tester);
      await tester.tap(find.byTooltip(t('a11y_open_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('glossary_title')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'svr');
      await tester.pumpAndSettle();
      expect(find.text('Systemischer Gefäßwiderstand'), findsOneWidget);
      expect(find.text('Hämoglobin'), findsNothing);
    });
  });
}
