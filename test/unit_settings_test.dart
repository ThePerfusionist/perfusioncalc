// Tests for the selectable units (v0.4.51)
// ========================================
// The unit switch must never touch a stored value or a result, only the way
// it is shown. A number left standing next to a new unit would be the worst
// outcome, so the switch with the cursor in the field has its own test.

import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/models/bga_model.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/models/ranges.dart';
import 'package:perfusion_calc/models/unit_settings.dart';
import 'package:perfusion_calc/screens/bsa_screen.dart';
import 'package:perfusion_calc/screens/electrolytes_screen.dart';
import 'package:perfusion_calc/screens/hypothermia_screen.dart';
import 'package:perfusion_calc/screens/o2_delivery_screen.dart';
import 'package:perfusion_calc/screens/pediatric_screen.dart';
import 'package:perfusion_calc/screens/resistances_screen.dart';
import 'package:perfusion_calc/screens/ultrafiltration_screen.dart';
import 'package:perfusion_calc/utils/pdf_export.dart';
import 'package:perfusion_calc/widgets/common.dart';
import 'package:perfusion_calc/widgets/tab_help.dart';
import 'package:perfusion_calc/widgets/unit_cards.dart';

import 'shown_text.dart';

final _units = UnitSettings.instance;

Future<void> _pump(WidgetTester tester, Widget screen,
    {double width = 360, double textScale = 1.0}) async {
  const height = 12000.0;
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(fontFamily: 'Roboto'),
    home: MediaQuery(
      data: MediaQueryData(size: Size(width, height), textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: screen),
    ),
  ));
  await tester.pump();
}

Finder _card(String label) =>
    find.byWidgetPredicate((w) => w is InputCard && w.label == label);
Finder _result(String label) =>
    find.byWidgetPredicate((w) => w is ResultCard && w.label == label);
Finder _in(Finder card, Finder what) => find.descendant(of: card, matching: what);

String _fieldText(WidgetTester tester, String label) => tester
    .widget<TextField>(_in(_card(label), find.byType(TextField)))
    .controller!
    .text;

/// All rows of a PDF, as "value unit" by label.
Map<String, String> _pdf(List<PdfSection> sections) => {
      for (final s in sections)
        for (final r in s.rows) r.label: '${r.value} ${r.unit}'.trim(),
    };

void main() {
  // The real font, for the overflow test - see onboarding_test.dart.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Roboto');
    for (final f in ['Regular', 'Bold']) {
      loader.addFont(File('assets/fonts/Roboto-$f.ttf')
          .readAsBytes()
          .then((b) => b.buffer.asByteData()));
    }
    await loader.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _units.load(); // back to the base units
    await LocaleNotifier.instance.setLocale(AppLocale.en);
  });

  String show(UnitKind kind, double base, String symbol) {
    final u = kind.units.firstWhere((u) => u.symbol == symbol);
    return u.fromBase(base).toStringAsFixed(2);
  }

  group('Conversion', () {
    test('The first unit is the base unit and the default', () {
      for (final kind in UnitKind.values) {
        expect(kind.units.first.factor, 1, reason: kind.name);
        expect(_units.of(kind), kind.units.first, reason: kind.name);
      }
    });

    test('Known pairs', () {
      expect(show(UnitKind.gasPressure, 40, 'kPa'), '5.33');
      expect(show(UnitKind.gasPressure, 100, 'kPa'), '13.33');
      expect(show(UnitKind.hemoglobin, 15, 'g/l'), '150.00');
      expect(show(UnitKind.hemoglobin, 15, 'mmol/l'), '9.31');
      expect(show(UnitKind.calcium, 1.25, 'mg/dl'), '5.01');
      expect(show(UnitKind.resistance, 1200, 'WU'), '15.00');
    });

    test('There and back returns the same value', () {
      for (final kind in UnitKind.values) {
        for (final u in kind.units) {
          for (final v in [0.7, 7.35, 40.0, 1234.5]) {
            expect(u.toBase(u.fromBase(v)), closeTo(v, 1e-9), reason: u.symbol);
          }
        }
      }
    });
  });

  group('Persistence', () {
    test('The choice survives a restart', () async {
      await _units.select(UnitKind.gasPressure, 'kPa');
      await _units.select(UnitKind.hemoglobin, 'mmol/l');
      await _units.load();
      expect(_units.of(UnitKind.gasPressure).symbol, 'kPa');
      expect(_units.of(UnitKind.hemoglobin).symbol, 'mmol/l');
      expect(_units.of(UnitKind.calcium).symbol, 'mmol/l');
    });

    test('Unknown or damaged entries fall back to the base unit', () async {
      SharedPreferences.setMockInitialValues(
          {'unit_gas_pressure': 'psi', 'unit_hemoglobin': 7, 'unit_calcium': 'mg/dl'});
      await _units.load();
      expect(_units.of(UnitKind.gasPressure).symbol, 'mmHg');
      expect(_units.of(UnitKind.hemoglobin).symbol, 'g/dl');
      expect(_units.of(UnitKind.calcium).symbol, 'mg/dl');
    });

    test('Selecting an unknown unit changes nothing', () async {
      await _units.select(UnitKind.calcium, 'g/l');
      expect(_units.of(UnitKind.calcium).symbol, 'mmol/l');
    });
  });

  group('Input fields', () {
    testWidgets('Switching converts the number, the stored value stays', (tester) async {
      final pd = PatientData()..paO2 = 100..pvO2 = 40;
      await _pump(tester, O2DeliveryScreen(patientData: pd));
      expect(_fieldText(tester, 'PaO₂'), '100');
      await tester.tap(_in(_card('PaO₂'), find.text('kPa')));
      await tester.pump();
      // Both gas fields follow, wherever the switch was tapped.
      expect(_fieldText(tester, 'PaO₂'), '13.33');
      expect(_fieldText(tester, 'PvO₂'), '5.33');
      expect(pd.paO2, 100);
      expect(pd.pvO2, 40);
      await tester.tap(_in(_card('PvO₂'), find.text('mmHg')));
      await tester.pump();
      expect(_fieldText(tester, 'PaO₂'), '100');
      expect(_fieldText(tester, 'PvO₂'), '40');
      await tester.pumpAndSettle();
    });

    testWidgets('Switching with the cursor in the field converts it too', (tester) async {
      final pd = PatientData();
      await _pump(tester, O2DeliveryScreen(patientData: pd));
      await tester.enterText(_in(_card('PvO₂'), find.byType(TextField)), '40');
      await tester.pump();
      final field = tester.widget<TextField>(_in(_card('PvO₂'), find.byType(TextField)));
      expect(field.focusNode!.hasFocus, isTrue);
      // Not via a tap: that would take the focus away first.
      await _units.select(UnitKind.gasPressure, 'kPa');
      await tester.pump();
      expect(field.focusNode!.hasFocus, isTrue);
      expect(_fieldText(tester, 'PvO₂'), '5.33');
      expect(pd.pvO2, 40);
    });

    testWidgets('A value typed in the other unit gives the same results', (tester) async {
      final a = PatientData()..artHb = 12..saO2 = 98..paO2 = 150;
      await _units.select(UnitKind.hemoglobin, 'g/l');
      await _units.select(UnitKind.gasPressure, 'kPa');
      final b = PatientData()..saO2 = 98;
      await _pump(tester, O2DeliveryScreen(patientData: b));
      await tester.enterText(_in(_card(t('o2_art_hb')), find.byType(TextField)), '120');
      await tester.enterText(_in(_card('PaO₂'), find.byType(TextField)), '19.9983');
      await tester.pump();
      expect(b.artHb, closeTo(12, 1e-9));
      expect(b.paO2, closeTo(150, 1e-3));
      expect(b.caO2, closeTo(a.caO2, 1e-4));
    });

    testWidgets('The buttons step in the shown unit', (tester) async {
      await _units.select(UnitKind.hemoglobin, 'g/l');
      final pd = PatientData()..currentHb = 14;
      await _pump(tester, BSAScreen(patientData: pd));
      final card = _card(t('bsa_current_hb'));
      await tester.tap(_in(card, find.byIcon(Icons.add)));
      await tester.pump();
      expect(_fieldText(tester, t('bsa_current_hb')), '141');
      expect(pd.currentHb, closeTo(14.1, 1e-9));
    });

    testWidgets('The plausible range is converted along', (tester) async {
      final pd = PatientData()..calziumIst = 1.2;
      await _units.select(UnitKind.calcium, 'mg/dl');
      await _pump(tester, ElectrolytesScreen(patientData: pd));
      final card = tester.widget<InputCard>(_card(t('elec_calcium_current')));
      expect(card.range!.min, closeTo(Ranges.calzium.min * 4.008, 0.005));
      expect(card.range!.max, closeTo(Ranges.calzium.max * 4.008, 0.005));
      expect(card.range!.contains(card.value), isTrue);
      expect(card.range!.display, endsWith('mg/dl'));
      // A limit typed exactly as shown is still inside.
      expect(card.range!.max, double.parse(formatFieldNumber(card.range!.max)));
    });

    testWidgets('Hct mode of the ultrafiltration keeps its percent', (tester) async {
      await _pump(tester, UltrafiltrationScreen(patientData: PatientData()));
      expect(tester.widget<InputCard>(_card(t('uf_current_hct'))).unit, '%');
      expect(find.byType(UnitInputCard), findsNothing);
    });
  });

  group('Results', () {
    testWidgets('SVR and PVR switch on the card, with their usual range', (tester) async {
      final pd = PatientData()..hzvRes = 5..map = 80..cvp = 5..pap = 20..lap = 10;
      await _pump(tester, ResistancesScreen(patientData: pd));
      expect(_in(_result('SVR'), find.text('1200')), findsOneWidget);
      expect(_in(_result('SVR'), findShown('(900–1200 dyn·s/cm⁵)')), findsOneWidget);
      await tester.tap(_in(_result('SVR'), find.text('WU')));
      await tester.pumpAndSettle();
      expect(_in(_result('SVR'), find.text('15.0')), findsOneWidget);
      expect(_in(_result('SVR'), findShown('(11.3–15.0 WU)')), findsOneWidget);
      expect(_in(_result('PVR'), find.text('2.0')), findsOneWidget);
      expect(_in(_result('PVR'), findShown('(1.9–3.8 WU)')), findsOneWidget);
      expect(pd.svr, 1200);
    });

    testWidgets('Temperature-corrected gases and the rule of thumb in kPa', (tester) async {
      final m = BgaModel()..temp = 32..paO2 = 100..paCO2 = 40..pH = 7.4;
      await _units.select(UnitKind.gasPressure, 'kPa');
      await _pump(tester, HypothermiaScreen(bgaModel: m));
      expect(_in(_result(t('hypo_corr_paco2')),
          find.text((m.corrPaCO2! * 0.133322).toStringAsFixed(2))), findsOneWidget);
      expect(_in(_result(t('hypo_corr_pao2')),
          find.text((m.corrPaO2! * 0.133322).toStringAsFixed(2))), findsOneWidget);
      expect(findShown('− 0.67 kPa / °C'), findsOneWidget);
      expect(findShown('− 0.27 kPa / °C'), findsOneWidget);
    });

    testWidgets('Rule of thumb: the total follows the direction of the rule', (tester) async {
      // Below 37 °C the gases fall and the pH rises - like the corrected
      // values on the same tab. Above 37 °C it is the other way round.
      final m = BgaModel()..temp = 28..paO2 = 200..paCO2 = 40..pH = 7.4;
      await _pump(tester, HypothermiaScreen(bgaModel: m));
      expect(m.corrPaO2, lessThan(200));
      expect(m.corrPaCO2, lessThan(40));
      expect(m.corrPH, greaterThan(7.4));
      for (final s in ['−45', '−18', '+0.135']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      await _pump(tester, HypothermiaScreen(key: UniqueKey(), bgaModel: m..temp = 39));
      for (final s in ['+10', '+4', '−0.030']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
    });
  });

  group('PDF', () {
    test('Prints value and unit as chosen on screen', () async {
      final pd = PatientData()
        ..paO2 = 100..artHb = 12
        ..calziumIst = 1.25
        ..hzvRes = 5..map = 80..cvp = 5
        ..desiredHbIncrease = 2;
      final m = BgaModel()..temp = 32..paO2 = 100;
      expect(_pdf(buildO2PdfSections(pd))['PaO₂'], '100.00 mmHg');
      expect(_pdf(buildResistancesPdfSections(pd))['SVR'], '1200 dyn·s/cm⁵');
      expect(_pdf(buildElectrolytesPdfSections(pd))[t('elec_calcium_current')], '1.25 mmol/l');

      await _units.select(UnitKind.gasPressure, 'kPa');
      await _units.select(UnitKind.hemoglobin, 'g/l');
      await _units.select(UnitKind.calcium, 'mg/dl');
      await _units.select(UnitKind.resistance, 'WU');
      final o2 = _pdf(buildO2PdfSections(pd));
      expect(o2['PaO₂'], '13.33 kPa');
      expect(o2['PvO₂'], startsWith('—'));
      expect(o2[t('o2_art_hb')], '120.0 g/l');
      expect(_pdf(buildResistancesPdfSections(pd))['SVR'], '15.0 WU');
      expect(_pdf(buildElectrolytesPdfSections(pd))[t('elec_calcium_current')], '5.01 mg/dl');
      expect(_pdf(buildPediatricPdfSections(pd))[t('ped_desired_hb')], '20.0 g/l');
      expect(_pdf(buildHypothermiaPdfSections(m))[t('hypo_pao2')], '13.33 kPa');
    });
  });

  group('Layout and help', () {
    testWidgets('No overflow in any unit (DE, 360 dp, text ×2.0)', (tester) async {
      await LocaleNotifier.instance.setLocale(AppLocale.de);
      final pd = PatientData()
        ..hzvRes = 5..map = 80..cvp = 5..pap = 20..lap = 10
        ..paO2 = 900 // out of range: the warning icon takes room, too
        ..artHb = 12..calziumIst = 1.25..currentHb = 14;
      final m = BgaModel()..temp = 32..paO2 = 100..paCO2 = 40..pH = 7.4;
      for (var i = 0; i < 3; i++) {
        for (final kind in UnitKind.values) {
          await _units.select(kind, kind.units[i % kind.units.length].symbol);
        }
        for (final screen in <Widget>[
          BSAScreen(patientData: pd),
          O2DeliveryScreen(patientData: pd),
          HypothermiaScreen(bgaModel: m),
          ElectrolytesScreen(patientData: pd),
          UltrafiltrationScreen(patientData: pd),
          ResistancesScreen(patientData: pd),
          PediatricScreen(patientData: pd),
        ]) {
          await _pump(tester, screen, textScale: 2.0);
          expect(tester.takeException(), isNull, reason: '${screen.runtimeType}, unit $i');
        }
      }
    });

    test('Every quantity is explained in the help of a tab', () {
      expect(kTabUnits.values.expand((k) => k).toSet(), UnitKind.values.toSet());
      expect(kTabHelp.keys, containsAll(kTabUnits.keys));
      for (final kind in UnitKind.values) {
        for (final u in kind.units) {
          expect(unitHelp(kind), contains(u.symbol), reason: kind.name);
        }
      }
    });
  });
}
