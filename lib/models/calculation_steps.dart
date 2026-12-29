// How a result comes about, step by step
// =======================================
// The dosing calculators used to show the finished number only. A learning
// app has to show the way there, so every one of their results now carries
// the formula and, once the inputs are complete, the same formula with the
// entered numbers (v0.4.54).
//
// THE RULE: nothing here calculates a result of its own. The number at the
// end of the last step is the value of the PatientData getter, i.e. the one
// printed large on the card. What stands in front of it is text. That the
// two belong together is checked from outside: test/calculation_steps_test
// .dart evaluates the text and compares it with the getter.
//
// Numbers use a decimal point in both languages, like every calculated
// result in the app.
//
// UNITS (v0.4.55): a working starts with the numbers the user typed and ends
// with the one on the card, both in the selected unit. Two kinds of formula:
//   - The unit cancels out or passes through (dilution, ultrafiltration,
//     the temperature corrections, Wood units): worked out in the selected
//     unit throughout.
//   - The formula holds a constant tied to a unit (1.34 ml/g, 0.0031 per
//     mmHg, Davies' factor 3 for g/dl): published form and constants stay,
//     a line in front converts the entry, a line behind converts the result.
// With the base units selected nothing is added.

import 'dart:math';

import '../i18n/app_strings.dart';
import 'bga_model.dart';
import 'calafiore_syringe.dart';
import 'patient_data.dart';
import 'unit_settings.dart';

/// One line of a worked calculation.
class CalcStep {
  /// The formula in words, already translated. Always shown.
  final String formula;

  /// The formula with the entered numbers and its result. null while an
  /// input is missing, so the formula can be studied before anything is
  /// entered.
  final String? worked;

  const CalcStep(this.formula, [this.worked]);
}

/// Up to four decimals, no trailing zeros, a real minus sign.
String calcNumber(double v) {
  var s = v.toStringAsFixed(4);
  s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  if (s == '-0' || s.isEmpty) s = '0';
  return s.replaceFirst('-', '\u2212');
}

/// A number after an operator: negative ones go in brackets.
String _arg(double v) => v < 0 ? '(${calcNumber(v)})' : calcNumber(v);

/// "[expression] = 16 mmol", with ≈ instead of = where the shown number is
/// rounded. [decimals] is given for the last step only: its number has to
/// read exactly like the one on the card.
String _equals(String expression, double result, String unit, {int? decimals}) {
  final shown = decimals == null
      ? calcNumber(result)
      : result.toStringAsFixed(decimals).replaceFirst('-', '\u2212');
  final read = double.parse(shown.replaceFirst('\u2212', '-'));
  final tolerance = 1e-9 * (result.abs() > 1 ? result.abs() : 1);
  final sign = (read - result).abs() <= tolerance ? '=' : '≈';
  // The temperature-corrected pH and the correction factor carry no unit.
  return unit.isEmpty ? '$expression $sign $shown' : '$expression $sign $shown $unit';
}

// ── Selected units ──────────────────────────────────────────────────────────

DisplayUnit _unit(UnitKind kind) => UnitSettings.instance.of(kind);

/// A conversion factor as the app uses it: 10, 0.6206, 0.133322. calcNumber
/// alone would cut the last one to 0.1333.
String _factor(double v) => v == v.roundToDouble() ? calcNumber(v) : v.toString();

/// "Hb in g/dl = Hb in mmol/l ÷ 0.6206", in front of a formula whose
/// constants belong to the base unit. Empty while that unit is selected.
/// [value] is in the base unit, null while the inputs are incomplete.
List<CalcStep> _entryInBaseUnit(UnitKind kind, String name, double? value) {
  final u = _unit(kind);
  if (u == kind.base) return const [];
  return [
    CalcStep(
        '$name in ${kind.base.symbol} = $name in ${u.symbol} ÷ ${_factor(u.factor)}',
        value == null
            ? null
            : _equals('${_arg(u.fromBase(value))} ÷ ${_factor(u.factor)}', value,
                kind.base.symbol)),
  ];
}

/// The way back: "Hb in mmol/l = Hb in g/dl × 0.6206", the last line then
/// being the number on the card.
List<CalcStep> _resultInSelectedUnit(UnitKind kind, String name, double? value) {
  final u = _unit(kind);
  if (u == kind.base) return const [];
  return [
    CalcStep(
        '$name in ${u.symbol} = $name in ${kind.base.symbol} × ${_factor(u.factor)}',
        value == null
            ? null
            : _equals('${_arg(value)} × ${_factor(u.factor)}', u.fromBase(value),
                u.symbol, decimals: u.decimals)),
  ];
}

// ── Electrolytes ────────────────────────────────────────────────────────────

/// Sodium and potassium share one pattern: the amount missing in the
/// extracellular volume, then the volume of solution that contains it.
List<CalcStep> _ionSteps({
  required String volumeFormula,
  required double? current,
  required double? target,
  required double? weight,
  required double concentration,
  required double result,
}) {
  final complete = current != null && target != null && weight != null;
  final need = complete
      ? (target - current) * weight * PatientData.kIonDistributionLPerKg
      : 0.0;
  return [
    CalcStep(
        t('calc_elec_need'),
        complete
            ? _equals(
                '(${_arg(target)} \u2212 ${_arg(current)}) × ${_arg(weight)} × '
                '${calcNumber(PatientData.kIonDistributionLPerKg)}',
                need,
                'mmol')
            : null),
    CalcStep(
        volumeFormula,
        complete
            ? _equals('${calcNumber(need)} ÷ ${calcNumber(concentration)}',
                result, 'ml', decimals: 2)
            : null),
  ];
}

List<CalcStep> sodiumSteps(PatientData pd) => _ionSteps(
      volumeFormula: t('calc_elec_vol_na'),
      current: pd.natriumIst,
      target: pd.natriumSoll,
      weight: pd.bodyWeightElec,
      concentration: PatientData.kNaClMmolPerMl,
      result: pd.natriumBedarf,
    );

List<CalcStep> potassiumSteps(PatientData pd) => _ionSteps(
      volumeFormula: t('calc_elec_vol_k'),
      current: pd.kaliumIst,
      target: pd.kaliumSoll,
      weight: pd.bodyWeightElec,
      concentration: PatientData.kKClMmolPerMl,
      result: pd.kaliumBedarf,
    );

/// Distribution volume of the base excess (Mellemgaard/Astrup 1960). The
/// getters nabic and tris hold it in a contracted form: BE × kg × 3 / (−10)
/// is −BE × kg × 0.3 ÷ 1, and BE × kg / (−10) is −BE × kg × 0.3 ÷ 3.
const double kBaseDistributionLPerKg = 0.3;

/// NaHCO₃ 8.4 % and TRIS 36.34 %: 84.01 and 121.14 g/mol, so 1 and 3 mmol/ml.
const double kNaBicMmolPerMl = 1;
const double kTrisMmolPerMl = 3;

List<CalcStep> _bufferSteps(
    PatientData pd, String volumeFormula, double concentration, double result) {
  final be = pd.baseExcess;
  final weight = pd.bodyWeightElec;
  final complete = be != null && weight != null;
  final need = complete ? -be * weight * kBaseDistributionLPerKg : 0.0;
  return [
    CalcStep(
        t('calc_buffer_need'),
        complete
            ? _equals(
                '\u2212(${calcNumber(be)}) × ${_arg(weight)} × '
                '${calcNumber(kBaseDistributionLPerKg)}',
                need,
                'mmol')
            : null),
    CalcStep(
        volumeFormula,
        complete
            ? _equals('${calcNumber(need)} ÷ ${calcNumber(concentration)}',
                result, 'ml', decimals: 2)
            : null),
  ];
}

List<CalcStep> nabicSteps(PatientData pd) =>
    _bufferSteps(pd, t('calc_buffer_vol_nabic'), kNaBicMmolPerMl, pd.nabic);

List<CalcStep> trisSteps(PatientData pd) =>
    _bufferSteps(pd, t('calc_buffer_vol_tris'), kTrisMmolPerMl, pd.tris);

// ── Pediatric transfusion (Davies 2007) ─────────────────────────────────────

/// The factor 3 belongs to an Hb rise in g/dl, so another unit is converted
/// first.
List<CalcStep> transfusionSteps(PatientData pd, double hematocritPercent) {
  final weight = pd.pediatricWeight;
  final rise = pd.desiredHbIncrease;
  final complete = weight != null && rise != null;
  return [
    ..._entryInBaseUnit(
        UnitKind.hemoglobin, t('calc_hb_rise'), complete ? rise : null),
    CalcStep(
        t('calc_transfusion'),
        !complete
            ? null
            : _equals(
                '${calcNumber(weight)} × ${_arg(rise)} × 3 ÷ '
                '${calcNumber(hematocritPercent / 100)}',
                pd.transfusionVolume(hematocritPercent),
                'ml',
                decimals: 0)),
  ];
}

// ── Calafiore ───────────────────────────────────────────────────────────────

/// Mass balance in three steps. If the serum value already meets the target,
/// only the difference is worked out: the rate is then 0 by definition
/// (calafioreDeltaK is clamped), and a note on the screen says so.
List<CalcStep> calafioreRateSteps(PatientData pd, CalafioreSyringe syringe) {
  final flow = pd.cardioplegiaCalafioreFlow;
  final serum = pd.cardioplegiaCalafioreSerumK;
  final conc = syringe.resultingKConc;
  final difference = serum == null ? null : pd.calafioreTargetK - serum;
  final perMinute = pd.calafioreDeltaK * (flow ?? 0) / 1000;
  final rate = pd.calafiorePerfusorRate(syringe);
  final complete = rate > 0;
  return [
    CalcStep(
        t('calc_cal_difference'),
        difference == null
            ? null
            : _equals('${calcNumber(pd.calafioreTargetK)} \u2212 ${_arg(serum!)}',
                difference, 'mmol/l')),
    CalcStep(
        t('calc_cal_per_minute'),
        complete
            ? _equals('${calcNumber(difference!)} × ${calcNumber(flow!)} ÷ 1000',
                perMinute, 'mmol/min')
            : null),
    CalcStep(
        t('calc_cal_rate'),
        complete
            ? _equals('${calcNumber(perMinute)} ÷ ${calcNumber(conc)} × 60',
                rate, 'ml/h', decimals: 1)
            : null),
  ];
}

List<CalcStep> calafioreMgSteps(PatientData pd, CalafioreSyringe syringe) {
  final rate = pd.calafiorePerfusorRate(syringe);
  final conc = syringe.resultingMgConc;
  return [
    CalcStep(
        t('calc_cal_mg'),
        rate > 0 && conc > 0
            ? _equals('${calcNumber(rate)} × ${calcNumber(conc)}',
                pd.calafioreMgDeliveryRate(syringe), 'mmol/h', decimals: 2)
            : null),
  ];
}

/// Concentration of one component in the finished syringe. [molarMass] is
/// given while the stock is entered in percent: the conversion to mmol/ml is
/// then a step of its own.
List<CalcStep> _syringeSteps({
  required String percentFormula,
  required String mixFormula,
  required double? volume,
  required double? stockConc,
  required double? molarMass,
  required CalafioreSyringe syringe,
  required double result,
  required int decimals,
}) {
  final complete = volume != null && stockConc != null && syringe.totalVolume > 0;
  final kcl = syringe.kclVolume ?? 0;
  final mg = syringe.mgVolume ?? 0;
  final total =
      kcl > 0 && mg > 0 ? '(${calcNumber(kcl)} + ${calcNumber(mg)})' : _arg(syringe.totalVolume);
  return [
    if (molarMass != null)
      CalcStep(
          percentFormula,
          stockConc == null
              ? null
              : _equals(
                  '${calcNumber(stockConc * molarMass / 10)} × 10 ÷ ${calcNumber(molarMass)}',
                  stockConc,
                  'mmol/ml')),
    CalcStep(
        mixFormula,
        complete
            ? _equals('${calcNumber(volume)} × ${calcNumber(stockConc)} ÷ $total',
                result, 'mmol/ml', decimals: decimals)
            : null),
  ];
}

List<CalcStep> syringePotassiumSteps(CalafioreSyringe syringe, {double? molarMass}) =>
    _syringeSteps(
      percentFormula: t('calc_syringe_percent_kcl'),
      mixFormula: t('calc_syringe_k'),
      volume: syringe.kclVolume,
      stockConc: syringe.kclStockConc,
      molarMass: molarMass,
      syringe: syringe,
      result: syringe.resultingKConc,
      decimals: 2,
    );

List<CalcStep> syringeMagnesiumSteps(CalafioreSyringe syringe, {double? molarMass}) =>
    _syringeSteps(
      percentFormula: t('calc_syringe_percent_mg'),
      mixFormula: t('calc_syringe_mg'),
      volume: syringe.mgVolume,
      stockConc: syringe.mgStockConc,
      molarMass: molarMass,
      syringe: syringe,
      result: syringe.resultingMgConc,
      decimals: 3,
    );

// ── Bretschneider ───────────────────────────────────────────────────────────

List<CalcStep> bretschneiderSteps(PatientData pd) {
  final flow = pd.cardioplegiaBretschneiderFlow;
  final time = pd.cardioplegiaBretschneiderTime;
  final volume = pd.bretschneiderVolumeFromFlow;
  return [
    CalcStep(
        t('calc_bret_volume'),
        flow != null && time != null && volume > 0
            ? _equals('${calcNumber(flow)} × ${calcNumber(time)}', volume, 'ml', decimals: 0)
            : null),
  ];
}

// ── del Nido ────────────────────────────────────────────────────────────────
// [share] is the crystalloid share of the finished cardioplegia in percent.

/// [value] scaled by blood share ÷ crystalloid share.
List<CalcStep> _bloodPart(String formula, double? value, double share, double result, String unit) => [
      CalcStep(
          formula,
          value != null && result > 0
              ? _equals('${calcNumber(value)} × ${calcNumber(100 - share)} ÷ ${calcNumber(share)}',
                  result, unit, decimals: 0)
              : null),
    ];

/// [value] scaled by 100 ÷ crystalloid share.
List<CalcStep> _whole(String formula, double? value, double share, double result, String unit) => [
      CalcStep(
          formula,
          value != null && result > 0
              ? _equals('${calcNumber(value)} × 100 ÷ ${calcNumber(share)}',
                  result, unit, decimals: 0)
              : null),
    ];

List<CalcStep> delNidoBloodSteps(PatientData pd, double share) => _bloodPart(
    t('calc_dn_blood'), pd.cardioplegiaDelNidoCrystalloid, share,
    pd.delNidoBloodFromCrystalloid(share), 'ml');

List<CalcStep> delNidoTotalSteps(PatientData pd, double share) => _whole(
    t('calc_dn_total'), pd.cardioplegiaDelNidoCrystalloid, share,
    pd.delNidoTotalFromCrystalloid(share), 'ml');

List<CalcStep> delNidoBloodFlowSteps(PatientData pd, double share) => _bloodPart(
    t('calc_dn_blood_flow'), pd.cardioplegiaDelNidoPumpFlow, share,
    pd.delNidoBloodPumpFlow(share), 'ml/min');

List<CalcStep> delNidoTotalFlowSteps(PatientData pd, double share) => _whole(
    t('calc_dn_total_flow'), pd.cardioplegiaDelNidoPumpFlow, share,
    pd.delNidoTotalFlow(share), 'ml/min');

List<CalcStep> delNidoTimeSteps(PatientData pd) {
  final volume = pd.cardioplegiaDelNidoCrystalloid;
  final flow = pd.cardioplegiaDelNidoPumpFlow;
  final time = pd.delNidoDeliveryTimeMin;
  return [
    CalcStep(
        t('calc_dn_time'),
        volume != null && flow != null && time > 0
            ? _equals('${calcNumber(volume)} ÷ ${calcNumber(flow)}', time, 'min', decimals: 1)
            : null),
  ];
}

List<CalcStep> delNidoIdealSteps(PatientData pd) {
  final weight = pd.cardioplegiaWeight;
  final total = pd.delNidoRecommendedTotal;
  return [
    CalcStep(
        t('calc_dn_ideal'),
        weight != null && total > 0
            ? _equals(
                '${calcNumber(weight)} × ${calcNumber(PatientData.kDelNidoRecommendedMlPerKg)}',
                total, 'ml', decimals: 0)
            : null),
  ];
}

List<CalcStep> delNidoPerKgSteps(PatientData pd, double share) {
  final weight = pd.cardioplegiaWeight;
  final perKg = pd.delNidoTotalPerKg(share);
  return [
    CalcStep(
        t('calc_dn_per_kg'),
        weight != null && perKg > 0
            ? _equals(
                '${calcNumber(pd.delNidoTotalFromCrystalloid(share))} ÷ ${calcNumber(weight)}',
                perKg, 'ml/kg', decimals: 1)
            : null),
  ];
}

// ── Blood volume (BSA tab) ───────────────────────────────────────────────
// Nadler 1962 for both sexes since v0.4.54, and Lemmens 2006 beside it once
// the patient is obese. The entry field holds centimetres, both formulas
// want metres, so the conversion is part of the worked line.

/// Height in metres, 0 while nothing usable is entered.
double _heightM(PatientData pd) => (pd.height ?? 0) <= 0 ? 0 : pd.height! / 100;

/// A coefficient as it stands in the paper. calcNumber stops at four
/// decimals, and Nadler's weight terms carry five, so a rounded 0.0322
/// would disagree with the formula line right above it.
String _coef(double v) => v.toString();

List<CalcStep> bloodVolumeSteps(PatientData pd, {required bool male}) {
  final h = _heightM(pd);
  final w = pd.weight;
  final complete = h > 0 && w != null && w > 0;
  final a = male ? PatientData.kNadlerHeightMale : PatientData.kNadlerHeightFemale;
  final b = male ? PatientData.kNadlerWeightMale : PatientData.kNadlerWeightFemale;
  final c = male ? PatientData.kNadlerConstMale : PatientData.kNadlerConstFemale;
  return [
    CalcStep(
        t(male ? 'calc_bv_nadler_m' : 'calc_bv_nadler_f'),
        complete
            ? _equals(
                '${_coef(a)} × ${calcNumber(h)}³ + ${_coef(b)} × '
                '${_arg(w)} + ${_coef(c)}',
                male ? pd.bloodVolumeMale : pd.bloodVolumeFemale,
                'l',
                decimals: 2)
            : null),
  ];
}

List<CalcStep> lemmensSteps(PatientData pd) {
  final h = _heightM(pd);
  final w = pd.weight;
  final complete = h > 0 && w != null && w > 0;
  final indexed = complete
      ? PatientData.kLemmensMlPerKg / sqrt(pd.bmi / PatientData.kLemmensReferenceBmi)
      : 0.0;
  return [
    CalcStep(
        t('calc_bv_bmi'),
        complete ? _equals('${_arg(w)} ÷ ${calcNumber(h)}²', pd.bmi, 'kg/m²') : null),
    CalcStep(
        t('calc_bv_lemmens_indexed'),
        complete
            ? _equals(
                '${calcNumber(PatientData.kLemmensMlPerKg)} ÷ '
                '√(${calcNumber(pd.bmi)} ÷ '
                '${calcNumber(PatientData.kLemmensReferenceBmi)})',
                indexed,
                'ml/kg')
            : null),
    CalcStep(
        t('calc_bv_lemmens'),
        complete
            ? _equals('${calcNumber(indexed)} × ${_arg(w)} ÷ 1000',
                pd.bloodVolumeLemmens, 'l', decimals: 2)
            : null),
  ];
}

// ── BSA tab ──────────────────────────────────────────────────────────────

List<CalcStep> bsaSteps(PatientData pd) {
  final h = pd.height;
  final w = pd.weight;
  final complete = pd.bsa > 0;
  return [
    CalcStep(
        t('calc_bsa'),
        complete
            ? _equals('${PatientData.kDuBoisFactor} × ${calcNumber(h!)}^0.725 × '
                '${calcNumber(w!)}^0.425', pd.bsa, 'm²', decimals: 2)
            : null),
  ];
}

List<CalcStep> cardiacOutputSteps(PatientData pd) {
  final complete = pd.bsa > 0;
  return [
    CalcStep(
        t('calc_cardiac_output'),
        complete
            ? _equals('${calcNumber(pd.bsa)} × ${calcNumber(pd.bsaCardiacIndex)}',
                pd.cardiacOutput, 'l/min', decimals: 2)
            : null),
  ];
}

List<CalcStep> expectedHbSteps(PatientData pd, {required bool male}) {
  final bv = (male ? pd.bloodVolumeMale : pd.bloodVolumeFemale) * 1000;
  final prime = pd.primingVolume;
  final hb = pd.currentHb;
  final complete = bv > 0 && prime != null && hb != null;
  // Dilution scales the Hb, whatever unit it is given in.
  final u = _unit(UnitKind.hemoglobin);
  return [
    CalcStep(
        t('calc_expected_hb'),
        complete
            ? _equals('${_arg(u.fromBase(hb))} × ${calcNumber(bv)} ÷ (${calcNumber(bv)} + '
                '${calcNumber(prime)})',
                u.fromBase(male ? pd.expectedHbMale : pd.expectedHbFemale),
                u.symbol, decimals: u.decimals ?? 2)
            : null),
  ];
}

List<CalcStep> expectedHctSteps(PatientData pd, {required bool male}) {
  final bv = (male ? pd.bloodVolumeMale : pd.bloodVolumeFemale) * 1000;
  final prime = pd.primingVolume;
  final hct = pd.currentHct;
  final complete = bv > 0 && prime != null && hct != null;
  return [
    CalcStep(
        t('calc_expected_hct'),
        complete
            ? _equals('${_arg(hct)} × ${calcNumber(bv)} ÷ (${calcNumber(bv)} + '
                '${calcNumber(prime)})',
                male ? pd.expectedHctMale : pd.expectedHctFemale, '%', decimals: 2)
            : null),
  ];
}

// ── Oxygen delivery tab ──────────────────────────────────────────────────
// The constants belong to the base units: 1.34 ml per gram of Hb, 0.0031 per
// mmHg. Entries in another unit are converted in a line of their own, so the
// formula stays the published one.

List<CalcStep> contentSteps(PatientData pd, {required bool arterial}) {
  final hb = arterial ? pd.artHb : pd.venHb;
  final sat = arterial ? pd.saO2 : pd.svO2;
  final po2 = arterial ? pd.paO2 : pd.pvO2;
  final value = arterial ? pd.caO2 : pd.cvO2;
  final complete = hb != null && sat != null && po2 != null;
  return [
    ..._entryInBaseUnit(UnitKind.hemoglobin, 'Hb', complete ? hb : null),
    ..._entryInBaseUnit(UnitKind.gasPressure,
        arterial ? 'PaO\u2082' : 'PvO\u2082', complete ? po2 : null),
    CalcStep(
        t(arterial ? 'calc_cao2' : 'calc_cvo2'),
        complete
            ? _equals('${_arg(hb)} × ${PatientData.kHufnerMlPerG} × ${_arg(sat)} ÷ 100 + '
                '${_arg(po2)} × ${PatientData.kO2SolubilityPerMmHg}',
                value, 'ml/dl', decimals: 2)
            : null),
  ];
}

List<CalcStep> cavDO2Steps(PatientData pd) {
  final complete = pd.cavDO2 > 0;
  return [
    CalcStep(
        t('calc_cavdo2'),
        complete
            ? _equals('${calcNumber(pd.caO2)} − ${calcNumber(pd.cvO2)}',
                pd.cavDO2, 'ml/dl', decimals: 2)
            : null),
  ];
}

/// The four flow-weighted values of the tab. [content] is CaO₂ for delivery
/// and Ca-vDO₂ for consumption, [perBsa] picks cardiac index over output.
List<CalcStep> oxygenFlowSteps(String key, double content, double flow,
    double value, String unit) {
  final complete = content > 0 && flow > 0;
  return [
    CalcStep(
        t(key),
        complete
            ? _equals('${calcNumber(content)} × ${calcNumber(flow)} × 10', value, unit,
                decimals: 2)
            : null),
  ];
}

List<CalcStep> o2erSteps(PatientData pd) {
  final complete = pd.do2 > 0 && pd.vo2 > 0;
  return [
    CalcStep(
        t('calc_o2er'),
        complete
            ? _equals('${calcNumber(pd.vo2)} ÷ ${calcNumber(pd.do2)} × 100',
                pd.o2er, '%', decimals: 2)
            : null),
  ];
}

List<CalcStep> minCardiacOutputSteps(PatientData pd) {
  final complete = pd.minCardiacOutput > 0;
  return [
    CalcStep(
        t('calc_min_co'),
        complete
            ? _equals('${PatientData.kCriticalDo2i} × ${calcNumber(pd.kof!)} ÷ '
                '(${calcNumber(pd.caO2)} × 10)',
                pd.minCardiacOutput, 'l/min', decimals: 2)
            : null),
  ];
}

List<CalcStep> minHbSteps(PatientData pd) {
  final complete = pd.minHb > 0;
  final co = pd.cardiacOutputEffective;
  // Two decimals only where this line is the last one.
  final last = _unit(UnitKind.hemoglobin) == UnitKind.hemoglobin.base;
  return [
    ..._entryInBaseUnit(UnitKind.gasPressure, 'PaO\u2082', complete ? pd.paO2 : null),
    CalcStep(
        t('calc_min_hb'),
        complete
            ? _equals(
                '(${PatientData.kCriticalDo2i} × ${calcNumber(pd.kof!)} − 10 × '
                '${calcNumber(co)} × ${PatientData.kO2SolubilityPerMmHg} × '
                '${_arg(pd.paO2!)}) ÷ (10 × ${calcNumber(co)} × '
                '${PatientData.kHufnerMlPerG} × ${_arg(pd.saO2!)} ÷ 100)',
                pd.minHb, 'g/dl', decimals: last ? 2 : null)
            : null),
    ..._resultInSelectedUnit(UnitKind.hemoglobin, 'Hb', complete ? pd.minHb : null),
  ];
}

// ── Hypothermia tab ──────────────────────────────────────────────────────
// Severinghaus' temperature correction. The factor of the first step is the
// one the PaO₂ correction uses, taken from the MEASURED 37 °C value.
//
// The corrections themselves multiply a pressure by a number without a unit
// and are worked out in the selected one. The factor, HCO₃⁻ and SO₂ hold
// constants in mmHg.

List<CalcStep> bgaPaO2Steps(BgaModel m) {
  final p = m.paO2;
  final tC = m.temp;
  final f = m.fTPercent;
  final corr = m.corrPaO2;
  final done = p != null && tC != null && f != null && corr != null;
  final u = _unit(UnitKind.gasPressure);
  return [
    ..._entryInBaseUnit(UnitKind.gasPressure, 'PaO\u2082', done ? p : null),
    // Five decimals, not the usual four: the factor is multiplied by the
    // temperature difference and then raised, so a rounded factor would
    // drift away from the corrected value on the next line.
    CalcStep(
        t('calc_bga_factor'),
        done
            ? _equals('0.058 ÷ (0.243 × (${_arg(p)} ÷ 100)^3.88 + 1) + 0.013',
                f / 100, '', decimals: 5)
            : null),
    CalcStep(
        t('calc_bga_pao2'),
        done
            ? _equals(
                '${_arg(u.fromBase(p))} × e^(${(f / 100).toStringAsFixed(5)} × (${_arg(tC)} − 37))',
                u.fromBase(corr), u.symbol, decimals: u.decimals ?? 1)
            : null),
  ];
}

List<CalcStep> bgaPaCO2Steps(BgaModel m) {
  final p = m.paCO2;
  final tC = m.temp;
  final corr = m.corrPaCO2;
  final done = p != null && tC != null && corr != null;
  final u = _unit(UnitKind.gasPressure);
  return [
    CalcStep(
        t('calc_bga_paco2'),
        done
            ? _equals('${_arg(u.fromBase(p))} × 10^(0.0185 × (${_arg(tC)} − 37))',
                u.fromBase(corr), u.symbol, decimals: u.decimals ?? 1)
            : null),
  ];
}

List<CalcStep> bgaPhSteps(BgaModel m) {
  final p = m.pH;
  final tC = m.temp;
  final corr = m.corrPH;
  final done = p != null && tC != null && corr != null;
  return [
    CalcStep(
        t('calc_bga_ph'),
        done
            ? _equals('${_arg(p)} − 0.0147 × (${_arg(tC)} − 37)', corr, '', decimals: 3)
            : null),
  ];
}

List<CalcStep> bgaHco3Steps(BgaModel m) {
  final co2 = m.corrPaCO2 ?? m.paCO2;
  final ph = m.corrPH ?? m.pH;
  final value = m.hco3;
  final done = co2 != null && ph != null && value != null;
  return [
    ..._entryInBaseUnit(UnitKind.gasPressure, 'PaCO\u2082', done ? co2 : null),
    CalcStep(
        t('calc_bga_hco3'),
        done
            ? _equals('0.0307 × ${calcNumber(co2)} × 10^(${calcNumber(ph)} − 6.105)',
                value, 'mmol/l', decimals: 1)
            : null),
  ];
}

List<CalcStep> bgaSatSteps(BgaModel m) {
  final p = m.corrPaO2 ?? m.paO2;
  final value = m.satFromPaO2;
  final done = p != null && value != null;
  return [
    ..._entryInBaseUnit(UnitKind.gasPressure, 'PaO\u2082', done ? p : null),
    CalcStep(
        t('calc_bga_sat'),
        done
            ? _equals(
                '100 ÷ (23400 ÷ (${calcNumber(p)}³ + 150 × ${calcNumber(p)}) + 1)',
                value, '%', decimals: 1)
            : null),
  ];
}

// ── Buckberg mixing (hidden protocol, kept working) ──────────────────────

List<CalcStep> buckbergSteps(PatientData pd, {int? share}) {
  final w = pd.cardioplegiaWeight;
  final dose = pd.cardioplegiaDoseBuckberg;
  final complete = pd.buckbergDoseVolume > 0;
  if (share == null) {
    return [
      CalcStep(
          t('calc_buckberg_total'),
          complete
              ? _equals('${calcNumber(w!)} × ${calcNumber(dose!)}',
                  pd.buckbergDoseVolume, 'ml', decimals: 0)
              : null),
    ];
  }
  return [
    CalcStep(
        t(share == 4 ? 'calc_buckberg_blood' : 'calc_buckberg_crystalloid'),
        complete
            ? _equals('${calcNumber(pd.buckbergDoseVolume)} × $share ÷ 5',
                share == 4 ? pd.buckbergBloodVolume : pd.buckbergCrystalloidVolume,
                'ml', decimals: 0)
            : null),
  ];
}

// ── Paediatric tab ───────────────────────────────────────────────────────

List<CalcStep> pediatricBloodVolumeSteps(PatientData pd, double mlPerKg) {
  final w = pd.pediatricWeight;
  return [
    CalcStep(
        t('calc_ped_bv'),
        w == null || w <= 0
            ? null
            : _equals('${calcNumber(w)} × ${calcNumber(mlPerKg)}', w * mlPerKg, 'ml',
                decimals: 0)),
  ];
}

/// The one card of the app that prints a band instead of a single number,
/// so this is the one place where the last line is not the card's value:
/// the two lines are the two ends of the band, and the card shows both.
List<CalcStep> fullFlowSteps(PatientData pd, double minMlPerKgMin,
    double maxMlPerKgMin, double minValue, double maxValue) {
  final w = pd.pediatricWeight;
  final single = minMlPerKgMin == maxMlPerKgMin;
  String? line(double factor, double value) => w == null || w <= 0
      ? null
      : _equals('${calcNumber(w)} × ${calcNumber(factor)} ÷ 1000', value, 'l/min',
          decimals: 2);
  return [
    CalcStep(t(single ? 'calc_ped_full_flow' : 'calc_ped_full_flow_min'),
        line(minMlPerKgMin, minValue)),
    if (!single)
      CalcStep(t('calc_ped_full_flow_max'), line(maxMlPerKgMin, maxValue)),
  ];
}

// ── Resistances tab ──────────────────────────────────────────────────────
// A Wood unit is mmHg·min/l, so the factor 80 only belongs to dyn·s/cm⁵.

List<CalcStep> resistanceSteps(PatientData pd, {required bool systemic}) {
  final high = systemic ? pd.map : pd.pap;
  final low = systemic ? pd.cvp : pd.lap;
  final co = pd.hzvRes;
  final value = systemic ? pd.svr : pd.pvr;
  final complete = high != null && low != null && co != null && co > 0;
  final u = _unit(UnitKind.resistance);
  final wood = u != UnitKind.resistance.base;
  return [
    CalcStep(
        t('${systemic ? 'calc_svr' : 'calc_pvr'}${wood ? '_wu' : ''}'),
        complete
            ? _equals(
                '(${_arg(high)} − ${_arg(low)}) ÷ ${calcNumber(co)}${wood ? '' : ' × 80'}',
                u.fromBase(value), u.symbol, decimals: u.decimals ?? 0)
            : null),
  ];
}

// ── Tube volume tab ──────────────────────────────────────────────────────

List<CalcStep> tubeVolumeSteps(PatientData pd, double mlPerCm, double value) {
  final l = pd.tubeLength;
  return [
    CalcStep(
        t('calc_tube_volume'),
        l == null || l <= 0
            ? null
            : _equals('${calcNumber(l)} × ${calcNumber(mlPerCm)}', value, 'ml',
                decimals: 1)),
  ];
}

// ── Ultrafiltration tab ──────────────────────────────────────────────────

List<CalcStep> ufSteps(PatientData pd, {required bool removed}) {
  final v = pd.ufCurrentVolume;
  // Hct in percent, or Hb in the selected unit: only the ratio counts.
  final u = _unit(UnitKind.hemoglobin);
  double? shown(double? hb) => hb == null ? null : u.fromBase(hb);
  final m1 = pd.ufCurrentHct ?? shown(pd.ufCurrentHb);
  final m2 = pd.ufTargetHct ?? shown(pd.ufTargetHb);
  final complete =
      v != null && v > 0 && m1 != null && m2 != null && m1 > 0 && m2 > m1;
  if (removed) {
    return [
      CalcStep(
          t('calc_uf_remove'),
          complete
              ? _equals('${calcNumber(v)} × (1 − ${calcNumber(m1)} ÷ ${calcNumber(m2)})',
                  pd.ufVolumeToRemove, 'ml', decimals: 0)
              : null),
    ];
  }
  return [
    CalcStep(
        t('calc_uf_final'),
        complete
            ? _equals('${calcNumber(v)} − ${calcNumber(pd.ufVolumeToRemove)}',
                pd.ufFinalVolume, 'ml', decimals: 0)
            : null),
  ];
}

// ── Charrière tab ────────────────────────────────────────────────────────

List<CalcStep> charriereSteps(PatientData pd, {required bool toMm}) {
  final v = toMm ? pd.chInput : pd.mmInput;
  return [
    CalcStep(
        t(toMm ? 'calc_ch_to_mm' : 'calc_mm_to_ch'),
        v == null || v <= 0
            ? null
            : _equals(toMm ? '${calcNumber(v)} ÷ 3' : '${calcNumber(v)} × 3',
                toMm ? pd.chToMm : pd.mmToCh, toMm ? 'mm' : 'Ch',
                decimals: toMm ? 4 : 1)),
  ];
}
