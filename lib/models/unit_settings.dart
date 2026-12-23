// Selectable display units
// ========================
// Blood gases, haemoglobin, calcium and vascular resistances are reported in
// different units depending on country and laboratory. The user picks one in
// the field itself; the choice applies to that quantity on every tab and in
// the PDF, and survives restarts.
//
// THE RULE: units exist at the edge of the screen only. PatientData, BgaModel,
// Ranges and the example patient keep working in the base unit (mmHg, g/dl,
// mmol/l, dyn·s/cm⁵), the one the cited formulas are written in. Switching
// therefore never changes a stored value, only how it is shown, and no
// formula had to be touched.
//
// Haemodynamic pressures (MAP, CVP, PAP, LAP, reference table) are NOT
// selectable: they stay in mmHg throughout (maintainer decision).

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One way of displaying a quantity.
class DisplayUnit {
  final String symbol;

  /// Multiplier from the base unit to this one.
  final double factor;

  /// Decimals of a calculated result, and increment of the − / + buttons.
  /// null for the base unit: there the card decides, as before.
  final int? decimals;
  final double? step;

  const DisplayUnit(this.symbol, this.factor, {this.decimals, this.step});

  double fromBase(double v) => v * factor;
  double toBase(double v) => v / factor;
}

/// The quantities with a choice. The first unit is the base unit and the
/// default, so an existing installation looks the same after the update.
enum UnitKind {
  /// Partial pressures PO₂ and PCO₂. 1 mmHg = 133.322 Pa by definition.
  gasPressure('unit_gas_pressure', [
    DisplayUnit('mmHg', 1),
    DisplayUnit('kPa', 0.133322, decimals: 2, step: 0.1),
  ]),

  /// mmol/l refers to the haemoglobin MONOMER (one haem group), as
  /// laboratories report it: 10 / 16.114 g/mmol = 0.6206. Per tetramer the
  /// number would be a quarter of that.
  /// Source: Zwart A et al. (ICSH standard 1995). J Clin Pathol.
  /// 1996;49(4):271-274 (AppSources.icshZwart1996).
  hemoglobin('unit_hemoglobin', [
    DisplayUnit('g/dl', 1),
    DisplayUnit('g/l', 10, decimals: 1, step: 1),
    DisplayUnit('mmol/l', 0.6206, decimals: 2, step: 0.1),
  ]),

  /// Molar mass of calcium 40.08 g/mol, so 1 mmol/l = 4.008 mg/dl.
  calcium('unit_calcium', [
    DisplayUnit('mmol/l', 1),
    DisplayUnit('mg/dl', 4.008, decimals: 2, step: 0.1),
  ]),

  /// 1 Wood unit = 1 mmHg·min/l = 80 dyn·s/cm⁵ - the same factor 80 as in
  /// PatientData.svr / pvr (Skimming 1997).
  resistance('unit_resistance', [
    DisplayUnit('dyn\u00b7s/cm\u2075', 1),
    DisplayUnit('WU', 1 / 80, decimals: 1),
  ]);

  final String prefsKey;
  final List<DisplayUnit> units;
  const UnitKind(this.prefsKey, this.units);
}

/// Same persisted-singleton pattern as TransfusionSettings: loaded once in
/// main() before the first frame.
class UnitSettings extends ChangeNotifier {
  static final UnitSettings instance = UnitSettings._();
  UnitSettings._();

  final Map<UnitKind, DisplayUnit> _selected = {};

  DisplayUnit of(UnitKind kind) => _selected[kind] ?? kind.units.first;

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
