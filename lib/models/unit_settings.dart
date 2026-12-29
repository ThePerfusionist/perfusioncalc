// Selectable display units
// ========================
// Blood gases, haemoglobin and vascular resistances are reported in
// different units depending on country and laboratory. The user picks one in
// the field itself; the choice applies to that quantity on every tab and in
// the PDF, and survives restarts.
//
// THE RULE: units exist at the edge of the screen only. PatientData, BgaModel,
// Ranges and the example patient keep working in the base unit (mmHg, g/dl,
// mmol/l, dyn·s/cm⁵), the one the cited formulas are written in. Switching
// therefore never changes a stored value, only how it is shown, and no
// formula had to be touched. The working below a result starts and ends in
// the selected unit, too (models/calculation_steps.dart, v0.4.55).
//
// Haemodynamic pressures (MAP, CVP, PAP, LAP, reference table) are NOT
// selectable: they stay in mmHg throughout (maintainer decision).

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ranges.dart';

/// One way of displaying a quantity.
class DisplayUnit {
  final String symbol;

  /// Multiplier from the base unit to this one.
  final double factor;

  /// Decimals of a calculated result, and increment of the − / + buttons.
  /// null for the base unit: there the card decides, as before.
  final int? decimals;
  final double? step;

  /// Decimals of a plausibility limit converted into this unit, see
  /// [limits]. null for a unit no input field is shown in.
  final int? limitDecimals;

  const DisplayUnit(this.symbol, this.factor,
      {this.decimals, this.step, this.limitDecimals});

  double fromBase(double v) => v * factor;
  double toBase(double v) => v / factor;

  /// The plausibility range [base], given in the base unit, as limits a
  /// reader of this unit would write down: "2.4–13.7 mmol/l" instead of
  /// "2.48–13.65" (v0.4.55).
  ///
  /// Always rounded OUTWARD. Up to v0.4.54 the limits were rounded to the
  /// nearest hundredth, and half of them ended up inside the real one: an Hb
  /// of 22 g/dl was fine in g/dl and carried a warning in mmol/l
  /// (13.6532 > 13.65). What is plausible in the base unit now stays
  /// plausible in every other one.
  Range limits(Range base) {
    final places = limitDecimals;
    if (places == null) {
      return Range(fromBase(base.min), fromBase(base.max), symbol, noteKey: base.noteKey);
    }
    final scale = pow(10, places);
    double outward(double v, {required bool up}) {
      final scaled = fromBase(v) * scale;
      final nearest = scaled.roundToDouble();
      // 22 g/dl are 220 g/l, not 220.00000000000003 rounded up to 221.
      if ((scaled - nearest).abs() < 1e-6) return nearest / scale;
      return (up ? scaled.ceilToDouble() : scaled.floorToDouble()) / scale;
    }

    return Range(outward(base.min, up: false), outward(base.max, up: true), symbol,
        noteKey: base.noteKey);
  }
}

/// The quantities with a choice. The first unit is the base unit and the
/// default, so an existing installation looks the same after the update.
enum UnitKind {
  /// Partial pressures PO₂ and PCO₂. 1 mmHg = 133.322 Pa by definition.
  gasPressure('unit_gas_pressure', [
    DisplayUnit('mmHg', 1),
    DisplayUnit('kPa', 0.133322, decimals: 2, step: 0.1, limitDecimals: 1),
  ]),

  /// mmol/l refers to the haemoglobin MONOMER (one haem group), as
  /// laboratories report it: 10 / 16.114 g/mmol = 0.6206. Per tetramer the
  /// number would be a quarter of that.
  /// Source: Zwart A et al. (ICSH standard 1995). J Clin Pathol.
  /// 1996;49(4):271-274 (AppSources.icshZwart1996).
  hemoglobin('unit_hemoglobin', [
    DisplayUnit('g/dl', 1),
    DisplayUnit('g/l', 10, decimals: 1, step: 1, limitDecimals: 0),
    DisplayUnit('mmol/l', 0.6206, decimals: 2, step: 0.1, limitDecimals: 1),
  ]),

  /// 1 Wood unit = 1 mmHg·min/l = 80 dyn·s/cm⁵ - the same factor 80 as in
  /// PatientData.svr / pvr (Skimming 1997).
  resistance('unit_resistance', [
    DisplayUnit('dyn\u00b7s/cm\u2075', 1),
    DisplayUnit('WU', 1 / 80, decimals: 1),
  ]);

  final String prefsKey;
  final List<DisplayUnit> units;

  /// The unit the models calculate in.
  DisplayUnit get base => units.first;

  const UnitKind(this.prefsKey, this.units);
}

/// Same persisted-singleton pattern as TransfusionSettings: loaded once in
/// main() before the first frame.
class UnitSettings extends ChangeNotifier {
  static final UnitSettings instance = UnitSettings._();
  UnitSettings._();

  final Map<UnitKind, DisplayUnit> _selected = {};

  DisplayUnit of(UnitKind kind) => _selected[kind] ?? kind.base;

  Future<void> load() async {
    final SharedPreferences p;
    try {
      p = await SharedPreferences.getInstance();
    } catch (_) {
      return; // SharedPreferences unavailable -> base units
    }
    _selected.clear();
    for (final kind in UnitKind.values) {
      // get(), not getString(): a value of another type must not throw here.
      final stored = p.get(kind.prefsKey);
      // An unknown symbol (tampered, or from a newer version) is ignored.
      for (final u in kind.units) {
        if (u.symbol == stored) _selected[kind] = u;
      }
    }
  }

  Future<void> select(UnitKind kind, String symbol) async {
    final unit = kind.units.firstWhere((u) => u.symbol == symbol, orElse: () => of(kind));
    if (unit == of(kind)) return;
    _selected[kind] = unit;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(kind.prefsKey, symbol);
    } catch (_) {
      // Persisting failed -> the choice still applies for this session.
    }
  }
}
