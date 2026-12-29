// Tests for the selectable units (v0.4.51)
// ========================================
// The unit switch must never touch a stored value or a result, only the way
// it is shown. A number left standing next to a new unit would be the worst
// outcome, so the switch with the cursor in the field has its own test.

import 'dart:io';
import 'dart:math';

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

  group('Limits in every unit (v0.4.55)', () {
    Range of(UnitKind kind, String symbol, Range r) =>
        kind.units.firstWhere((u) => u.symbol == symbol).limits(r);

    test('Haemoglobin', () {
      expect(of(UnitKind.hemoglobin, 'g/dl', Ranges.hb).display, '4–22 g/dl');
      expect(of(UnitKind.hemoglobin, 'g/l', Ranges.hb).display, '40–220 g/l');
      expect(of(UnitKind.hemoglobin, 'mmol/l', Ranges.hb).display, '2.4–13.7 mmol/l');
      expect(of(UnitKind.hemoglobin, 'g/l', Ranges.desiredHbIncrease).display, '5–80 g/l');
      expect(of(UnitKind.hemoglobin, 'mmol/l', Ranges.desiredHbIncrease).display, '0.3–5 mmol/l');
    });

    test('Partial pressures', () {
      expect(of(UnitKind.gasPressure, 'mmHg', Ranges.paO2).display, '20–600 mmHg');
      expect(of(UnitKind.gasPressure, 'kPa', Ranges.paO2).display, '2.6–80 kPa');
      expect(of(UnitKind.gasPressure, 'kPa', Ranges.pvO2).display, '1.3–10.7 kPa');
      expect(of(UnitKind.gasPressure, 'kPa', Ranges.paCO2).display, '1.3–13.4 kPa');
    });

    test('What is plausible in the base unit is so in every other one', () {
      // Up to v0.4.54 the limits were rounded to the nearest hundredth: an Hb
      // of 22 g/dl got a warning in mmol/l, a PaO₂ of 20 mmHg one in kPa.
      for (final (kind, r) in [
        (UnitKind.hemoglobin, Ranges.hb),
        (UnitKind.hemoglobin, Ranges.desiredHbIncrease),
        (UnitKind.gasPressure, Ranges.paO2),
        (UnitKind.gasPressure, Ranges.pvO2),
        (UnitKind.gasPressure, Ranges.paCO2),
      ]) {
        for (final u in kind.units) {
          final shown = u.limits(r);
          expect(shown.contains(u.fromBase(r.min)), isTrue, reason: '${r.min} in ${u.symbol}');
          expect(shown.contains(u.fromBase(r.max)), isTrue, reason: '${r.max} in ${u.symbol}');
          expect(shown.noteKey, r.noteKey);
          // Rounded, not widened: clearly outside stays outside.
          expect(shown.contains(u.fromBase(r.min * 0.9)), isFalse, reason: u.symbol);
          expect(shown.contains(u.fromBase(r.max * 1.02)), isFalse, reason: u.symbol);
        }
      }
    });

    test('Every ampoule of KCl and MgSO₄ fits both units of its field', () {
      const kcl = 74.55, mgso4 = 246.47;
      for (final percent in [7.45, 14.9, 22.35]) {
        expect(Ranges.cardioplegiaCalafioreKclConcPercent.contains(percent), isTrue);
        expect(Ranges.cardioplegiaCalafioreKclConc.contains(percent * 10 / kcl), isTrue);
      }
      // 10 %, Cormagnesin 200 and 400, 50 %.
      for (final percent in [10.0, 20.475, 40.95, 50.0]) {
        expect(Ranges.cardioplegiaCalafioreMgConcPercent.contains(percent), isTrue);
        expect(Ranges.cardioplegiaCalafioreMgConc.contains(percent * 10 / mgso4), isTrue);
      }
      // The labels: rounded mmol/ml.
      for (final label in [0.4, 0.83, 1.66, 2.0]) {
        expect(Ranges.cardioplegiaCalafioreMgConc.contains(label), isTrue);
        expect(Ranges.cardioplegiaCalafioreMgConcPercent.contains(label * mgso4 / 10), isTrue);
      }
      // No such solution in either unit.
      expect(Ranges.cardioplegiaCalafioreMgConc.contains(2.6), isFalse);
      expect(Ranges.cardioplegiaCalafioreMgConcPercent.contains(2.6 * mgso4 / 10), isFalse);
    });
  });

  group('Persistence', () {
    test('The choice survives a restart', () async {
      await _units.select(UnitKind.gasPressure, 'kPa');
      await _units.select(UnitKind.hemoglobin, 'mmol/l');
      await _units.load();
      expect(_units.of(UnitKind.gasPressure).symbol, 'kPa');
      expect(_units.of(UnitKind.hemoglobin).symbol, 'mmol/l');
      expect(_units.of(UnitKind.resistance).symbol, 'dyn·s/cm⁵');
    });

    test('Unknown or damaged entries fall back to the base unit', () async {
      SharedPreferences.setMockInitialValues(
          {'unit_gas_pressure': 'psi', 'unit_hemoglobin': 7, 'unit_resistance': 'WU'});
      await _units.load();
      expect(_units.of(UnitKind.gasPressure).symbol, 'mmHg');
      expect(_units.of(UnitKind.hemoglobin).symbol, 'g/dl');
      expect(_units.of(UnitKind.resistance).symbol, 'WU');
    });

    test('Selecting an unknown unit changes nothing', () async {
      await _units.select(UnitKind.resistance, 'g/l');
      expect(_units.of(UnitKind.resistance).symbol, 'dyn·s/cm⁵');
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
      final pd = PatientData()..artHb = 12;
      await _units.select(UnitKind.hemoglobin, 'g/l');
      await _pump(tester, O2DeliveryScreen(patientData: pd));
      final card = tester.widget<InputCard>(_card(t('o2_art_hb')));
      expect(card.range!.min, 40);
      expect(card.range!.max, 220);
      expect(card.range!.contains(card.value), isTrue);
      expect(card.range!.display, endsWith('g/l'));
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

  // Every expected number is worked out in the unit on the card, with the
  // constants converted instead of the entries and without PatientData or
  // BgaModel. A wrong factor or one applied twice shows up here (v0.4.55).
  group('Against an independent calculation in the same unit', () {
    const perGdl = {'g/dl': 1.0, 'g/l': 10.0, 'mmol/l': 10 / 16.114};
    const perMmHg = {'mmHg': 1.0, 'kPa': 101.325 / 760};
    double typed(double v) => double.parse(v.toStringAsFixed(2));

    Future<void> enter(WidgetTester tester, Map<String, double> values) async {
      for (final e in values.entries) {
        await tester.enterText(
            _in(_card(e.key), find.byType(TextField)), formatFieldNumber(e.value));
        await tester.pump();
      }
    }

    /// Value and unit of the card, and the end of its working.
    void shows(WidgetTester tester, String label, double expected, String unit) {
      final c = tester.widget<ResultCard>(_result(label));
      expect(c.unit, unit, reason: label);
      expect(c.value, closeTo(expected, expected.abs() * 3e-4), reason: '$label in $unit');
      expect(c.steps.last.worked,
          endsWith(' ${c.value.toStringAsFixed(c.decimals)} $unit'.trimRight()), reason: label);
    }

    testWidgets('Oxygen delivery', (tester) async {
      for (final MapEntry(key: hbUnit, value: f) in perGdl.entries) {
        for (final MapEntry(key: gasUnit, value: g) in perMmHg.entries) {
          await _units.select(UnitKind.hemoglobin, hbUnit);
          await _units.select(UnitKind.gasPressure, gasUnit);
          final hbA = typed(11.3 * f), hbV = typed(11.1 * f);
          final pA = typed(180 * g), pV = typed(42 * g);
          await _pump(tester, O2DeliveryScreen(key: UniqueKey(), patientData: PatientData()..hzv = 4.7));
          await enter(tester, {
            t('o2_bsa'): 1.95, 'PaO₂': pA, 'SaO₂': 99, t('o2_art_hb'): hbA,
            'PvO₂': pV, 'SvO₂': 74, t('o2_ven_hb'): hbV,
          });
          final huefner = 1.34 / f, solubility = 0.0031 / g;
          final ca = hbA * huefner * 0.99 + pA * solubility;
          final cv = hbV * huefner * 0.74 + pV * solubility;
          shows(tester, 'CaO₂', ca, 'ml/dl');
          shows(tester, 'CvO₂', cv, 'ml/dl');
          shows(tester, 'DO₂', ca * 47, 'ml/min');
          shows(tester, 'VO₂', (ca - cv) * 47, 'ml/min');
          shows(tester, 'O₂-ER', (ca - cv) / ca * 100, '%');
          shows(tester, t('o2_min_hb'),
              (272 * 1.95 / 47 - solubility * pA) / (huefner * 0.99), hbUnit);
        }
      }
      await tester.pumpAndSettle();
    });

    testWidgets('Dilution, transfusion and ultrafiltration', (tester) async {
      for (final MapEntry(key: unit, value: f) in perGdl.entries) {
        await _units.select(UnitKind.hemoglobin, unit);
        final pd = PatientData()..ufCurrentHb = 7..ufTargetHb = 9; // opens the Hb mode
        final hb = typed(13.7 * f), rise = typed(2.5 * f);
        await _pump(tester, BSAScreen(key: UniqueKey(), patientData: pd));
        await enter(tester, {
          t('bsa_body_height'): 175, t('bsa_body_weight'): 80,
          t('bsa_current_hb'): hb, t('bsa_priming_volume'): 1400,
        });
        const men = 0.3669 * 1.75 * 1.75 * 1.75 + 0.03219 * 80 + 0.6041;
        const women = 0.3561 * 1.75 * 1.75 * 1.75 + 0.03308 * 80 + 0.1833;
        shows(tester, t('bsa_expected_hb_m'), hb * men / (men + 1.4), unit);
        shows(tester, t('bsa_expected_hb_f'), hb * women / (women + 1.4), unit);

        await _pump(tester, PediatricScreen(key: UniqueKey(), patientData: pd));
        await enter(tester, {t('bsa_body_weight'): 14, t('ped_desired_hb'): rise});
        shows(tester, t('ped_transfusion_vol'), 14 * rise * (3 / f) / 0.55, 'ml');

        final from = typed(7.4 * f), to = typed(10.2 * f);
        await _pump(tester, UltrafiltrationScreen(key: UniqueKey(), patientData: pd));
        await enter(tester, {
          t('uf_current_volume'): 4500, t('uf_current_hb'): from, t('uf_target_hb'): to,
        });
        shows(tester, t('uf_volume_remove'), 4500 * (1 - from / to), 'ml');
        shows(tester, t('uf_final_volume'), 4500 * from / to, 'ml');
      }
      await tester.pumpAndSettle();
    });

    testWidgets('Blood gases', (tester) async {
      for (final MapEntry(key: unit, value: g) in perMmHg.entries) {
        await _units.select(UnitKind.gasPressure, unit);
        for (final (o2, co2, ph, temp) in [
          (210.0, 38.0, 7.38, 28.0), (70.0, 52.0, 7.29, 18.0), (95.0, 41.0, 7.41, 39.5),
        ]) {
          final pO2 = typed(o2 * g), pCO2 = typed(co2 * g);
          await _pump(tester, HypothermiaScreen(key: UniqueKey(), bgaModel: BgaModel()));
          await enter(tester, {
            t('hypo_temp'): temp, t('hypo_pao2'): pO2, t('hypo_paco2'): pCO2, t('hypo_ph'): ph,
          });
          final f = 0.058 / (0.243 * pow(pO2 / (100 * g), 3.88) + 1) + 0.013;
          final o2T = pO2 * exp(f * (temp - 37));
          final co2T = pCO2 * pow(10, 0.0185 * (temp - 37));
          final phT = ph - 0.0147 * (temp - 37);
          shows(tester, t('hypo_corr_pao2'), o2T, unit);
          shows(tester, t('hypo_corr_paco2'), co2T, unit);
          shows(tester, t('hypo_hco3'), 0.0307 / g * co2T * pow(10, phT - 6.105), 'mmol/l');
          shows(tester, t('hypo_sat'),
              100 / (23400 * g * g * g / (o2T * o2T * o2T + 150 * g * g * o2T) + 1), '%');
        }
      }
      await tester.pumpAndSettle();
    });

    testWidgets('Resistances, from the definition in SI units', (tester) async {
      // 1 mmHg = 1333.22 dyn/cm², 1 l/min = 1000/60 cm³/s.
      for (final (unit, k) in [('dyn·s/cm⁵', 1333.22 / (1000 / 60)), ('WU', 1.0)]) {
        await _units.select(UnitKind.resistance, unit);
        final pd = PatientData()..hzvRes = 4.3..map = 68..cvp = 7..pap = 27..lap = 11;
        await _pump(tester, ResistancesScreen(key: UniqueKey(), patientData: pd));
        shows(tester, 'SVR', 61 / 4.3 * k, unit);
        shows(tester, 'PVR', 16 / 4.3 * k, unit);
        // The cited source stands for the factor 80 only.
        expect(tester.widget<ResultCard>(_result('SVR')).stepSources,
            hasLength(unit == 'WU' ? 0 : 1));
      }
      await tester.pumpAndSettle();
    });
  });

  group('PDF', () {
    test('Prints value and unit as chosen on screen', () async {
      final pd = PatientData()
        ..paO2 = 100..artHb = 12
        ..hzvRes = 5..map = 80..cvp = 5
        ..desiredHbIncrease = 2;
      final m = BgaModel()..temp = 32..paO2 = 100;
      expect(_pdf(buildO2PdfSections(pd))['PaO₂'], '100.00 mmHg');
      expect(_pdf(buildResistancesPdfSections(pd))['SVR'], '1200 dyn·s/cm⁵');

      await _units.select(UnitKind.gasPressure, 'kPa');
      await _units.select(UnitKind.hemoglobin, 'g/l');
      await _units.select(UnitKind.resistance, 'WU');
      final o2 = _pdf(buildO2PdfSections(pd));
      expect(o2['PaO₂'], '13.33 kPa');
      expect(o2['PvO₂'], startsWith('—'));
      expect(o2[t('o2_art_hb')], '120.0 g/l');
      expect(_pdf(buildResistancesPdfSections(pd))['SVR'], '15.0 WU');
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
        ..artHb = 12..currentHb = 14;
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
