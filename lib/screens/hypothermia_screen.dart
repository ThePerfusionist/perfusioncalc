import 'package:material_ui/material_ui.dart';
import '../models/bga_model.dart';
import '../widgets/common.dart';
import '../widgets/reference_table.dart';
import '../widgets/unit_cards.dart';
import '../models/ranges.dart';
import '../models/unit_settings.dart';
import '../i18n/app_strings.dart';
import '../utils/line_breaks.dart';
import '../utils/pdf_export.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class HypothermiaScreen extends StatefulWidget {
  final BgaModel bgaModel;
  const HypothermiaScreen({super.key, required this.bgaModel});
  @override
  State<HypothermiaScreen> createState() => _HypothermiaScreenState();
}

class _HypothermiaScreenState extends State<HypothermiaScreen>
    with RebuildOnUnitChange {
  // The model belongs to MainScreen (like PatientData for the other tabs),
  // so the combined report can reach it; this is only a shorthand.
  BgaModel get _model => widget.bgaModel;

  void _rebuild() {
    if (mounted) setState(() {});
  }

  // Table data: [Level, Range, Circulatory arrest, O2 requirement]
  // Dynamic, so a language switch updates the level names.
  //
  // "28 °C = 9–15 min" may wrap in one place only, after the "=".
  List<List<String>> _hypoRows() => [
    [t('hypo_lvl_light'),    '36 – 32 °C', '32 °C\u00a0= 3–9 min',  '37 °C\u00a0= 100%'],
    [t('hypo_lvl_moderate'), '32 – 28 °C', '28 °C\u00a0= 9–15 min', '30 °C\u00a0= 50%'],
    [t('hypo_lvl_deep'),     '28 – 18 °C', '18 °C\u00a0= 45 min',   '25 °C\u00a0= 25%'],
    [t('hypo_lvl_profound'), '18 – 4 °C',  '15 °C\u00a0= 60 min',   '15 °C\u00a0= 10%'],
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          // ── Hypothermia levels table ──────────────────────────────────────
          const SizedBox(height: 8),
          Text(t('hypo_title_levels'),
              style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ReferenceTable(
            headers: [
              t('hypo_col_level'), t('hypo_col_range'), t('hypo_col_arrest'), t('hypo_col_o2req'),
            ],
            rows: _hypoRows(),
          ),

          // ── BGA temperature correction ────────────────────────────────────
          const SizedBox(height: 16),
          Text(t('hypo_title_bga'),
              style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          _bgaSection(),

          // ── Source ────────────────────────────────────────────────────────
          const SizedBox(height: 8),
          SourceButton(refs: [
            AppSources.gocol2021,
            AppSources.severinghaus1979,
            AppSources.bradleySeveringhaus1956,
            AppSources.rosenthal1948,
            AppSources.severinghaus1966,
            AppSources.ashwood1983,
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  // ── BGA section ───────────────────────────────────────────────────────────
  Widget _bgaSection() {
    final hasCorrPaO2 = _model.corrPaO2 != null;
    final hasCorrCO2  = _model.corrPaCO2 != null;
    final hasCorrPH   = _model.corrPH != null;
    final anyResult   = hasCorrPaO2 || hasCorrCO2 || hasCorrPH;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

      // ── Inputs ─────────────────────────────────────────────────────────────
      InputCard(
        label: t('hypo_temp'), unit: '°C',
        value: _model.temp, step: 0.1,
        range: Ranges.temperature,
        onChanged: (v) { _model.temp = v; _rebuild(); },
      ),
      UnitInputCard(
        kind: UnitKind.gasPressure, label: t('hypo_pao2'),
        value: _model.paO2, step: 1.0,
        range: Ranges.paO2,
        onChanged: (v) { _model.paO2 = v; _rebuild(); },
      ),
      UnitInputCard(
        kind: UnitKind.gasPressure, label: t('hypo_paco2'),
        value: _model.paCO2, step: 1.0,
        range: Ranges.paCO2,
        onChanged: (v) { _model.paCO2 = v; _rebuild(); },
      ),
      InputCard(
        label: t('hypo_ph'), unit: '',
        value: _model.pH, step: 0.01,
        range: Ranges.pH,
        onChanged: (v) { _model.pH = v; _rebuild(); },
      ),

      // ── Hint if no results ────────────────────────────────────────────────
      if (!anyResult)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(children: [
             Icon(Icons.info_outline, color: kTextGhost, size: 14),
            const SizedBox(width: 6),
            // Expanded (v0.4.49): ran off the right edge on a phone.
            Expanded(child: Text(
              tidyBreaks(t('hypo_hint_enter')),
              style:  TextStyle(color: kTextFaint, fontSize: 12),
            )),
          ]),
        ),

      // ── Results ────────────────────────────────────────────────────────────
      if (anyResult) ...[
        SectionHeader(t('hypo_section_corrected')),

        if (hasCorrPaO2) ...[
          UnitResultCard(
            kind: UnitKind.gasPressure,
            label: t('hypo_corr_pao2'),
            value: _model.corrPaO2!,
            decimals: 1,
            rangeHint: 'PO\u2082(T) = PO\u2082(37) \u00d7 e^(f(T)\u00d7\u0394T)\nSeveringhaus 1979, Eq. 3',
          ),
          if (_model.fTPercent != null)
            _formulaHintCard(
              '${t('hypo_temp_coeff')} f(T) = ${_model.fTPercent!.toStringAsFixed(2)} %/°C',
              t('hypo_temp_coeff_note'),
            ),
        ],

        if (hasCorrCO2)
          UnitResultCard(
            kind: UnitKind.gasPressure,
            label: t('hypo_corr_paco2'),
            value: _model.corrPaCO2!,
            decimals: 1,
            rangeHint: 'PCO\u2082(T) = PCO\u2082(37) \u00d7 10^(0.0185\u00d7\u0394T)\nBradley & Severinghaus 1956',
          ),

        if (hasCorrPH)
          ResultCard(
            label: t('hypo_corr_ph'),
            unit: '',
            value: _model.corrPH!,
            decimals: 3,
            rangeHint: 'pH(T) = pH(37) \u2212 0.0147 \u00d7 \u0394T\nRosenthal 1948',
          ),

        if (_model.hco3 != null)
          ResultCard(
            label: t('hypo_hco3'),
            unit: 'mmol/l',
            value: _model.hco3!,
            decimals: 1,
            rangeHint: 'HCO\u2083\u207b = 0.0307 \u00d7 PCO\u2082 \u00d7 10^(pH\u22126.105)\nPCO\u2082 in mmHg  ·  Severinghaus 1966',
          ),

        if (_model.satFromPaO2 != null)
          ResultCard(
            label: t('hypo_sat'),
            unit: '%',
            value: _model.satFromPaO2!,
            decimals: 1,
            rangeHint: 'S = (23400\u00d7(PO\u2082\u00b3+150\u00d7PO\u2082)\u207b\u00b9 + 1)\u207b\u00b9\nPO\u2082 in mmHg  ·  Severinghaus 1979, Eq. 1',
          ),

        // Clinical thumb rules
        SectionHeader(t('hypo_section_thumb')),
        _thumbRuleTable(),
      ],

      // ── PDF export button (always visible) ──────────────────────────────
      const SizedBox(height: 8),
      PdfExportButton(
        filename: 'hypothermia',
        tabTitleKey: 'tab_hypothermia',
        buildSections: () => buildHypothermiaPdfSections(_model),
      ),
    ]);
  }

  // ── Thumb-rule table ───────────────────────────
  Widget _thumbRuleTable() {
    // Degrees BELOW 37 °C, as the heading of the table states the rules. Up to
    // v0.4.50 this was temp - 37, which turned every sign in the total column
    // around: +45 mmHg for PaO2 at 28 °C, while the corrected value above the
    // table fell.
    final below = _model.temp != null ? 37.0 - _model.temp! : null;

    String delta(double perDegree, int dec) {
      if (below == null) return '–';
      final v = below * perDegree;
      return '${v < 0 ? '\u2212' : '+'}${v.abs().toStringAsFixed(dec)}';
    }

    // The rules are stated in mmHg; in kPa they get two decimals.
    final u = UnitSettings.instance.of(UnitKind.gasPressure);
    final dec = u.decimals ?? 0;
    List<String> gasRow(String name, double perDegree) => [
          name,
          '\u2212 ${u.fromBase(perDegree).toStringAsFixed(dec)} ${u.symbol} / °C',
          delta(-u.fromBase(perDegree), dec),
          u.symbol,
        ];

    final rows = [
      gasRow('PaO\u2082', 5),
      gasRow('PaCO\u2082', 2),
      ['pH',         '+0.015 / °C',         delta(0.015, 3), ''],
    ];

    return ReferenceTable(
      headers: [t('hypo_col_param'), t('hypo_col_rule'), t('hypo_col_dtotal'), t('hypo_col_unit')],
      rows: [for (final r in rows) [for (final c in r) unbreakable(c)]],
      styleOf: (row, column) => switch (column) {
        2 when below != null =>
          TextStyle(color: kText, fontWeight: FontWeight.bold),
        2 => TextStyle(color: kTextFaint),
        3 => TextStyle(color: kTextMuted),
        _ => null,
      },
      footnote: 'StatPearls NBK557769  ·  Deranged Physiology',
    );
  }

  // ── Small formula hint card ───────────────────────────────────────────────
  Widget _formulaHintCard(String main, String sub) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: kRowStripeB,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(children: [
         Icon(Icons.functions, color: kTextGhost, size: 13),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tidyBreaks(main), style:  TextStyle(color: kTextMuted, fontSize: 11)),
          Text(tidyBreaks(sub),  style:  TextStyle(color: kTextGhost, fontSize: 10)),
        ])),
      ]),
    );
  }
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildHypothermiaPdfSections(BgaModel model) => [
  PdfSection(title: t('pdf_inputs'), rows: [
    PdfRow.numeric(label: t('hypo_temp'),  value: model.temp,  unit: '°C',   decimals: 1),
    PdfRow.quantity(kind: UnitKind.gasPressure, label: t('hypo_pao2'), value: model.paO2, decimals: 0),
    PdfRow.quantity(kind: UnitKind.gasPressure, label: t('hypo_paco2'), value: model.paCO2, decimals: 0),
    PdfRow.numeric(label: t('hypo_ph'),    value: model.pH,    unit: '',     decimals: 2),
  ]),
  PdfSection(title: t('pdf_results'), rows: [
    PdfRow.quantity(kind: UnitKind.gasPressure, label: t('hypo_corr_pao2'), value: model.corrPaO2, decimals: 1),
    PdfRow.quantity(kind: UnitKind.gasPressure, label: t('hypo_corr_paco2'), value: model.corrPaCO2, decimals: 1),
    PdfRow.numeric(label: t('hypo_corr_ph'),    value: model.corrPH,    unit: '',      decimals: 3),
    PdfRow.numeric(label: t('hypo_hco3'),       value: model.hco3,      unit: 'mmol/l',decimals: 1),
    PdfRow.numeric(label: t('hypo_sat'),        value: model.satFromPaO2, unit: '%',  decimals: 1),
  ]),
];
