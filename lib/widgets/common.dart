import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter/services.dart' show Clipboard, ClipboardData, TextInputFormatter;

import '../utils/decimal_input_formatter.dart';
import '../utils/external_link.dart';
import '../utils/line_breaks.dart';
import '../utils/step_clamp.dart';
import '../models/calculation_steps.dart' show CalcStep;
import '../models/example_case.dart';
import '../models/ranges.dart';
import '../i18n/app_strings.dart';
import '../theme/app_theme.dart';
import '../utils/pdf_export.dart';

// ── Theme-dependent color tokens ────────────────────────────────────────────
// Getters instead of const: read ThemeNotifier.instance.isDark live, so all
// existing call sites (color: kCardColor, color: kText, ...) become theme-aware
// without any syntax change - a rebuild is already triggered via the
// AnimatedBuilder in main.dart, which listens to ThemeNotifier.
//
// kGold deliberately stays a REAL constant: the accent color should stay
// identical in both themes (brand recognition).
const kGold = Color(0xFFFFA500);

Color get kCardColor => ThemeNotifier.instance.isDark ? const Color(0xFF1C1C1C) : const Color(0xFFFFFFFF);
Color get kBtnGrey   => ThemeNotifier.instance.isDark ? const Color(0xFF4A4A4A) : const Color(0xFFE2E2E2); // +/- button background
Color get kLetterbox => ThemeNotifier.instance.isDark ? const Color(0xFF1A1A1A) : const Color(0xFFE4E4E4); // side panels on wide screens

// Text/divider tokens: replace the previously directly-used Colors.white*
// values, which were only readable in the dark theme. The gradation (fully
// opaque -> highly transparent) is preserved, only the base color switches
// between white (dark) and black-anthracite (light).
Color get kText          => ThemeNotifier.instance.isDark ? Colors.white   : const Color(0xFF1A1A1A);
Color get kTextSecondary => ThemeNotifier.instance.isDark ? Colors.white70 : const Color(0xFF454545);
Color get kTextTertiary  => ThemeNotifier.instance.isDark ? Colors.white60 : const Color(0xFF5C5C5C);
Color get kTextMuted     => ThemeNotifier.instance.isDark ? Colors.white54 : const Color(0xFF6E6E6E);
Color get kTextFaint     => ThemeNotifier.instance.isDark ? Colors.white38 : const Color(0xFF8A8A8A);
Color get kTextGhost2    => ThemeNotifier.instance.isDark ? Colors.white30 : const Color(0xFF9E9E9E);
Color get kTextGhost     => ThemeNotifier.instance.isDark ? Colors.white24 : const Color(0xFFB0B0B0);
Color get kDivider       => ThemeNotifier.instance.isDark ? Colors.white12 : const Color(0xFFDDDDDD);
Color get kSurfaceWash   => ThemeNotifier.instance.isDark ? Colors.white10 : const Color(0xFFE7E7E7);
Color get kLink          => ThemeNotifier.instance.isDark ? const Color(0xFF60A0E0) : const Color(0xFF1D5C99); // DOI-Links

// Table chrome (header/row-stripe background), previously duplicated as
// magic hex values in almost every tab screen.
Color get kTableHeaderBg => ThemeNotifier.instance.isDark ? const Color(0xFF2A2A2A) : const Color(0xFFEDEDED);
Color get kRowStripeA    => ThemeNotifier.instance.isDark ? const Color(0xFF222222) : const Color(0xFFFAFAFA);
Color get kRowStripeB    => ThemeNotifier.instance.isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF0F0F0);

/// Formats a number for a text field: at most two decimals, trailing zeros
/// stripped ("70", not "70.00"). Existed three times in nearly identical
/// form (here, bsa_screen, o2_delivery_screen) - one behaviour, one place.
/// null yields an empty string so it can back an empty field directly.
String formatFieldNumber(double? v) {
  if (v == null) return '';
  final s = v.toStringAsFixed(2);
  return s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

/// Parses what was typed into a numeric field, or null for anything that
/// cannot be a measured value: empty, unparseable, NaN, Infinity, or beyond
/// ±1e6.
///
/// Infinity is the one that matters. `double.tryParse` accepts the literal
/// "Infinity", and - reachable with a bare number pad - so is a 400-digit
/// number: `double.tryParse('1' + '0' * 400)` is Infinity too, and
/// `DecimalTextInputFormatter` lets digits through by design. An Infinity
/// that reaches PatientData survives every guard that only checks for null,
/// and `toStringAsFixed` renders it as the word "Infinity" (DO₂) or "NaN"
/// (O₂-ER, from Infinity/Infinity).
///
/// Top-level, next to [formatFieldNumber], and for the same reason: this
/// was a private method on InputCard's State, so the two hand-built cards
/// on the O₂ and BSA tabs could not reach it and parsed with a bare
/// `double.tryParse`. One rule, one place.
double? safeParseFieldNumber(String s) {
  if (s.isEmpty) return null;
  final v = double.tryParse(s.replaceAll(',', '.'));
  if (v == null) return null;
  if (v.isNaN || v.isInfinite) return null;
  // Clinical values are always within ±1e6; anything beyond is certainly bogus.
  if (v.abs() > 1e6) return null;
  return v;
}

/// Everything a numeric text field needs so that nothing unparseable gets
/// past it. Shared by [InputCard] and the two hand-built cards, which used
/// to have neither.
const List<TextInputFormatter> kNumericFieldFormatters = [
  // NOT FilteringTextInputFormatter.allow with a regex anchored by ^…$ -
  // that clears the whole field on a mistyped character. Rationale and test
  // cases in utils/decimal_input_formatter.dart.
  DecimalTextInputFormatter(),
];

/// Characters a numeric field accepts. Ten is enough for every value in the
/// app and short enough that no entry can reach Infinity.
const int kNumericFieldMaxLength = 10;

/// Tooltip text shown next to an out-of-range value.
///
/// Shared by [InputCard] and by custom inputs that do their own range
/// checking (e.g. the CO/CI card on the O2 tab), so the wording stays
/// identical everywhere. Previously this lived inside InputCard with
/// hard-coded German strings, which meant the tooltip stayed German even
/// with the app set to English - it now goes through t().
String warnTooltipFor(Range r) {
  final base = '${t('plausibility_warning')}\n${t('plausibility_plausible')}: ${r.display}';
  final key = r.noteKey;
  return key == null ? base : '$base\n${t(key)}';
}

/// Small chip row that takes the place of the static unit label where the
/// user can switch the unit - right inside the card it belongs to. Shared by
/// [InputCard] and [ResultCard].
class UnitSwitcher extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  const UnitSwitcher({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
        // The cap keeps room for the label next to it: at a large text size
        // three units take a second line instead of overflowing the card. On
        // a 320 dp phone 190 left so little that "Gewünschter" was split.
        constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width < 350 ? 150 : 190),
        decoration: BoxDecoration(
          color: kSurfaceWash,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Wrap(alignment: WrapAlignment.end, children: [
          for (final opt in options) _chip(opt, opt == selected),
        ]),
      );

  Widget _chip(String opt, bool active) => Semantics(
        button: true,
        selected: active,
        label: opt,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => onChanged(opt),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: active ? kGold : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(opt, style: TextStyle(
              color: active ? Colors.black : kTextMuted,
              fontSize: 11.5,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
            )),
          ),
        ),
      );
}

class InputCard extends StatefulWidget {
  final String label;
  final String unit;
  final double? value;
  final ValueChanged<double?> onChanged;
  final double step;

  /// Optional plausible value range. If set and the value is outside this
  /// range, the field gets an orange border and a warning icon next to the
  /// label (gentle warning - the calculation still proceeds normally
  /// regardless).
  final Range? range;

  /// Optional inline unit switcher. When both are supplied, the static unit
  /// label in the card's top-right corner is replaced by a small tappable
  /// chip row (one chip per entry in [unitOptions]); [unit] then selects
  /// which chip is highlighted. Used e.g. for mmol/ml vs % concentration
  /// entry, where the switch belongs visually inside the field it governs
  /// rather than floating beside it.
  final List<String>? unitOptions;
  final ValueChanged<String>? onUnitChanged;

  const InputCard({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.onChanged,
    this.step = 0.1,
    this.range,
    this.unitOptions,
    this.onUnitChanged,
  });

  @override
  State<InputCard> createState() => _InputCardState();
}

class _InputCardState extends State<InputCard> {
  late TextEditingController _ctrl;

  /// Focus is the ONLY signal for "the user is editing this field".
  ///
  /// There used to be a separate `_editing` flag, set on the field's `onTap`.
  /// It was wrong in both directions. Too sticky: a tap on + or - triggers
  /// neither `onEditingComplete` nor `onTapOutside` — both buttons sit inside
  /// the same card, so the tap is not "outside" the field — and the flag
  /// stayed true, which made the sync below skip and froze the displayed
  /// number (the reported defect, v0.4.34). And too narrow: a field can gain
  /// focus without ever being tapped, via Tab on web or desktop, and then the
  /// flag stayed false while the user typed.
  ///
  /// Focus answers the question directly. It is true exactly when a cursor
  /// exists that could be moved by rewriting the text.
  late FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: formatFieldNumber(widget.value));
    _focus = FocusNode();
    // On losing focus, catch up on whatever the guard suppressed — whatever
    // caused it: tapping elsewhere, the keyboard closing, a tab switch.
    _focus.addListener(() {
      if (!_focus.hasFocus) _syncControllerFromValue();
    });
  }

  @override
  void didUpdateWidget(InputCard old) {
    super.didUpdateWidget(old);
    // A switched unit always rewrites the text, cursor or not: leaving "40"
    // in the field while the label changes from mmHg to kPa would turn it
    // into a different value.
    _syncControllerFromValue(force: old.unit != widget.unit);
  }

  /// Keeps the text field in sync with [InputCard.value].
  ///
  /// Skipped while the field has focus: while the user types, `onChanged`
  /// writes the parsed value upwards, the parent rebuilds, and writing the
  /// reformatted text back would move the cursor and swallow a half-finished
  /// entry. "82." parses as 82, so without the guard the trailing dot would
  /// vanish the moment it is typed.
  ///
  /// The steppers do not rely on this method — [_step] writes the text
  /// itself, so it works whether or not the field holds focus.
  void _syncControllerFromValue({bool force = false}) {
    if (_focus.hasFocus && !force) return;
    final newText = formatFieldNumber(widget.value);
    if (_ctrl.text == newText) return;
    _ctrl.text = newText;
    _ctrl.selection = TextSelection.collapsed(offset: newText.length);
  }

  @override
  void dispose() { _focus.dispose(); _ctrl.dispose(); super.dispose(); }

  /// Thin wrapper - the logic lives in utils/step_clamp.dart so it can be
  /// unit tested (audit R-3); the reasoning is documented there.
  double _clampStep(double v) =>
      clampStep(v, widget.range, fromEmpty: widget.value == null);

  /// A stepper writes the new text immediately rather than waiting for the
  /// parent to rebuild. Waiting works in the common case, but only as long as
  /// every screen calls setState in its onChanged, and as long as the field
  /// does not hold focus — two assumptions this widget should not depend on.
  /// Writing directly makes the button work in every case.
  void _step(double delta) {
    final v = double.parse(((widget.value ?? 0) + delta).toStringAsFixed(4));
    final clamped = _clampStep(v);
    final text = formatFieldNumber(clamped);
    _ctrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged(clamped);
  }

  void _increment() => _step(widget.step);

  void _decrement() => _step(-widget.step);

  @override
  Widget build(BuildContext context) {
    // Check whether the current value is within the plausible range.
    // null (no value entered) counts as "OK" - no warning shown.
    final bool outOfRange =
        widget.range != null && !widget.range!.contains(widget.value);

    // Orange accent color for the warning state, otherwise the standard dark card.
    const warnColor = Color(0xFFFFA726); // material orange 400

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(8),
        // Warning border: only when outOfRange. Otherwise a transparent
        // border, so the layout doesn't shift between "ok" and "warn".
        border: Border.all(
          color: outOfRange ? warnColor : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Label + optional warning icon on the left, unit (or unit
          // switcher) on the right. The label side is Expanded and its Text
          // is Flexible so a long label wraps onto a second line instead of
          // pushing the unit/switcher out of the visible area - that used
          // to cut off both the "%"/"mmol/ml" switch and long field titles.
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Flexible(
                  child: Text(tidyBreaks(widget.label), style: TextStyle(color: kText, fontSize: 14)),
                ),
                if (outOfRange) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: warnTooltipFor(widget.range!),
                    triggerMode: TooltipTriggerMode.tap,
                    showDuration: const Duration(seconds: 4),
                    child: Semantics(
                      label: '${t('a11y_warning')}: ${warnTooltipFor(widget.range!)}',
                      excludeSemantics: true,
                      child: const Icon(Icons.warning_amber_rounded,
                          color: warnColor, size: 16),
                    ),
                  ),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            if (widget.unitOptions != null && widget.onUnitChanged != null)
              UnitSwitcher(
                options: widget.unitOptions!,
                selected: widget.unit,
                onChanged: widget.onUnitChanged!,
              )
            else
              Text(widget.unit,  style:  TextStyle(color: kTextSecondary, fontSize: 13)),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            _btn(Icons.remove, _decrement, '${t('a11y_decrease')}: ${widget.label}'),
            Expanded(
              child: TextField(
                controller: _ctrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: outOfRange ? warnColor : kTextSecondary,
                  fontSize: 22,
                ),
                // Input validation: length and character set, see
                // safeParseFieldNumber above.
                maxLength: kNumericFieldMaxLength,
                inputFormatters: kNumericFieldFormatters,
                decoration: InputDecoration(
                  counterText: '', // hide the "x/10" counter
                  border: InputBorder.none,
                  hintText: t('enter_value'),
                  hintStyle:  TextStyle(color: kTextGhost2, fontSize: 18),
                ),
                focusNode: _focus,
                onChanged: (s) => widget.onChanged(safeParseFieldNumber(s)),
                onEditingComplete: () => FocusScope.of(context).unfocus(),
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
              ),
            ),
            _btn(Icons.add, _increment, '${t('a11y_increase')}: ${widget.label}'),
          ]),
        ]),
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap, String semanticLabel) => Semantics(
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration:  BoxDecoration(color: kBtnGrey, shape: BoxShape.circle),
        child: Icon(icon, color: kText, size: 20),
      ),
    ),
  );
}

class ResultCard extends StatelessWidget {
  final String label;
  final String unit;
  final double value;
  final String? rangeHint;
  final int decimals;

  /// List of missing inputs (already translated). If non-empty: instead of
  /// a numeric value, "—" is shown, with a note below listing which inputs
  /// are still outstanding. Prevents formulas left blank from being
  /// misread as "0.00".
  final List<String> missingInputs;

  /// Clinical warning threshold (not a plausibility check like
  /// InputCard/Range — this is about the clinical relevance of an
  /// otherwise plausible result, e.g. DO₂i < 272 ml/min/m² as the
  /// Goal-Directed-Perfusion threshold for increased AKI risk). If set and
  /// value < warnBelow: orange border + warning icon, same look as the
  /// plausibility warning border on input fields.
  final double? warnBelow;

  /// Tooltip text shown when below [warnBelow]. Required as soon as
  /// [warnBelow] is set, so the warning is clinically justified.
  final String? warnMessage;

  /// Preformatted value shown instead of [value] with [decimals] — for a
  /// result that is a range rather than one number (the suggested ECMO flow
  /// on the pediatric tab). [value] still drives [warnBelow]. Ignored while
  /// [missingInputs] is non-empty, so "—" wins as before.
  final String? valueText;

  /// Unit switch in place of the unit label, as on [InputCard].
  final List<String>? unitOptions;
  final ValueChanged<String>? onUnitChanged;

  /// How the result comes about, shown below it (v0.4.54). The formulas are
  /// always there, the entered numbers as soon as they are complete.
  final List<CalcStep> steps;

  /// Where a formula or one of its constants comes from. Left empty for plain
  /// arithmetic, and where no source has been confirmed.
  final List<SourceRef> stepSources;

  const ResultCard({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    this.rangeHint,
    this.decimals = 2,
    this.missingInputs = const [],
    this.warnBelow,
    this.warnMessage,
    this.valueText,
    this.unitOptions,
    this.onUnitChanged,
    this.steps = const [],
    this.stepSources = const [],
  });

  @override
  Widget build(BuildContext context) {
    final hasMissing = missingInputs.isNotEmpty;
    // Orange accent color for the warning state - same tone as InputCard's
    // plausibility warning border, so "attention" looks consistent across
    // the whole screen, even though the meaning here is different.
    const warnColor = Color(0xFFFFA726);
    final belowThreshold = warnBelow != null && !hasMissing && value < warnBelow!;

    final valueColumn = Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      if (unitOptions != null && onUnitChanged != null)
        UnitSwitcher(options: unitOptions!, selected: unit, onChanged: onUnitChanged!)
      else
        Text(unit,  style: TextStyle(color: hasMissing ? kTextGhost : kTextSecondary, fontSize: 12)),
      // Stays on one line (v0.4.52): a range that is wider than its share
      // shrinks instead of wrapping as "0.60 –" / "1.00".
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          hasMissing ? '—' : (valueText ?? value.toStringAsFixed(decimals)),
          maxLines: 1,
          style: TextStyle(
            color: hasMissing ? kTextFaint : (belowThreshold ? warnColor : kGold),
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ]);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(8),
        // Warning border: only when below the threshold. Otherwise a
        // transparent border, so the layout doesn't shift.
        border: Border.all(
          color: belowThreshold ? warnColor : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(tidyBreaks(label), style:  TextStyle(color: kText, fontSize: 14))),
                  if (belowThreshold) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: warnMessage ?? t('result_below_threshold'),
                      triggerMode: TooltipTriggerMode.tap,
                      showDuration: const Duration(seconds: 4),
                      child: Semantics(
                        label: '${t('a11y_warning')}: ${warnMessage ?? t('result_below_threshold')}',
                        excludeSemantics: true,
                        child: const Icon(Icons.warning_amber_rounded,
                            color: warnColor, size: 16),
                      ),
                    ),
                  ],
                ]),
                if (rangeHint != null && !hasMissing)
                  Text(tidyBreaks(rangeHint!), style:  TextStyle(color: kTextMuted, fontSize: 11)),
                if (hasMissing) ...[
                  const SizedBox(height: 2),
                  Text(
                    tidyBreaks('${t('missing_inputs_hint')}${missingInputs.join(', ')}'),
                    style:  TextStyle(color: kTextFaint, fontSize: 11, fontStyle: FontStyle.italic),
                  ),
                ],
              ])),
              const SizedBox(width: 12),
              // A preformatted value (a range) gets a share of the width; at
              // text size ×2 "0.60 – 1.00" is wider than a phone can give it
              // next to the label. A plain number keeps its natural width.
              if (valueText != null && !hasMissing)
                Flexible(child: valueColumn)
              else
                valueColumn,
            ],
          ),
          if (steps.isNotEmpty)
            _CalcSteps(steps: steps, sources: stepSources),
        ]),
      ),
    );
  }
}

/// The working below a result: formula, the same with the entered numbers,
/// source. Not a card of its own, so that it reads as part of the result.
class _CalcSteps extends StatelessWidget {
  final List<CalcStep> steps;
  final List<SourceRef> sources;

  const _CalcSteps({required this.steps, required this.sources});

  @override
  Widget build(BuildContext context) {
    final formulaStyle = TextStyle(color: kTextMuted, fontSize: 12, height: 1.35);
    final workedStyle = TextStyle(color: kTextSecondary, fontSize: 13, height: 1.35);
    final smallStyle = TextStyle(color: kTextMuted, fontSize: 11, height: 1.35);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 8),
      Divider(height: 1, thickness: 1, color: kDivider),
      const SizedBox(height: 7),
      Text(t('calc_title'),
          style: TextStyle(color: kTextMuted, fontSize: 11, fontWeight: FontWeight.w600)),
      for (final (i, step) in steps.indexed) ...[
        const SizedBox(height: 3),
        Text(tidyBreaks('${steps.length > 1 ? '${i + 1}.\u00a0' : ''}${step.formula}'),
            style: formulaStyle),
        if (step.worked != null) Text(tidyBreaks(step.worked!), style: workedStyle),
      ],
      if (sources.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
            tidyBreaks('${t(sources.length > 1 ? 'sources' : 'source')}: '
                '${sources.map((s) => s.shortLabel).join(', ')}'),
            style: smallStyle),
      ],
    ]);
  }
}

/// Title of a dialog. Long German words ("Haftungsausschluss") shrink on a
/// small phone instead of losing their last letters to a second line.
class DialogTitle extends StatelessWidget {
  final String text;
  final double fontSize;
  const DialogTitle(this.text, {super.key, this.fontSize = 18});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text,
            style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: fontSize)),
      );
}

/// Distance of the text dialogs from the screen edge. The default of 40 on
/// both sides leaves a 360 dp phone 232 dp for the text, too little for long
/// words, addresses and DOIs.
const kDialogInset = EdgeInsets.symmetric(horizontal: 20, vertical: 24);

/// The privacy policy. On the web the page next to the app: it is in the
/// offline cache, and the offline package brings its own copy.
Uri get privacyPolicyUri => kIsWeb
    ? Uri.base.resolve('privacy.html')
    : Uri.https('perfusioncalc.de', '/privacy.html');

/// Who is behind the app, for the same reasons next to it on the web.
Uri get imprintUri => kIsWeb
    ? Uri.base.resolve('impressum.html')
    : Uri.https('perfusioncalc.de', '/impressum.html');

final Uri githubPrivacyUri = Uri.https('docs.github.com',
    '/site-policy/privacy-policies/github-privacy-statement');

/// Opens [uri] outside the app. If nothing on the device can open it (no mail
/// program, say), the address goes to the clipboard instead, so the tap is
/// never without effect. A [dialog] closes first in that case: the SnackBar
/// would otherwise sit behind its barrier.
Future<void> openLinkOrCopy(BuildContext context, Uri uri, {BuildContext? dialog}) async {
  if (await openExternalLink(uri)) return;
  final address = uri.scheme == 'mailto' ? uri.path : uri.toString();
  await Clipboard.setData(ClipboardData(text: address));
  if (dialog != null && dialog.mounted) Navigator.pop(dialog);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('${t('link_open_failed')}: $address'), duration: const Duration(seconds: 6)),
  );
}

class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
    child: Text(tidyBreaks(title),
        style:  TextStyle(color: kTextMuted, fontSize: 13, fontWeight: FontWeight.w600)),
  );
}

// ── Browser-safe image loading ───────────────────────────────────────────────
//
// Problem: Flutter Web renders ALL images via CanvasKit (WebGL) by default.
// This also applies to Image.network - the bytes are loaded via fetch() and
// drawn in CanvasKit, NOT as a native <img> element. In browsers with strict
// defaults (privacy browsers, Firefox with fingerprinting protection, some
// Chromium forks), either the WASM image decoding or the CanvasKit pixel
// reading fails. Effect: the image doesn't appear, or shows as an empty
// white area (especially for SVGs).
//
// Solution: Flutter 3.27+ offers the `webHtmlElementStrategy` parameter on
// Image.network. When set to 'prefer', Flutter renders the image as a
// native <img> tag in the DOM via HtmlElementView. The browser then loads
// and renders it itself - independent of CanvasKit, independent of the
// renderer. Also works with SVGs, because browsers natively support SVGs
// inside <img>.
//
// Trade-offs (acceptable for our use case per the Flutter docs):
//   - Suboptimal performance (irrelevant for a handful of static images)
//   - No Image.toByteData / OffsetLayer.toImage (we don't use these)
//   - Some color/blend effects don't work (we don't use these)
//
// Prerequisite: the asset lives under assets/<filename> in pubspec.yaml.
// Flutter packages it in the web build under assets/assets/<filename>,
// which - thanks to <base href="/<app>/"> - is addressable as a relative
// path 'assets/assets/<filename>'.

class BrowserSafeImage extends StatelessWidget {
  final String assetPath;        // as declared in pubspec, e.g. 'assets/heart_anterior.jpg'
  final BoxFit fit;
  final double? width;
  final double? height;

  const BrowserSafeImage({
    super.key,
    required this.assetPath,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    // Everything below this line only makes sense on web. On Android/iOS
    // 'assets/<path>' is a relative URL with no scheme, and the release
    // build has no INTERNET permission at all - so Image.network was
    // guaranteed to fail and fall through errorBuilder to Image.asset.
    // Every anatomy image was loaded twice, with an exception logged in
    // between.
    if (!kIsWeb) {
      return Image.asset(assetPath, fit: fit, width: width, height: height);
    }
    // Flutter packages assets in the web build under assets/assets/<file>.
    // A relative path respects the page's <base href>.
    final url = 'assets/$assetPath';
    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      // CRITICAL: forces Flutter to use a native <img> tag in the DOM
      // instead of drawing the image via CanvasKit. Bytes are loaded by the
      // browser, not by Flutter. Fixes:
      //   - images invisible in privacy browsers
      //   - SVG appearing as a white area
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      // Loading indicator while the image loads
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          padding: const EdgeInsets.all(40),
          alignment: Alignment.center,
          child: CircularProgressIndicator(
            value: progress.expectedTotalBytes != null
                ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                : null,
            color: kGold,
            strokeWidth: 2,
          ),
        );
      },
      // Fallback on error: try Image.asset (e.g. for the mobile build,
      // where there is no HTTP asset hosting).
      errorBuilder: (context, error, stack) {
        return Image.asset(
          assetPath,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (c, e, s) => Container(
            padding: const EdgeInsets.all(20),
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
               Icon(Icons.broken_image, color: kTextGhost, size: 48),
              const SizedBox(height: 8),
              Text('Image unavailable: $assetPath',
                  textAlign: TextAlign.center,
                  style:  TextStyle(color: kTextFaint, fontSize: 11)),
            ]),
          ),
        );
      },
    );
  }
}

// ── PDF Export button ─────────────────────────────────────────────────────────
//
// Reusable button at the end of a tab for exporting the current
// inputs/results as a PDF. On web, it triggers the browser download; on
// mobile you would use path_provider + share_plus (not implemented).
//
// The tab passes in a function that assembles the sections on demand -
// this way the most current values are always exported, not a snapshot
// from when the tab was built.
//
// Example:
//   PdfExportButton(
//     filename: 'bsa',
//     tabTitleKey: 'tab_bsa',
//     buildSections: () => [
//       PdfSection(title: t('pdf_inputs'), rows: [...]),
//       PdfSection(title: t('pdf_results'), rows: [...]),
//     ],
//   )

class PdfExportButton extends StatelessWidget {
  /// Filename stem, e.g. 'bsa' -> "perfusioncalc_bsa_20260425_1630.pdf"
  final String filename;

  /// i18n key for the tab title in the PDF header (e.g. 'tab_bsa').
  final String tabTitleKey;

  /// Callback for the current sections - only called on click, so the
  /// most recent values are always captured.
  final List<PdfSection> Function() buildSections;

  // ignore: prefer_const_constructors_in_immutables
  PdfExportButton({
    super.key,
    required this.filename,
    required this.tabTitleKey,
    required this.buildSections,
  });

  Future<void> _onPressed(BuildContext context) async {
    try {
      await exportTabAsPdf(
        // Marked while the tab holds the example patient.
        tabTitle: ExampleCase.instance.reportTitle(tabTitleKey),
        filename: filename,
        sections: buildSections(),
      );
    } catch (e, stack) {
      // Log the error to the browser console so we can see the exact
      // reason if there are problems (instead of failing silently).
      debugPrint('[PdfExportButton] export failed: $e');
      debugPrint('$stack');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${t('pdf_export_failed')}: $e'),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _onPressed(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 14),
        width: double.infinity,
        decoration: BoxDecoration(color: kCardColor, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          // Flexible (v0.4.40): at the largest system text sizes the label
          // is wider than a phone and the Row overflowed; now it wraps.
          Flexible(
            child: Text(t('pdf_export_button'),
                textAlign: TextAlign.center,
                style:  TextStyle(color: kText, fontSize: 15)),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.picture_as_pdf, color: kGold, size: 20),
        ]),
      ),
    );
  }
}

// ── Source button + dialog ────────────────────────────────────────────────────
class SourceButton extends StatelessWidget {
  final List<SourceRef> refs;

  // Not const, because build() calls the global t() helper, which changes
  // on a language switch. With const, Flutter would cache the widget and
  // miss the language switch.
  // ignore: prefer_const_constructors_in_immutables
  SourceButton({super.key, required this.refs});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _show(context),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 14),
        width: double.infinity,
        decoration: BoxDecoration(color: kCardColor, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(t('source'), style:  TextStyle(color: kText, fontSize: 15)),
          const SizedBox(width: 8),
          const Icon(Icons.info_outline, color: Colors.redAccent, size: 20),
        ]),
      ),
    );
  }

  void _show(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: kDialogInset,
        title: DialogTitle(t('sources'), fontSize: 17),
        // One SelectionArea around the whole list, and plain Text inside it
        // (v0.4.41). Only Text takes part in a SelectionArea; a selection can
        // then run across lines and references, and a long press brings up
        // the copy menu. See _refTile for why SelectableText is gone.
        // References are separated by a blank line when copied.
        // The joining container sits inside the scroll view: a Scrollable
        // brings its own selection container, which would otherwise be the
        // only child of ours and glue the references together again.
        content: SelectionArea(
          child: SingleChildScrollView(
            child: JoinedSelection(
              separator: '\n\n',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: refs.map((r) => _refTile(r)).toList(),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('close'), style: const TextStyle(color: kGold, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// One reference in the source dialog.
  ///
  /// Plain Text widgets under the one SelectionArea in [_show] (v0.4.41).
  /// Until v0.4.40 every line was a SelectableText inside that area. That
  /// looked selectable but was broken in two ways:
  ///
  /// * A SelectableText does not take part in a SelectionArea — it is a
  ///   read-only text field with its own selection. A drag stopped at the
  ///   end of its line, so a citation could not be copied in one piece.
  /// * Its copy menu is that of a text field. In the browser Flutter leaves
  ///   a text field's menu to the browser, which on a phone never shows it
  ///   for text drawn by Flutter: text could be marked, but a long press
  ///   brought up nothing. On Android the two selection mechanisms competed
  ///   for the same long press.
  ///
  /// With Text, the SelectionArea alone handles selection: long press marks
  /// a word and opens the menu (Copy, Select all), the handles extend the
  /// selection across lines and references, and on a phone browser Flutter
  /// draws its own menu. "Cut" is not offered — the text is not editable.
  ///
  /// The lines of a reference are copied one per line (JoinedSelection);
  /// without it a SelectionArea glues separate Texts together, and the
  /// clipboard held "Despopoulos A.Taschenatlas Physiologie".
  ///
  /// The bracketed number is excluded from selection on purpose: "[35]" is a
  /// label for this dialog, not part of the citation, and including it in a
  /// selection would only have to be deleted again.
  Widget _refTile(SourceRef r) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SelectionContainer.disabled(
          child: Container(
            margin: const EdgeInsets.only(top: 2, right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('[${r.num}]',
                style: const TextStyle(color: kGold, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ),
        Expanded(
          child: JoinedSelection(
            separator: '\n',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tidyBreaks(r.authors),
                  style:  TextStyle(color: kText, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(tidyBreaks(r.title),
                  style:  TextStyle(color: kTextSecondary, fontSize: 12, fontStyle: FontStyle.italic)),
              const SizedBox(height: 2),
              Text(tidyBreaks(r.journal),
                  style:  TextStyle(color: kTextMuted, fontSize: 11)),
              if (r.doi.isNotEmpty)
                Text(tidyBreaks(r.doi), style: TextStyle(color: kLink, fontSize: 11)),
              if (r.noteKey != null)
                Text(tidyBreaks(t(r.noteKey!)),
                    style: TextStyle(color: kTextMuted, fontSize: 11)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Selection container that puts [separator] between the texts of its
/// children when the selection is copied.
///
/// A SelectionArea concatenates the selected text of neighbouring Text
/// widgets with nothing in between. For the source dialog that turned
/// "Despopoulos A." + "Taschenatlas Physiologie" into one word on the
/// clipboard. Children that are containers themselves count as one entry,
/// so nesting gives two levels: lines within a reference, references
/// within the list. Also used by the info dialog (main.dart).
class JoinedSelection extends StatefulWidget {
  final String separator;
  final Widget child;
  const JoinedSelection({super.key, required this.separator, required this.child});

  @override
  State<JoinedSelection> createState() => _JoinedSelectionState();
}

class _JoinedSelectionState extends State<JoinedSelection> {
  late final _JoiningDelegate _delegate = _JoiningDelegate(widget.separator);

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegate, child: widget.child);
}

class _JoiningDelegate extends StaticSelectionContainerDelegate {
  _JoiningDelegate(this.separator);
  final String separator;

  @override
  SelectedContent? getSelectedContent() {
    final parts = <String>[
      for (final s in selectables)
        if (s.getSelectedContent() case final SelectedContent c)
          if (c.plainText.isNotEmpty) c.plainText,
    ];
    return parts.isEmpty
        ? null
        : SelectedContent(plainText: withoutTidyBreaks(parts.join(separator)));
  }
}

class SourceRef {
  final int num;
  final String authors;
  final String title;
  final String journal;

  /// Identifier only — DOI, PMID or URL. No prose.
  final String doi;

  /// i18n key of a one-line explanatory note ("what this source contributes").
  ///
  /// A key, not a finished string: these notes used to be German literals
  /// inside the `doi` field, so an English user saw a German sentence in the
  /// source dialog regardless of the selected language. The identifier and
  /// the explanation are now separate fields — the first is language
  /// independent, the second is not.
  final String? noteKey;

  /// "Davies 2007 [25]", for a line on a result card. Put together from the
  /// entry itself, so it cannot name another paper than the source dialog.
  String get shortLabel {
    final words = authors.split(' ');
    // A leading initial belongs to the name behind it ("B. Braun Melsungen
    // AG"), a trailing one does not ("Davies MJ, Walters JH, ...").
    final name = RegExp(r'^[A-Z]\.$').hasMatch(words.first) && words.length > 1
        ? '${words[0]}\u00a0${words[1]}'
        : words.first;
    final year = RegExp(r'\b(?:19|20)\d\d\b').firstMatch(journal)?.group(0);
    return '$name${year == null ? '' : '\u00a0$year'}\u00a0[$num]';
  }

  const SourceRef({
    required this.num,
    required this.authors,
    required this.title,
    required this.journal,
    this.doi = '',
    this.noteKey,
  });
}

// ── Pre-defined reference sets ────────────────────────────────────────────────
class AppSources {
  static const dubois = SourceRef(
    num: 1,
    authors: 'Du Bois D, Du Bois EF.',
    title: 'A formula to estimate the approximate surface area if height and weight be known.',
    journal: 'Archives of Internal Medicine. 1916;17(6):863–871.',
    doi: 'PMID: 2520314',
  );

  static const eactsKunst2024 = SourceRef(
    num: 2,
    authors: 'Wahba A, Kunst G, De Somer F, et al; EACTS, EACTAIC, EBCP Guidelines Committees.',
    title: '2024 EACTS/EACTAIC/EBCP Guidelines on cardiopulmonary bypass in adult cardiac surgery.',
    journal: 'British Journal of Anaesthesia. 2025;134(4):917–1008.',
    doi: 'doi: 10.1016/j.bja.2025.01.015  \u00b7  PMID: 39955230',
    noteKey: 'src_note_eacts_kunst_2024',
  );

  static const silbernagl = SourceRef(
    num: 3,
    authors: 'Silbernagl S, Despopoulos A.',
    title: 'Taschenatlas Physiologie. 9. Auflage.',
    journal: 'Stuttgart: Thieme; 2019. ISBN: 978-3-13-576909-8',
    noteKey: 'src_note_silbernagl',
  );

  static const nadler = SourceRef(
    num: 4,
    authors: 'Nadler SB, Hidalgo JH, Bloch T.',
    title: 'Prediction of blood volume in normal human adults.',
    journal: 'Surgery. 1962;51(2):224–232.',
    doi: 'PMID: 21936146',
    noteKey: 'src_note_nadler',
  );

  static const ranucci2005 = SourceRef(
    num: 5,
    authors: 'Ranucci M, Romitti F, Isgro G, et al.',
    title: 'Oxygen delivery during cardiopulmonary bypass and acute renal failure after coronary operations.',
    journal: 'Annals of Thoracic Surgery. 2005;80(6):2213–2220.',
    doi: 'doi: 10.1016/j.athoracsur.2005.05.069 · PMID: 16305874',
  );

  static const deSomer = SourceRef(
    num: 6,
    authors: 'de Somer F, Mulholland JW, Bryan MR, Aloisio T, Van Nooten GJ, Ranucci M.',
    title: 'O2 delivery and CO2 production during cardiopulmonary bypass as determinants of acute kidney injury: time for a goal-directed perfusion management?',
    journal: 'Critical Care. 2011;15(4):R192.',
    doi: 'doi: 10.1186/cc10349 · PMID: 21831302',
  );

  static const newland2017 = SourceRef(
    num: 7,
    authors: 'Newland RF, Baker RA.',
    title: 'Low oxygen delivery as a predictor of acute kidney injury during cardiopulmonary bypass.',
    journal: 'Journal of ExtraCorporeal Technology. 2017;49(4):224–230.',
    doi: 'doi: 10.1051/ject/201749224  \u00b7  PMID: 29302112',
  );

  static const newland2019 = SourceRef(
    num: 8,
    authors: 'Newland RF, Baker RA, Woodman RJ, Barnes MB, Willcox TW; Australian and New Zealand Collaborative Perfusion Registry.',
    title: 'Predictive Capacity of Oxygen Delivery During Cardiopulmonary Bypass on Acute Kidney Injury.',
    journal: 'Annals of Thoracic Surgery. 2019;108(6):1807–1814.',
    doi: 'doi: 10.1016/j.athoracsur.2019.04.115',
    noteKey: 'src_note_newland_2019',
  );

  static const ranucci2018 = SourceRef(
    num: 9,
    authors: 'Ranucci M, Johnson I, Willcox T, et al.',
    title: 'Goal-directed perfusion to reduce acute kidney injury: a randomized trial.',
    journal: 'Journal of Thoracic and Cardiovascular Surgery. 2018;156(5):1918–1927.',
    doi: 'doi: 10.1016/j.jtcvs.2018.04.045',
    noteKey: 'src_note_ranucci_2018',
  );

  static const gao2023 = SourceRef(
    num: 10,
    authors: 'Gao P, Liu J, Zhang P, Bai L, Jin Y, Li Y.',
    title: 'Goal-directed perfusion for reducing acute kidney injury in cardiac surgery: a systematic review and meta-analysis.',
    journal: 'Perfusion. 2023;38(3):591–599.',
    doi: 'doi: 10.1177/02676591211073783',
    noteKey: 'src_note_gao_2023',
  );

  static const huefner = SourceRef(
    num: 11,
    authors: 'Hüfner G.',
    title: 'Neue Versuche zur Bestimmung der Sauerstoffcapacität des Blutfarbstoffs (Hüfner-Konstante 1.34 ml O₂/g Hb).',
    journal: 'Arch Anat Physiol (Physiol Abt). 1894:130–176.',
    noteKey: 'src_note_huefner',
  );

  static const dijkhuizen1977 = SourceRef(
    num: 12,
    authors: 'Dijkhuizen P, Buursma A, Fongers TM, Gerding AM, Oeseburg B, Zijlstra WG.',
    title: 'The oxygen binding capacity of human haemoglobin.',
    journal: 'Pflügers Archiv. 1977;369(3):223–231.',
    doi: 'doi: 10.1007/BF00582188',
    noteKey: 'src_note_dijkhuizen_1977',
  );

  static const barrettBoyes = SourceRef(
    num: 13,
    authors: 'Barratt-Boyes BG, Wood EH.',
    title: 'Cardiac output and related measurements and pressure values in the right heart and associated vessels, together with an analysis of the hemodynamic response to the inhalation of high oxygen mixtures in healthy subjects.',
    journal: 'Journal of Laboratory and Clinical Medicine. 1958;51(1):72–90.',
    doi: 'PMID: 13514210',
    noteKey: 'src_note_barrett_boyes',
  );

  static const skimming = SourceRef(
    num: 14,
    authors: 'Skimming JW, Cassin S, Nichols WW.',
    title: 'Calculating vascular resistances.',
    journal: 'Clinical Cardiology. 1997;20(9):805–808.',
    doi: 'doi: 10.1002/clc.4960200918 · PMID: 9294674',
  );

  static const mellemgaardAstrup1960 = SourceRef(
    num: 15,
    authors: 'Mellemgaard K, Astrup P.',
    title: 'The quantitative determination of surplus amounts of acid or base in the human body.',
    journal: 'Scandinavian Journal of Clinical and Laboratory Investigation. 1960;12(2):187–199.',
    doi: 'doi: 10.3109/00365516009062421',
    noteKey: 'src_note_mellemgaard_astrup_1960',
  );

  static const nahas1959 = SourceRef(
    num: 16,
    authors: 'Nahas GG.',
    title: 'Use of an organic carbon dioxide buffer in vivo.',
    journal: 'Science. 1959;129(3351):782–783.',
    doi: 'doi: 10.1126/science.129.3351.782  \u00b7  PMID: 13635015',
    noteKey: 'src_note_nahas_1959',
  );

  static const adrogueMadias2000 = SourceRef(
    num: 17,
    authors: 'Adrogué HJ, Madias NE.',
    title: 'Hyponatremia.',
    journal: 'New England Journal of Medicine. 2000;342(21):1581–1589.',
    doi: 'doi: 10.1056/NEJM200005253422107',
    noteKey: 'src_note_adrogue_madias_2000',
  );

  // ── Severinghaus – BGA temperature correction ─────────────────────────────
  static const severinghaus1979 = SourceRef(
    num: 18,
    authors: 'Severinghaus JW.',
    title: 'Simple, accurate equations for human blood O₂ dissociation computations.',
    journal: 'Journal of Applied Physiology. 1979;46(3):599–602.',
    doi: 'doi: 10.1152/jappl.1979.46.3.599',
    noteKey: 'src_note_severinghaus_1979',
  );

  static const bradleySeveringhaus1956 = SourceRef(
    num: 19,
    authors: 'Bradley AF, Severinghaus JW, Stupfel M.',
    title: 'Effect of temperature on PCO₂ and PO₂ of blood in vitro.',
    journal: 'Journal of Applied Physiology. 1956;9(2):201–204.',
    doi: 'doi: 10.1152/jappl.1956.9.2.201  ·  PMID: 13376428',
    noteKey: 'src_note_bradley_severinghaus_1956',
  );

  static const severinghaus1966 = SourceRef(
    num: 20,
    authors: 'Severinghaus JW.',
    title: 'Blood gas calculator.',
    journal: 'Journal of Applied Physiology. 1966;21(3):1108–1116.',
    doi: 'doi: 10.1152/jappl.1966.21.3.1108',
    noteKey: 'src_note_severinghaus_1966',
  );

  static const ashwood1983 = SourceRef(
    num: 21,
    authors: 'Ashwood ER, Kost G, Kenny M.',
    title: 'Temperature correction of blood-gas and pH measurements.',
    journal: 'Clinical Chemistry. 1983;29(11):1877–1885.',
    doi: 'PMID: 6354511',
    noteKey: 'src_note_ashwood_1983',
  );

  static const gocol2021 = SourceRef(
    num: 22,
    authors: 'Gocoł R, Hudziak D, Bis J, Mendrala K, Morkisz Ł, Podsiadło P, Kosiński S, Piątek J, Darocha T.',
    title: 'The Role of Deep Hypothermia in Cardiac Surgery.',
    journal: 'International Journal of Environmental Research and Public Health. 2021;18(13):7061.',
    doi: 'doi: 10.3390/ijerph18137061',
    noteKey: 'src_note_gocol_2021',
  );

  static const linderkamp1977 = SourceRef(
    num: 23,
    authors: 'Linderkamp O, Versmold HT, Riegel KP, Betke K.',
    title: 'Estimation and prediction of blood volume in infants and children.',
    journal: 'European Journal of Pediatrics. 1977;125(4):227–234.',
    doi: 'doi: 10.1007/BF00493567  ·  PMID: 891567',
    noteKey: 'src_note_linderkamp_1977',
  );

  static const howie = SourceRef(
    num: 24,
    authors: 'Howie SR.',
    title: 'Blood sample volumes in child health research: review of safe limits.',
    journal: 'Bulletin of the World Health Organization. 2011;89(1):46–53.',
    doi: 'doi: 10.2471/BLT.10.080010 · PMID: 21346890',
  );

  static const davies = SourceRef(
    num: 25,
    authors: 'Davies P, Robertson S, Hegde S, Greenwood R, Massey E, Davis P.',
    title: 'Calculating the required transfusion volume in children.',
    journal: 'Transfusion. 2007;47(2):212–216.',
    doi: 'doi: 10.1111/j.1537-2995.2007.01091.x · PMID: 17302766',
  );

  static const ramakrishnan2023 = SourceRef(
    num: 26,
    authors: 'Ramakrishnan K, Kumar TKS, Boston US, Allen J, Knott-Craig CJ.',
    title: 'Cardiopulmonary bypass in neonates and infants: advantages of high flow high hematocrit bypass strategy — clinical practice review.',
    journal: 'Translational Pediatrics. 2023;12(7):1431–1438.',
    doi: 'doi: 10.21037/tp-23-94  \u00b7  PMID: 37575895',
    noteKey: 'src_note_ramakrishnan_2023',
  );

  static const oldeen2020 = SourceRef(
    num: 27,
    authors: 'Oldeen ME, Angona RE, Hodge A, Klein T.',
    title: 'American Society of ExtraCorporeal Technology: Development of Standards and Guidelines for Pediatric and Congenital Perfusion Practice (2019).',
    journal: 'Journal of ExtraCorporeal Technology. 2020;52(4):319–326.',
    doi: 'doi: 10.1051/ject/202052319',
    noteKey: 'src_note_oldeen_2020',
  );

  static const finck = SourceRef(
    num: 28,
    authors: 'Finck C, et al.',
    title: 'Extracorporeal Life Support.',
    journal: 'Pediatric Surgery NaT, American Pediatric Surgical Association, 2025. Pediatric Surgery Library.',
    doi: 'www.pedsurglibrary.com/apsa/view/Pediatric-Surgery-NaT/829025/all/Extracorporeal_Life_Support',
    noteKey: 'src_note_finck',
  );

  static const blausenMedical = SourceRef(
    num: 29,
    authors: 'Blausen.com staff.',
    title: 'Medical gallery of Blausen Medical 2014.',
    journal: 'WikiJournal of Medicine. 2014;1(2):10. Licensed under CC BY 3.0.',
    doi: 'doi: 10.15347/wjm/2014.010',
    noteKey: 'src_note_blausen_medical',
  );

  static const klineberg1984 = SourceRef(
    num: 30,
    authors: 'Klineberg PL, Kam CA, Johnson DC, Cartmill TB, Brown JJ.',
    title: 'Hematocrit and blood volume control during cardiopulmonary bypass with the use of hemofiltration.',
    journal: 'Anesthesiology. 1984;60(5):478\u2013480.',
    doi: 'doi: 10.1097/00000542-198405000-00015',
    noteKey: 'src_note_klineberg_1984',
  );

  static const hensley2024 = SourceRef(
    num: 31,
    authors: 'Hensley NB, Colao JA, Zorrilla-Vaca A, et al.',
    title: 'Ultrafiltration in cardiac surgery: Results of a systematic review and meta-analysis.',
    journal: 'Perfusion. 2024;39(4):743\u2013751.',
    doi: 'doi: 10.1177/02676591231157970',
    noteKey: 'src_note_hensley_2024',
  );

  static const buckberg1987 = SourceRef(
    num: 32,
    authors: 'Buckberg GD.',
    title: 'Strategies and logic of cardioplegic delivery to prevent, avoid, and reverse ischemic and reperfusion damage.',
    journal: 'J Thorac Cardiovasc Surg. 1987;93(1):127\u2013139.',
    doi: 'PMID: 3540457',
    noteKey: 'src_note_buckberg_1987',
  );

  static const matteDelNido2012 = SourceRef(
    num: 33,
    authors: 'Matte GS, del Nido PJ.',
    title: 'History and use of del Nido cardioplegia solution at Boston Children\u2019s Hospital.',
    journal: 'J Extra Corpor Technol. 2012;44(3):98\u2013103.',
    doi: 'doi: 10.1051/ject/201244098',
    noteKey: 'src_note_matte_del_nido_2012',
  );

  static const calafiore1995 = SourceRef(
    num: 34,
    authors: 'Calafiore AM, Teodori G, Mezzetti A, Bosco G, Verna AM, Di Giammarco G, Lapenna D.',
    title: 'Intermittent antegrade warm blood cardioplegia.',
    journal: 'Ann Thorac Surg. 1995;59(2):398\u2013402.',
    doi: 'doi: 10.1016/0003-4975(94)00843-V',
    noteKey: 'src_note_calafiore_1995',
  );

  static const calafiore2020 = SourceRef(
    num: 35,
    authors: 'Calafiore AM, Pelini P, Foschi M, Di Mauro M.',
    title: 'Intermittent Antegrade Warm Blood Cardioplegia: What Is Next?',
    journal: 'Thorac Cardiovasc Surg. 2020 Apr;68(3):232\u2013234. Epub 2019 Mar 5.',
    doi: 'doi: 10.1055/s-0039-1679925  \u00b7  PMID: 30836397',
    noteKey: 'src_note_calafiore_2020',
  );

  static const bretschneider1980 = SourceRef(
    num: 36,
    authors: 'Bretschneider HJ.',
    title: 'Myocardial protection.',
    journal: 'Thorac Cardiovasc Surg. 1980;28(5):295\u2013302.',
    doi: 'doi: 10.1055/s-2007-1022099',
    noteKey: 'src_note_bretschneider_1980',
  );

  static const bretschneider1975 = SourceRef(
    num: 37,
    authors: 'Bretschneider HJ, Hübner G, Knoll D, Lohr B, Nordbeck H, Spieckermann PG.',
    title: 'Myocardial resistance and tolerance to ischemia: physiological and biochemical basis.',
    journal: 'J Cardiovasc Surg (Torino). 1975;16(3):241\u2013260.',
    doi: 'PMID: 239002',
    noteKey: 'src_note_bretschneider_1975',
  );

  static const gebhard1984 = SourceRef(
    num: 38,
    authors: 'Gebhard MM, Preusse CJ, Schnabel PA, Bretschneider HJ.',
    title: 'Different effects of cardioplegic solution HTK during single or intermittent administration.',
    journal: 'Thorac Cardiovasc Surg. 1984;32(5):271\u2013276.',
    doi: 'doi: 10.1055/s-2007-1023403  \u00b7  PMID: 6083614',
    noteKey: 'src_note_gebhard_1984',
  );

  static const rosenthal1948 = SourceRef(
    num: 39,
    authors: 'Rosenthal TB.',
    title: 'The effect of temperature on the pH of blood and plasma in vitro.',
    journal: 'Journal of Biological Chemistry. 1948;173(1):25\u201330.',
    doi: 'doi: 10.1016/S0021-9258(18)35552-2  \u00b7  PMID: 18902367',
    noteKey: 'src_note_rosenthal_1948',
  );

  static const icshZwart1996 = SourceRef(
    num: 40,
    authors: 'Zwart A, van Assendelft OW, Bull BS, England JM, Lewis SM, Zijlstra WG.',
    title: 'Recommendations for reference method for haemoglobinometry in human blood (ICSH standard 1995) and specifications for international haemiglobincyanide standard (4th edition).',
    journal: 'J Clin Pathol. 1996;49(4):271\u2013274.',
    doi: 'doi: 10.1136/jcp.49.4.271  \u00b7  PMID: 8655699',
    noteKey: 'src_note_zwart_1996',
  );

  // ── Electrolyte corrections ──────────────────────────────────────────────
  //
  // The deficit formulas of the electrolyte tab are not from a paper. They
  // are printed, word for word, in the product information of the infusion
  // concentrates, which is where they explain the 0.2 l/kg as well. That is
  // their actual origin, so that is what is cited (v0.4.54). Until then [17]
  // carried the sodium formula, which it does not contain.

  static const smpcSodiumChloride10 = SourceRef(
    num: 41,
    authors: 'B. Braun Melsungen AG.',
    title: 'Natriumchlorid Braun 10 % Konzentrat zur Herstellung einer Infusionsl\u00f6sung \u2013 Fachinformation.',
    journal: 'Stand Juli 2021. Zul.-Nr. 6697716.00.00.',
    noteKey: 'src_note_smpc_nacl',
  );

  static const smpcPotassiumChloride = SourceRef(
    num: 42,
    authors: 'B. Braun Melsungen AG.',
    title: 'Kaliumchlorid B. Braun 74,5 mg/ml Konzentrat zur Herstellung einer Infusionsl\u00f6sung \u2013 Fachinformation.',
    journal: 'Stand Juli 2026. Z.Nr. 1-18536.',
    noteKey: 'src_note_smpc_kcl',
  );

  static const frenkel2021 = SourceRef(
    num: 43,
    authors: 'Frenkel A, Hassan L, Segal A, Israeli A, Binyamin Y, Zlotnik A, Novack V, Klein M.',
    title: 'Estimation of potassium changes following potassium supplements in hypokalemic critically ill adult patients \u2013 a patient personalized practical treatment formula.',
    journal: 'J Clin Med. 2021;10(9):1986.',
    doi: 'doi: 10.3390/jcm10091986  \u00b7  PMID: 34063164',
    noteKey: 'src_note_frenkel_2021',
  );


  static const lemmens2006 = SourceRef(
    num: 44,
    authors: 'Lemmens HJM, Bernstein DP, Brodsky JB.',
    title: 'Estimating blood volume in obese and morbidly obese patients.',
    journal: 'Obes Surg. 2006;16(6):773–776.',
    doi: 'doi: 10.1381/096089206777346673  ·  PMID: 16756741',
    noteKey: 'src_note_lemmens_2006',
  );
}
