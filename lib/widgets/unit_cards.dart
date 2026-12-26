// Input and result cards for quantities with a selectable unit
// ============================================================
// Thin wrappers around InputCard and ResultCard: they take and return values
// in the BASE unit and convert only for display (models/unit_settings.dart).
// A screen using them needs [RebuildOnUnitChange], so that every field and
// result of the same quantity switches together.

import 'package:material_ui/material_ui.dart';

import '../models/calculation_steps.dart';
import '../models/ranges.dart';
import '../models/unit_settings.dart';
import 'common.dart';

/// Rebuilds the screen when a unit is switched.
mixin RebuildOnUnitChange<T extends StatefulWidget> on State<T> {
  void _onUnitChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitSettings.instance.addListener(_onUnitChanged);
  }

  @override
  void dispose() {
    UnitSettings.instance.removeListener(_onUnitChanged);
    super.dispose();
  }
}

List<String> _symbols(UnitKind kind) => [for (final u in kind.units) u.symbol];

/// "(900–1200 dyn·s/cm⁵)" or "(11.3–15.0 WU)": a reference range given in the
/// base unit, shown in the selected one.
String unitRangeHint(UnitKind kind, double min, double max) {
  final u = UnitSettings.instance.of(kind);
  String n(double v) => u.fromBase(v).toStringAsFixed(u.decimals ?? 0);
  return '(${n(min)}\u2013${n(max)} ${u.symbol})';
}

/// [r] in unit [u]. Rounded to the two decimals the field and the tooltip
/// show, so that a limit typed exactly as displayed is still inside.
Range _shown(Range r, DisplayUnit u) {
  double c(double v) => double.parse(u.fromBase(v).toStringAsFixed(2));
  return Range(c(r.min), c(r.max), u.symbol, noteKey: r.noteKey);
}

class UnitInputCard extends StatelessWidget {
  final UnitKind kind;
  final String label;

  /// Value, range, step and callback all in the base unit.
  final double? value;
  final Range range;
  final double step;
  final ValueChanged<double?> onChanged;

  const UnitInputCard({
    super.key,
    required this.kind,
    required this.label,
    required this.value,
    required this.range,
    required this.onChanged,
    this.step = 0.1,
  });

  @override
  Widget build(BuildContext context) {
    final u = UnitSettings.instance.of(kind);
    final v = value;
    return InputCard(
      label: label,
      unit: u.symbol,
      unitOptions: _symbols(kind),
      onUnitChanged: (s) => UnitSettings.instance.select(kind, s),
      value: v == null ? null : u.fromBase(v),
      range: _shown(range, u),
      step: u.step ?? step,
      onChanged: (shown) => onChanged(shown == null ? null : u.toBase(shown)),
    );
  }
}

class UnitResultCard extends StatelessWidget {
  final UnitKind kind;
  final String label;

  /// In the base unit.
  final double value;

  /// Decimals in the base unit; other units bring their own.
  final int decimals;
  final String? rangeHint;
  final List<String> missingInputs;

  /// Puts the switch on the card itself. Only needed where the quantity has
  /// no input field on the tab (SVR, PVR).
  final bool switchable;

  /// Working and sources, passed straight through. The steps always hold
  /// the base unit, which their formula text names.
  final List<CalcStep> steps;
  final List<SourceRef> stepSources;

  const UnitResultCard({
    super.key,
    required this.kind,
    required this.label,
    required this.value,
    this.decimals = 2,
    this.rangeHint,
    this.missingInputs = const [],
    this.switchable = false,
    this.steps = const [],
    this.stepSources = const [],
  });

  @override
  Widget build(BuildContext context) {
    final u = UnitSettings.instance.of(kind);
    return ResultCard(
      label: label,
      unit: u.symbol,
      unitOptions: switchable ? _symbols(kind) : null,
      onUnitChanged:
          switchable ? (s) => UnitSettings.instance.select(kind, s) : null,
      value: u.fromBase(value),
      decimals: u.decimals ?? decimals,
      rangeHint: rangeHint,
      missingInputs: missingInputs,
      steps: steps,
      stepSources: stepSources,
    );
  }
}
