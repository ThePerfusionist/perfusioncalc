// Worked calculations below the results (v0.4.54)
// ================================================
// models/calculation_steps.dart writes calculations as text. Text does not
// fail when it is wrong, so these tests read it like a learner with a pocket
// calculator would: evaluate what stands in front of the equals sign and
// compare it with what stands behind it, and the last number with the result
// the app shows. A constant changed in only one of the two places, or a
// swapped operator, ends up here.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/models/bga_model.dart';
import 'package:perfusion_calc/models/calafiore_syringe.dart';
import 'package:perfusion_calc/models/calculation_steps.dart';
import 'package:perfusion_calc/models/cardioplegia_settings.dart';
import 'package:perfusion_calc/models/finck_cannula_tables.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/models/transfusion_settings.dart';
import 'package:perfusion_calc/models/unit_settings.dart';
import 'package:perfusion_calc/screens/cardioplegia_screen.dart';
import 'package:perfusion_calc/screens/electrolytes_screen.dart';
import 'package:perfusion_calc/screens/pediatric_screen.dart';
import 'package:perfusion_calc/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shown_text.dart';

/// Pocket calculator: + − × ÷, brackets, a leading minus.
double evaluate(String text) {
  final tokens = RegExp(r'\d+(?:\.\d+)?|e|\^|[+\u2212×÷()\u00b2\u00b3\u221a]')
      .allMatches(text)
      .map((m) => m[0]!)
      .toList();
  expect(tokens.join(), text.replaceAll(' ', ''), reason: 'unknown character in "$text"');
  var i = 0;
  late double Function() sum;
  late double Function() power;
  double factor() {
    final token = tokens[i++];
    if (token == '\u2212') return -factor();
    if (token == '\u221a') return sqrt(factor());
    if (token == 'e') return e;
    double v;
    if (token == '(') {
      v = sum();
      expect(tokens[i++], ')');
    } else {
      v = double.parse(token);
    }
    // Postfix ² and ³, as the blood volume formulas write them.
    while (i < tokens.length && (tokens[i] == '\u00b2' || tokens[i] == '\u00b3')) {
      v = tokens[i++] == '\u00b2' ? v * v : v * v * v;
    }
    return v;
  }

  // Binds tighter than × and ÷ and is right associative, so that
  // e^(f × ΔT) and (x ÷ 100)^3.88 read as they are written.
  power = () {
    final base = factor();
    if (i < tokens.length && tokens[i] == '^') {
      i++;
      return pow(base, power()).toDouble();
    }
    return base;
  };

  double product() {
    var v = power();
    while (i < tokens.length && (tokens[i] == '×' || tokens[i] == '÷')) {
      v = tokens[i++] == '×' ? v * power() : v / power();
    }
    return v;
  }

  sum = () {
    var v = product();
    while (i < tokens.length && (tokens[i] == '+' || tokens[i] == '\u2212')) {
      v = tokens[i++] == '+' ? v + product() : v - product();
    }
    return v;
  };
  final v = sum();
  expect(i, tokens.length, reason: 'not read to the end: "$text"');
  return v;
}

final _worked = RegExp(r'^(.+) ([=≈]) (\u2212?[\d.]+)(?: (\S+))?$');

/// Checks every line of [steps] and that the last one ends in [result],
/// written with the [decimals] of the card and in [unit].
void check(List<CalcStep> steps, double result, String unit, int decimals) {
  for (final step in steps) {
    expect(step.formula, isNotEmpty);
    final m = _worked.firstMatch(step.worked!);
    expect(m, isNotNull, reason: step.worked);
    final shown = double.parse(m![3]!.replaceFirst('\u2212', '-'));
    final places = m[3]!.contains('.') ? m[3]!.split('.')[1].length : 0;
    // Rounded to what is shown, plus what rounded intermediate values carry.
    final rounding = 0.5 / [1, 10, 100, 1000, 10000, 100000][places];
    final value = evaluate(m[1]!);
    expect(shown, closeTo(value, rounding * 1.01 + value.abs() * 1e-4), reason: step.worked);
    if (m[2] == '=') {
      expect(shown, closeTo(value, 1e-3 + value.abs() * 1e-4), reason: 'not exact: ${step.worked}');
    }
  }
  final last = _worked.firstMatch(steps.last.worked!)!;
  expect(last[3], result.toStringAsFixed(decimals).replaceFirst('-', '\u2212'));
  expect(last[4] ?? '', unit);
}

List<String?> workedOf(List<CalcStep> steps) => [for (final s in steps) s.worked];

const _syringe = CalafioreSyringe(kclVolume: 40, kclStockConc: 2, mgVolume: 10, mgStockConc: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleNotifier.instance.setLocale(AppLocale.de);
    await UnitSettings.instance.load();
  });

  group('Numbers', () {
    test('Up to four decimals, no trailing zeros, real minus sign', () {
      expect(calcNumber(100), '100');
      expect(calcNumber(0.225), '0.225');
      expect(calcNumber(116.25), '116.25');
      expect(calcNumber(1 / 3), '0.3333');
      expect(calcNumber(-4), '\u22124');
      expect(calcNumber(0), '0');
      expect(calcNumber(-0.0), '0');
      expect(calcNumber(-0.00001), '0');
    });
  });

  group('Electrolytes', () {
    PatientData sample() => PatientData()
      ..bodyWeightElec = 70
      ..natriumIst = 120
      ..natriumSoll = 130
      ..kaliumIst = 3
      ..kaliumSoll = 4.8
      ..baseExcess = -6;

    test('Sodium, worked by hand: 10 × 70 × 0.2 = 140 mmol, ÷ 1.71 = 81.87 ml', () {
      expect(workedOf(sodiumSteps(sample())),
          ['(130 \u2212 120) × 70 × 0.2 = 140 mmol', '140 ÷ 1.71 ≈ 81.87 ml']);
    });

    test('Buffers, worked by hand: 6 × 70 × 0.3 = 126 mmol', () {
      expect(workedOf(nabicSteps(sample())),
          ['\u2212(\u22126) × 70 × 0.3 = 126 mmol', '126 ÷ 1 = 126.00 ml']);
      expect(workedOf(trisSteps(sample())),
          ['\u2212(\u22126) × 70 × 0.3 = 126 mmol', '126 ÷ 3 = 42.00 ml']);
    });

    test('Every line adds up and ends in the result of the card', () {
      for (final pd in [
        sample(),
        // Above the target: negative amounts.
        sample()
          ..natriumIst = 142
          ..kaliumIst = 5.63
          ..baseExcess = 3.7,
        // Nothing to correct.
        sample()
          ..natriumIst = 130
          ..kaliumIst = 4.8
          ..baseExcess = 0,
        sample()..bodyWeightElec = 83.4,
      ]) {
        check(sodiumSteps(pd), pd.natriumBedarf, 'ml', 2);
        check(potassiumSteps(pd), pd.kaliumBedarf, 'ml', 2);
        check(nabicSteps(pd), pd.nabic, 'ml', 2);
        check(trisSteps(pd), pd.tris, 'ml', 2);
      }
    });

    test('Without inputs the formulas are there, the numbers are not', () {
      final pd = PatientData();
      for (final steps in [
        sodiumSteps(pd), potassiumSteps(pd), nabicSteps(pd), trisSteps(pd),
      ]) {
        expect(steps, hasLength(2));
        for (final s in steps) {
          expect(s.formula, isNotEmpty);
          expect(s.worked, isNull);
        }
      }
    });
  });

  group('Blood volume', () {
    PatientData sample() => PatientData()..height = 178..weight = 80;

    test('Nadler, worked by hand for 1.78 m and 80 kg', () {
      expect(workedOf(bloodVolumeSteps(sample(), male: true)),
          ['0.3669 × 1.78³ + 0.03219 × 80 + 0.6041 \u2248 5.25 l']);
      expect(workedOf(bloodVolumeSteps(sample(), male: false)),
          ['0.3561 × 1.78³ + 0.03308 × 80 + 0.1833 \u2248 4.84 l']);
    });

    test('Every line adds up, over a range of sizes', () {
      for (final h in [150.0, 165.0, 178.0, 195.0]) {
        for (final w in [45.0, 70.0, 110.0, 160.0]) {
          final pd = PatientData()..height = h..weight = w;
          check(bloodVolumeSteps(pd, male: true), pd.bloodVolumeMale, 'l', 2);
          check(bloodVolumeSteps(pd, male: false), pd.bloodVolumeFemale, 'l', 2);
          check(lemmensSteps(pd), pd.bloodVolumeLemmens, 'l', 2);
        }
      }
    });

    test('Lemmens shows the BMI and the indexed volume on the way', () {
      final steps = lemmensSteps(PatientData()..height = 173..weight = 120);
      expect(steps, hasLength(3));
      expect(steps.first.worked, startsWith('120 ÷ 1.73²'));
      expect(steps[1].worked, contains('\u221a('));
      expect(steps.last.worked, endsWith('6.22 l'));
    });

    test('Without inputs the formulas are there, the numbers are not', () {
      final pd = PatientData();
      for (final steps in [
        bloodVolumeSteps(pd, male: true), bloodVolumeSteps(pd, male: false),
        lemmensSteps(pd),
      ]) {
        for (final s in steps) {
          expect(s.formula, isNotEmpty);
          expect(s.worked, isNull);
        }
      }
    });
  });

  // ── Every other tab, added in v0.4.54 ──────────────────────────────────
  group('The rest of the app', () {
    PatientData full() => PatientData()
      ..height = 175
      ..weight = 80
      ..currentHb = 13.5
      ..currentHct = 40
      ..primingVolume = 1400
      ..kof = 1.96
      ..hzv = 4.7
      ..artHb = 12
      ..saO2 = 99
      ..paO2 = 180
      ..venHb = 12
      ..svO2 = 75
      ..pvO2 = 42
      ..map = 70
      ..cvp = 8
      ..pap = 22
      ..lap = 9
      ..hzvRes = 4.7
      ..tubeLength = 150
      ..chInput = 24
      ..mmInput = 8
      ..ufCurrentVolume = 3000
      ..ufCurrentHct = 22
      ..ufTargetHct = 28
      ..cardioplegiaWeight = 80
      ..cardioplegiaDoseBuckberg = 10
      ..pediatricWeight = 12
      ..desiredHbIncrease = 2;

    test('BSA tab', () {
      final pd = full();
      check(bsaSteps(pd), pd.bsa, 'm²', 2);
      check(cardiacOutputSteps(pd), pd.cardiacOutput, 'l/min', 2);
      check(expectedHbSteps(pd, male: true), pd.expectedHbMale, 'g/dl', 2);
      check(expectedHbSteps(pd, male: false), pd.expectedHbFemale, 'g/dl', 2);
      check(expectedHctSteps(pd, male: true), pd.expectedHctMale, '%', 2);
      check(expectedHctSteps(pd, male: false), pd.expectedHctFemale, '%', 2);
    });

    test('Oxygen delivery tab', () {
      final pd = full();
      check(contentSteps(pd, arterial: true), pd.caO2, 'ml/dl', 2);
      check(contentSteps(pd, arterial: false), pd.cvO2, 'ml/dl', 2);
      check(cavDO2Steps(pd), pd.cavDO2, 'ml/dl', 2);
      check(oxygenFlowSteps('calc_do2', pd.caO2, pd.cardiacOutputEffective, pd.do2, 'ml/min'),
          pd.do2, 'ml/min', 2);
      check(oxygenFlowSteps('calc_do2i', pd.caO2, pd.cardiacIndexEffective, pd.do2i, 'ml/min/m²'),
          pd.do2i, 'ml/min/m²', 2);
      check(oxygenFlowSteps('calc_vo2', pd.cavDO2, pd.cardiacOutputEffective, pd.vo2, 'ml/min'),
          pd.vo2, 'ml/min', 2);
      check(oxygenFlowSteps('calc_vo2i', pd.cavDO2, pd.cardiacIndexEffective, pd.vo2i, 'ml/min/m²'),
          pd.vo2i, 'ml/min/m²', 2);
      check(o2erSteps(pd), pd.o2er, '%', 2);
      check(minCardiacOutputSteps(pd), pd.minCardiacOutput, 'l/min', 2);
      check(minHbSteps(pd), pd.minHb, 'g/dl', 2);
    });

    test('The minimum Hb follows the cardiac index when no output is entered', () {
      // cardiacOutputEffective falls back to CI × BSA; the worked line has
      // to print the value actually used, not a blank.
      final pd = full()
        ..hzv = null
        ..cardiacIndex = 2.4;
      check(minHbSteps(pd), pd.minHb, 'g/dl', 2);
      expect(minHbSteps(pd).single.worked, contains(calcNumber(pd.cardiacOutputEffective)));
    });

    test('Hypothermia tab', () {
      final m = BgaModel()
        ..paO2 = 180
        ..paCO2 = 40
        ..pH = 7.4
        ..temp = 28;
      check(bgaPaO2Steps(m), m.corrPaO2!, 'mmHg', 1);
      check(bgaPaCO2Steps(m), m.corrPaCO2!, 'mmHg', 1);
      check(bgaPhSteps(m), m.corrPH!, '', 3);
      check(bgaHco3Steps(m), m.hco3!, 'mmol/l', 1);
      check(bgaSatSteps(m), m.satFromPaO2!, '%', 1);
    });

    test('Hypothermia: cooling lowers PaO₂ and PaCO₂ and raises the pH', () {
      for (final tC in [18.0, 25.0, 32.0, 37.0, 41.0]) {
        final m = BgaModel()..paO2 = 120..paCO2 = 45..pH = 7.35..temp = tC;
        check(bgaPaO2Steps(m), m.corrPaO2!, 'mmHg', 1);
        check(bgaPaCO2Steps(m), m.corrPaCO2!, 'mmHg', 1);
        check(bgaPhSteps(m), m.corrPH!, '', 3);
        check(bgaHco3Steps(m), m.hco3!, 'mmol/l', 1);
        check(bgaSatSteps(m), m.satFromPaO2!, '%', 1);
      }
    });

    test('Buckberg mixing', () {
      final pd = full();
      check(buckbergSteps(pd), pd.buckbergDoseVolume, 'ml', 0);
      check(buckbergSteps(pd, share: 4), pd.buckbergBloodVolume, 'ml', 0);
      check(buckbergSteps(pd, share: 1), pd.buckbergCrystalloidVolume, 'ml', 0);
    });

    test('Paediatric blood volume, every age group', () {
      final pd = full();
      for (final f in [100.0, 85.0, 75.0, 70.0, 65.0]) {
        check(pediatricBloodVolumeSteps(pd, f), pd.pediatricWeight! * f, 'ml', 0);
      }
    });

    test('Paediatric full flow: the two lines are the two ends of the band', () {
      final pd = full();
      final band = finckFullFlowBand(pd.pediatricWeight!)!;
      final steps = fullFlowSteps(pd, band.minMlPerKgMin.toDouble(),
          band.maxMlPerKgMin.toDouble(), band.minLpm(pd.pediatricWeight!),
          band.maxLpm(pd.pediatricWeight!));
      expect(steps, hasLength(band.isSingleValue ? 1 : 2));
      check(steps, band.isSingleValue
              ? band.minLpm(pd.pediatricWeight!)
              : band.maxLpm(pd.pediatricWeight!),
          'l/min', 2);
    });

    test('Resistances, tube volumes, ultrafiltration and Charrière', () {
      final pd = full();
      check(resistanceSteps(pd, systemic: true), pd.svr, 'dyn·s/cm⁵', 0);
      check(resistanceSteps(pd, systemic: false), pd.pvr, 'dyn·s/cm⁵', 0);
      check(tubeVolumeSteps(pd, PatientData.kTubeMlPerCm12, pd.tubeVol12), pd.tubeVol12, 'ml', 1);
      check(tubeVolumeSteps(pd, PatientData.kTubeMlPerCm38, pd.tubeVol38), pd.tubeVol38, 'ml', 1);
      check(tubeVolumeSteps(pd, PatientData.kTubeMlPerCm14, pd.tubeVol14), pd.tubeVol14, 'ml', 1);
      check(tubeVolumeSteps(pd, PatientData.kTubeMlPerCm316, pd.tubeVol316), pd.tubeVol316, 'ml', 1);
      check(ufSteps(pd, removed: true), pd.ufVolumeToRemove, 'ml', 0);
      check(ufSteps(pd, removed: false), pd.ufFinalVolume, 'ml', 0);
      check(charriereSteps(pd, toMm: true), pd.chToMm, 'mm', 4);
      check(charriereSteps(pd, toMm: false), pd.mmToCh, 'Ch', 1);
    });

    test('Ultrafiltration also works on haemoglobin instead of haematocrit', () {
      final pd = full()
        ..ufCurrentHct = null
        ..ufTargetHct = null
        ..ufCurrentHb = 7.5
        ..ufTargetHb = 9.5;
      check(ufSteps(pd, removed: true), pd.ufVolumeToRemove, 'ml', 0);
      check(ufSteps(pd, removed: false), pd.ufFinalVolume, 'ml', 0);
    });

    test('Without inputs every formula is there and no number is', () {
      final pd = PatientData();
      final m = BgaModel();
      final all = <List<CalcStep>>[
        bsaSteps(pd), cardiacOutputSteps(pd),
        expectedHbSteps(pd, male: true), expectedHctSteps(pd, male: false),
        contentSteps(pd, arterial: true), contentSteps(pd, arterial: false),
        cavDO2Steps(pd), o2erSteps(pd), minCardiacOutputSteps(pd), minHbSteps(pd),
        oxygenFlowSteps('calc_do2', pd.caO2, pd.cardiacOutputEffective, pd.do2, 'ml/min'),
        bgaPaO2Steps(m), bgaPaCO2Steps(m), bgaPhSteps(m), bgaHco3Steps(m), bgaSatSteps(m),
        buckbergSteps(pd), buckbergSteps(pd, share: 4),
        pediatricBloodVolumeSteps(pd, 85),
        fullFlowSteps(pd, 100, 150, 0, 0),
        resistanceSteps(pd, systemic: true), resistanceSteps(pd, systemic: false),
        tubeVolumeSteps(pd, PatientData.kTubeMlPerCm12, pd.tubeVol12),
        ufSteps(pd, removed: true), ufSteps(pd, removed: false),
        charriereSteps(pd, toMm: true), charriereSteps(pd, toMm: false),
      ];
      for (final steps in all) {
        expect(steps, isNotEmpty);
        for (final s in steps) {
          expect(s.formula, isNotEmpty);
          expect(s.worked, isNull, reason: s.formula);
        }
      }
    });
  });

  group('In the selected unit (v0.4.55)', () {
    final units = UnitSettings.instance;

    test('Oxygen content: Hb and PO₂ are converted first, the formula stays', () async {
      await units.select(UnitKind.hemoglobin, 'mmol/l');
      await units.select(UnitKind.gasPressure, 'kPa');
      final pd = PatientData()..artHb = 7 / 0.6206..saO2 = 99..paO2 = 24 / 0.133322;
      final steps = contentSteps(pd, arterial: true);
      expect([for (final s in steps) s.formula], [
        'Hb in g/dl = Hb in mmol/l ÷ 0.6206',
        'PaO₂ in mmHg = PaO₂ in kPa ÷ 0.133322',
        t('calc_cao2'),
      ]);
      expect(workedOf(steps), [
        '7 ÷ 0.6206 ≈ 11.2794 g/dl',
        '24 ÷ 0.133322 ≈ 180.0153 mmHg',
        '11.2794 × 1.34 × 99 ÷ 100 + 180.0153 × 0.0031 ≈ 15.52 ml/dl',
      ]);
      check(steps, pd.caO2, 'ml/dl', 2);
    });

    test('Minimum Hb: the last line is the number on the card', () async {
      final pd = PatientData()..hzv = 4.7..kof = 1.95..saO2 = 99..paO2 = 180;
      check(minHbSteps(pd), pd.minHb, 'g/dl', 2);
      expect(minHbSteps(pd), hasLength(1));
      await units.select(UnitKind.hemoglobin, 'g/l');
      check(minHbSteps(pd), pd.minHb * 10, 'g/l', 1);
      await units.select(UnitKind.hemoglobin, 'mmol/l');
      check(minHbSteps(pd), pd.minHb * 0.6206, 'mmol/l', 2);
      expect(minHbSteps(pd).last.formula, 'Hb in mmol/l = Hb in g/dl × 0.6206');
      await units.select(UnitKind.gasPressure, 'kPa');
      check(minHbSteps(pd), pd.minHb * 0.6206, 'mmol/l', 2);
      expect(minHbSteps(pd), hasLength(3));
    });

    test('Dilution and ultrafiltration never leave the selected unit', () async {
      await units.select(UnitKind.hemoglobin, 'mmol/l');
      final pd = PatientData()
        ..height = 175..weight = 80..primingVolume = 1400
        ..currentHb = 8.5 / 0.6206
        ..ufCurrentVolume = 4500..ufCurrentHb = 4.6 / 0.6206..ufTargetHb = 6.3 / 0.6206;
      final dilution = expectedHbSteps(pd, male: true);
      expect(dilution, hasLength(1));
      expect(dilution.single.worked, startsWith('8.5 × '));
      check(dilution, pd.expectedHbMale * 0.6206, 'mmol/l', 2);
      expect(workedOf(ufSteps(pd, removed: true)), ['4500 × (1 − 4.6 ÷ 6.3) ≈ 1214 ml']);
      check(ufSteps(pd, removed: false), pd.ufFinalVolume, 'ml', 0);
    });

    test('Ultrafiltration by haematocrit ignores the Hb unit', () async {
      await units.select(UnitKind.hemoglobin, 'mmol/l');
      final pd = PatientData()..ufCurrentVolume = 3000..ufCurrentHct = 22..ufTargetHct = 28;
      expect(workedOf(ufSteps(pd, removed: true)), ['3000 × (1 − 22 ÷ 28) ≈ 643 ml']);
    });

    test('Transfusion: Davies stays in g/dl, a line in front converts', () async {
      await units.select(UnitKind.hemoglobin, 'g/l');
      final pd = PatientData()..pediatricWeight = 20..desiredHbIncrease = 2;
      expect(transfusionSteps(pd, 60).first.formula, 'Hb-Anstieg in g/dl = Hb-Anstieg in g/l ÷ 10');
      expect(workedOf(transfusionSteps(pd, 60)), ['20 ÷ 10 = 2 g/dl', '20 × 2 × 3 ÷ 0.6 = 200 ml']);
    });

    test('Blood gases in kPa: entry and result in kPa, constants in mmHg', () async {
      await units.select(UnitKind.gasPressure, 'kPa');
      const f = 0.133322;
      final m = BgaModel()..paO2 = 24 / f..paCO2 = 5.3 / f..pH = 7.4..temp = 28;
      expect(bgaPaO2Steps(m), hasLength(3));
      expect(bgaPaO2Steps(m).first.worked, startsWith('24 ÷ 0.133322'));
      expect(bgaPaO2Steps(m).last.worked, startsWith('24 × e^('));
      check(bgaPaO2Steps(m), m.corrPaO2! * f, 'kPa', 2);
      expect(workedOf(bgaPaCO2Steps(m)), ['5.3 × 10^(0.0185 × (28 − 37)) ≈ 3.61 kPa']);
      check(bgaHco3Steps(m), m.hco3!, 'mmol/l', 1);
      expect(bgaHco3Steps(m).first.formula, 'PaCO₂ in mmHg = PaCO₂ in kPa ÷ 0.133322');
      check(bgaSatSteps(m), m.satFromPaO2!, '%', 1);
      expect(bgaSatSteps(m), hasLength(2));
    });

    test('Wood units need no factor 80', () async {
      await units.select(UnitKind.resistance, 'WU');
      final pd = PatientData()..map = 70..cvp = 10..pap = 25..lap = 10..hzvRes = 5;
      expect(workedOf(resistanceSteps(pd, systemic: true)), ['(70 − 10) ÷ 5 = 12.0 WU']);
      expect(workedOf(resistanceSteps(pd, systemic: false)), ['(25 − 10) ÷ 5 = 3.0 WU']);
      expect(resistanceSteps(pd, systemic: true).single.formula, isNot(contains('80')));
    });

    test('Nothing entered: the conversions are there without numbers', () async {
      await units.select(UnitKind.hemoglobin, 'mmol/l');
      await units.select(UnitKind.gasPressure, 'kPa');
      await units.select(UnitKind.resistance, 'WU');
      final pd = PatientData();
      final m = BgaModel();
      for (final (steps, count) in [
        (contentSteps(pd, arterial: true), 3), (contentSteps(pd, arterial: false), 3),
        (minHbSteps(pd), 3), (transfusionSteps(pd, 55), 2),
        (expectedHbSteps(pd, male: true), 1), (ufSteps(pd, removed: true), 1),
        (bgaPaO2Steps(m), 3), (bgaPaCO2Steps(m), 1), (bgaHco3Steps(m), 2),
        (bgaSatSteps(m), 2), (resistanceSteps(pd, systemic: true), 1),
      ]) {
        expect(steps, hasLength(count));
        for (final s in steps) {
          expect(s.formula, isNotEmpty);
          expect(s.worked, isNull, reason: s.formula);
        }
      }
    });

    test('A formula with a constant tied to a unit names that unit', () {
      for (final (key, needed) in [
        ('calc_cao2', ['g/dl', 'mmHg']), ('calc_cvo2', ['g/dl', 'mmHg']),
        ('calc_min_hb', ['g/dl', 'mmHg']), ('calc_transfusion', ['g/dl']),
        ('calc_bga_factor', ['mmHg']), ('calc_bga_hco3', ['mmHg']), ('calc_bga_sat', ['mmHg']),
        ('calc_svr', ['mmHg']), ('calc_pvr', ['mmHg']),
        ('calc_svr_wu', ['mmHg', 'l/min']), ('calc_pvr_wu', ['mmHg', 'l/min']),
      ]) {
        for (final text in Strings.all[key]!.values) {
          for (final unit in needed) {
            expect(text, contains(unit), reason: key);
          }
        }
      }
    });
  });

  group('Constants in the formula texts', () {
    // The texts are translations and hold the constants as characters.
    void names(String key, List<double> constants) {
      for (final text in Strings.all[key]!.values) {
        for (final c in constants) {
          // Either the house format or, for a coefficient with more than
          // four decimals, the number as the paper writes it.
          final written = [calcNumber(c), c.toString()].where((written) =>
              RegExp('(?<![\\d.])${RegExp.escape(written)}(?![\\d.]*\\d)')
                  .hasMatch(text));
          expect(written, isNotEmpty, reason: '\$key: "\$text"');
        }
      }
    }

    test('Agree with the ones the model calculates with, in both languages', () {
      names('calc_elec_need', [PatientData.kIonDistributionLPerKg]);
      names('calc_elec_vol_na', [PatientData.kNaClMmolPerMl]);
      names('calc_elec_vol_k', [PatientData.kKClMmolPerMl]);
      names('calc_buffer_need', [kBaseDistributionLPerKg]);
      names('calc_buffer_vol_nabic', [kNaBicMmolPerMl]);
      names('calc_buffer_vol_tris', [kTrisMmolPerMl]);
      names('calc_dn_ideal', [PatientData.kDelNidoRecommendedMlPerKg]);
      names('calc_bv_nadler_m', [PatientData.kNadlerHeightMale,
          PatientData.kNadlerWeightMale, PatientData.kNadlerConstMale]);
      names('calc_bv_nadler_f', [PatientData.kNadlerHeightFemale,
          PatientData.kNadlerWeightFemale, PatientData.kNadlerConstFemale]);
      names('calc_bv_lemmens_indexed', [PatientData.kLemmensMlPerKg,
          PatientData.kLemmensReferenceBmi]);
      names('calc_bsa', [PatientData.kDuBoisFactor]);
      names('calc_cao2', [PatientData.kHufnerMlPerG, PatientData.kO2SolubilityPerMmHg]);
      names('calc_cvo2', [PatientData.kHufnerMlPerG, PatientData.kO2SolubilityPerMmHg]);
      names('calc_min_co', [PatientData.kCriticalDo2i]);
      names('calc_min_hb', [PatientData.kCriticalDo2i, PatientData.kHufnerMlPerG,
          PatientData.kO2SolubilityPerMmHg]);
    });
  });

  group('Transfusion', () {
    test('The worked example of Davies 2007: 20 kg, 2 g/dl, Hct 0.6', () {
      final pd = PatientData()
        ..pediatricWeight = 20
        ..desiredHbIncrease = 2;
      expect(workedOf(transfusionSteps(pd, 60)), ['20 × 2 × 3 ÷ 0.6 = 200 ml']);
    });

    test('Adds up for other concentrates; empty without a weight', () {
      final pd = PatientData()
        ..pediatricWeight = 5.4
        ..desiredHbIncrease = 1.5;
      for (final hct in [50.0, 55.0, 62.5, 70.0]) {
        check(transfusionSteps(pd, hct), pd.transfusionVolume(hct), 'ml', 0);
      }
      expect(transfusionSteps(PatientData()..desiredHbIncrease = 2, 55).single.worked, isNull);
    });
  });

  group('Calafiore', () {
    PatientData sample() => PatientData()
      ..cardioplegiaCalafioreFlow = 200
      ..cardioplegiaCalafioreSerumK = 4.5;

    test('Worked by hand: 15.5 mmol/l, 3.1 mmol/min, 116.25 ml/h', () {
      expect(workedOf(calafioreRateSteps(sample(), _syringe)), [
        '20 \u2212 4.5 = 15.5 mmol/l',
        '15.5 × 200 ÷ 1000 = 3.1 mmol/min',
        // 116.25 on the card with one decimal.
        '3.1 ÷ 1.6 × 60 ≈ ${sample().calafiorePerfusorRate(_syringe).toStringAsFixed(1)} ml/h',
      ]);
      expect(workedOf(calafioreMgSteps(sample(), _syringe)), ['116.25 × 0.4 = 46.50 mmol/h']);
      expect(workedOf(syringePotassiumSteps(_syringe)), ['40 × 2 ÷ (40 + 10) = 1.60 mmol/ml']);
      expect(workedOf(syringeMagnesiumSteps(_syringe)), ['10 × 2 ÷ (40 + 10) = 0.400 mmol/ml']);
    });

    test('Adds up for every dose, odd numbers and a stock given in percent', () {
      const kclMolarMass = 74.55;
      const fromPercent = CalafioreSyringe(
          kclVolume: 40, kclStockConc: 14.9 * 10 / kclMolarMass, mgVolume: 7, mgStockConc: 2.03);
      for (var dose = 1; dose <= 6; dose++) {
        final pd = sample()
          ..cardioplegiaCalafioreDoseNumber = dose
          ..cardioplegiaCalafioreFlow = 183
          ..cardioplegiaCalafioreSerumK = 4.37;
        for (final syringe in [_syringe, fromPercent]) {
          check(calafioreRateSteps(pd, syringe), pd.calafiorePerfusorRate(syringe), 'ml/h', 1);
          check(calafioreMgSteps(pd, syringe), pd.calafioreMgDeliveryRate(syringe), 'mmol/h', 2);
        }
      }
      final steps = syringePotassiumSteps(fromPercent, molarMass: kclMolarMass);
      expect(steps.first.worked, '14.9 × 10 ÷ 74.55 ≈ 1.9987 mmol/ml');
      check(steps, fromPercent.resultingKConc, 'mmol/ml', 2);
    });

    test('Serum value at or above the target: only the difference is worked out', () {
      final steps = calafioreRateSteps(
          sample()
            ..cardioplegiaCalafioreDoseNumber = 2
            ..cardioplegiaCalafioreSerumK = 13,
          _syringe);
      expect(workedOf(steps), ['12 \u2212 13 = \u22121 mmol/l', null, null]);
    });

    test('Pure KCl: no second volume in the bracket, no magnesium', () {
      const pure = CalafioreSyringe(kclVolume: 50, kclStockConc: 2);
      expect(workedOf(syringePotassiumSteps(pure)), ['50 × 2 ÷ 50 = 2.00 mmol/ml']);
      expect(workedOf(syringeMagnesiumSteps(pure)), [null]);
      expect(workedOf(calafioreMgSteps(sample(), pure)), [null]);
    });

    test('Nothing entered: formulas only', () {
      const none = CalafioreSyringe.empty;
      for (final s in [
        ...calafioreRateSteps(PatientData(), none),
        ...calafioreMgSteps(PatientData(), none),
        ...syringePotassiumSteps(none, molarMass: 74.55),
        ...syringeMagnesiumSteps(none, molarMass: 246.47),
      ]) {
        expect(s.formula, isNotEmpty);
        expect(s.worked, isNull);
      }
    });
  });

  group('del Nido and Bretschneider', () {
    test('Adds up at the standard ratio and at others', () {
      final pd = PatientData()
        ..cardioplegiaDelNidoCrystalloid = 830
        ..cardioplegiaDelNidoPumpFlow = 245
        ..cardioplegiaWeight = 78.5;
      for (final share in [80.0, 75.0, 50.0]) {
        check(delNidoBloodSteps(pd, share), pd.delNidoBloodFromCrystalloid(share), 'ml', 0);
        check(delNidoTotalSteps(pd, share), pd.delNidoTotalFromCrystalloid(share), 'ml', 0);
        check(delNidoBloodFlowSteps(pd, share), pd.delNidoBloodPumpFlow(share), 'ml/min', 0);
        check(delNidoTotalFlowSteps(pd, share), pd.delNidoTotalFlow(share), 'ml/min', 0);
        check(delNidoPerKgSteps(pd, share), pd.delNidoTotalPerKg(share), 'ml/kg', 1);
      }
      check(delNidoTimeSteps(pd), pd.delNidoDeliveryTimeMin, 'min', 1);
      check(delNidoIdealSteps(pd), pd.delNidoRecommendedTotal, 'ml', 0);
    });

    test('Bretschneider: 250 ml/min for 7 min is 1750 ml', () {
      final pd = PatientData()
        ..cardioplegiaBretschneiderFlow = 250
        ..cardioplegiaBretschneiderTime = 7;
      expect(workedOf(bretschneiderSteps(pd)), ['250 × 7 = 1750 ml']);
      expect(bretschneiderSteps(PatientData()).single.worked, isNull);
    });
  });

  group('Source line', () {
    test('Is put together from the entry in the source dialog', () {
      expect(plainText(AppSources.davies.shortLabel), 'Davies 2007 [25]');
      expect(plainText(AppSources.matteDelNido2012.shortLabel), 'Matte 2012 [33]');
      expect(plainText(AppSources.calafiore1995.shortLabel), 'Calafiore 1995 [34]');
      expect(plainText(AppSources.mellemgaardAstrup1960.shortLabel), 'Mellemgaard 1960 [15]');
      expect(plainText(AppSources.nahas1959.shortLabel), 'Nahas 1959 [16]');
    });
  });

  group('On screen', () {
    Future<void> pump(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(400, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: screen)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Finder card(String label) =>
        find.byWidgetPredicate((w) => w is ResultCard && w.label == label);
    Finder inCard(String label, String text) =>
        find.descendant(of: card(label), matching: findShown(text));

    testWidgets('Electrolytes: formula at once, numbers with the inputs', (tester) async {
      final pd = PatientData();
      await pump(tester, ElectrolytesScreen(patientData: pd));
      final need = '1. ${t('calc_elec_need')}';
      expect(inCard(t('elec_potassium_need'), need), findsOneWidget);
      expect(find.descendant(of: card(t('elec_potassium_need')), matching: findShownContaining('mmol')),
          findsOneWidget, reason: 'the concentration in the formula, no worked line yet');

      pd
        ..bodyWeightElec = 80
        ..kaliumIst = 3.8;
      await pump(tester, ElectrolytesScreen(key: UniqueKey(), patientData: pd));
      expect(inCard(t('elec_potassium_need'), '(4.8 \u2212 3.8) × 80 × 0.2 = 16 mmol'), findsOneWidget);
      expect(inCard(t('elec_potassium_need'), '16 ÷ 1 = 16.00 ml'), findsOneWidget);
      expect(inCard(t('elec_potassium_need'), '16.00'), findsOneWidget);
    });

    testWidgets('Every result of the tab names where its formula comes from', (tester) async {
      await pump(tester, ElectrolytesScreen(patientData: PatientData()));
      expect(inCard(t('elec_sodium_need'), 'Quelle: B. Braun 2021 [41]'), findsOneWidget);
      expect(inCard(t('elec_potassium_need'), 'Quellen: B. Braun 2026 [42], Frenkel 2021 [43]'),
          findsOneWidget);
      expect(inCard('NaBic 8,4%', 'Quelle: Mellemgaard 1960 [15]'), findsOneWidget);
      expect(inCard('TRIS 36,34%', 'Quellen: Mellemgaard 1960 [15], Nahas 1959 [16]'), findsOneWidget);
    });



    testWidgets('Pediatrics: Davies with the saved haematocrit', (tester) async {
      final pd = PatientData()
        ..pediatricWeight = 20
        ..desiredHbIncrease = 2;
      await TransfusionSettings.instance.setRbcUnitHematocritPercent(60);
      await pump(tester, PediatricScreen(patientData: pd));
      expect(inCard(t('ped_transfusion_vol'), '20 × 2 × 3 ÷ 0.6 = 200 ml'), findsOneWidget);
      expect(inCard(t('ped_transfusion_vol'), 'Quelle: Davies 2007 [25]'), findsOneWidget);
      await TransfusionSettings.instance.setRbcUnitHematocritPercent(
          TransfusionSettings.kDefaultRbcUnitHematocritPercent);
    });

    testWidgets('Cardioplegia: every result of every protocol shows its working', (tester) async {
      final cfg = CardioplegiaSettings.instance;
      await cfg.setCalafioreKclVolume(40);
      await cfg.setCalafioreKclConc(2);
      await cfg.setCalafioreMgVolume(10);
      await cfg.setCalafioreMgConc(2);
      final pd = PatientData()
        ..cardioplegiaCalafioreFlow = 200
        ..cardioplegiaCalafioreSerumK = 4.5
        ..cardioplegiaBretschneiderFlow = 250
        ..cardioplegiaBretschneiderTime = 7
        ..cardioplegiaDelNidoCrystalloid = 800
        ..cardioplegiaDelNidoPumpFlow = 250
        ..cardioplegiaWeight = 80;
      await pump(tester, CardioplegiaScreen(patientData: pd));
      expect(find.descendant(of: card(t('cardio_perfusor_rate')), matching: findShownContaining('Quelle')),
          findsNothing, reason: 'source of the target per dose is open, PROJECT_STATE § 6');
      for (final (protocol, count) in [('Calafiore', 4), ('Bretschneider', 1), ('del Nido', 7)]) {
        await tester.tap(find.text(protocol).first);
        await tester.pumpAndSettle();
        final cards = tester.widgetList<ResultCard>(find.byType(ResultCard)).toList();
        expect(cards, hasLength(count));
        for (final c in cards) {
          check(c.steps, c.value, c.unit, c.decimals);
        }
      }
      for (final set in [
        cfg.setCalafioreKclVolume, cfg.setCalafioreKclConc,
        cfg.setCalafioreMgVolume, cfg.setCalafioreMgConc,
      ]) {
        await set(null);
      }
    });
  });
}
