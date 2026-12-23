import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/unit_cards.dart';
import '../widgets/frozen_column_table.dart';
import '../models/finck_cannula_tables.dart';
import '../models/patient_data.dart';
import '../models/transfusion_settings.dart';
import '../models/ranges.dart';
import '../models/unit_settings.dart';
import '../i18n/app_strings.dart';
import '../utils/pdf_export.dart';

class PediatricScreen extends StatefulWidget {
  final PatientData patientData;
  const PediatricScreen({super.key, required this.patientData});
  @override
  State<PediatricScreen> createState() => _PediatricScreenState();
}

class _PediatricScreenState extends State<PediatricScreen>
    with RebuildOnUnitChange {
  PatientData get patientData => widget.patientData;

  void onChanged() {
    if (mounted) setState(() {});
  }

  TransfusionSettings get tx => TransfusionSettings.instance;

  @override
  void initState() {
    super.initState();
    // The setting can also be changed from elsewhere later on; listening
    // keeps the field and the result in step either way.
    tx.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    tx.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 10),
          _sectionTitle(t('ped_title_tube')),
          const SizedBox(height: 8),
          _fancyTable(
            headers: [t('ped_col_weight'), t('ped_col_art_line'), t('ped_col_ven_line')],
            rows: const [
              ['0 \u2013 3', '3/16"', '3/16"'], ['3 \u2013 5', '3/16"', '1/4"'],
              ['6 \u2013 10', '1/4"', '1/4"'],  ['11 \u2013 30', '1/4"', '3/8"'],
              ['31 \u2013 50', '3/8"', '3/8"'], ['> 50', '3/8"', '1/2"'],
            ],
            flexes: [3, 2, 2],
          ),
          const SizedBox(height: 16),
          _sectionTitle(t('ped_title_perfusion')),
          const SizedBox(height: 8),
          _fancyTable(
            headers: [t('ped_col_weight'), t('ped_col_flow')],
            rows: const [
              ['0 \u2013 3', '120 \u2013 200'], ['3 \u2013 10', '125 \u2013 175'],
              ['10 \u2013 30', '120 \u2013 150'], ['30 \u2013 50', '75 \u2013 100'],
              ['> 55', '65'],
            ],
            flexes: [2, 3],
          ),
          const SizedBox(height: 16),
          // ── Finck 2025 cannula tables (were screenshots until v0.4.40) ──
          // Data and transcription notes: models/finck_cannula_tables.dart.
          _sectionTitle(t('ped_title_va')),
          const SizedBox(height: 8),
          FrozenColumnTable(
            headers: [
              FrozenTableHeader(t('ped_col_weight')),
              FrozenTableHeader(t('ped_cannula_venous'),   caption: t('ped_cannula_site_neck')),
              FrozenTableHeader(t('ped_cannula_arterial'), caption: t('ped_cannula_site_neck')),
              FrozenTableHeader(t('ped_cannula_venous'),   caption: t('ped_cannula_site_groin')),
              FrozenTableHeader(t('ped_cannula_arterial'), caption: t('ped_cannula_site_groin')),
              FrozenTableHeader(t('ped_cannula_venous'),   caption: t('ped_cannula_site_chest')),
              FrozenTableHeader(t('ped_cannula_arterial'), caption: t('ped_cannula_site_chest')),
              FrozenTableHeader(t('ped_cannula_connector')),
            ],
            rows: _translated(kFinckVaRows),
          ),
          _hintRow(Icons.info_outline, t('ped_cannula_note_va')),
          const SizedBox(height: 16),
          _sectionTitle(t('ped_title_vv')),
          const SizedBox(height: 8),
          FrozenColumnTable(
            headers: [
              FrozenTableHeader(t('ped_col_weight')),
              FrozenTableHeader(t('ped_cannula_dl_reinfusion'), caption: t('ped_cannula_site_neck')),
              FrozenTableHeader(t('ped_cannula_drainage'),      caption: t('ped_cannula_site_groin')),
              FrozenTableHeader(t('ped_cannula_reinfusion'),    caption: t('ped_cannula_site_groin')),
              FrozenTableHeader(t('ped_cannula_avalon'),        caption: t('ped_cannula_site_neck')),
              FrozenTableHeader(t('ped_cannula_connector')),
            ],
            rows: _translated(kFinckVvRows),
          ),
          _hintRow(Icons.info_outline, t('ped_cannula_note_vv')),
          const SizedBox(height: 16),
          _sectionTitle(t('ped_title_full_flow')),
          const SizedBox(height: 8),
          _fancyTable(
            headers: [t('ped_col_weight'), t('ped_col_flow')],
            rows: kFinckFullFlowRows,
            flexes: [2, 3],
          ),
          const SizedBox(height: 16),
          // ── One weight, two answers: the flow from the Finck table right
          // above, and the blood volume. The same weight also feeds the
          // transfusion volume further down.
          _sectionTitle(t('ped_title_by_weight')),
          const SizedBox(height: 8),
          InputCard(label: t('bsa_body_weight'), unit: 'kg', value: patientData.pediatricWeight,
              range: Ranges.pediatricWeight,
              onChanged: (v) { patientData.pediatricWeight = v; onChanged(); }),
          SectionHeader(t('ped_sub_full_flow')),
          _fullFlowResult(),
          SectionHeader(t('ped_sub_bv')),
          _bvResult(t('ped_bv_premature'), 100),
          _bvResult(t('ped_bv_babies'),     85),
          _bvResult(t('ped_bv_children'),   75),
          _bvResult(t('ped_bv_male'),       70),
          _bvResult(t('ped_bv_female'),     65),
          const SizedBox(height: 16),
          _sectionTitle(t('ped_title_transfusion')),
          const SizedBox(height: 8),
          UnitInputCard(kind: UnitKind.hemoglobin, label: t('ped_desired_hb'), value: patientData.desiredHbIncrease,
              range: Ranges.desiredHbIncrease,
              onChanged: (v) { patientData.desiredHbIncrease = v; onChanged(); }),

          // ── Persisted institutional setting ────────────────────────────
          // Davies' formula divides by this, so the result scales directly
          // with it: 50 % versus 70 % is a 40 % difference in volume. It
          // used to be a hard-coded 0.55 that nobody could see or check.
          const SizedBox(height: 12),
          _sectionTitle(t('ped_hct_ek_section')),
          const SizedBox(height: 8),
          InputCard(
            label: t('ped_hct_in_ek'),
            unit: '%',
            value: tx.rbcUnitHematocritPercent,
            range: Ranges.rbcUnitHematocrit,
            step: 1,
            onChanged: (v) {
              if (v != null) tx.setRbcUnitHematocritPercent(v);
              onChanged();
            },
          ),
          _hintRow(Icons.save_outlined, t('ped_hct_ek_hint')),
          // Only while untouched: a value the user has confirmed once needs
          // no further nagging.
          if (tx.isDefault) _hintRow(Icons.info_outline, t('ped_hct_ek_default')),
          const SizedBox(height: 8),

          ResultCard(label: t('ped_transfusion_vol'), unit: 'ml',
              value: patientData.transfusionVolume(tx.rbcUnitHematocritPercent),
              rangeHint: '${t('ped_hct_in_ek')}: '
                  '${tx.rbcUnitHematocritPercent.toStringAsFixed(0)} %',
              decimals: 0,
              missingInputs: [
                if (patientData.pediatricWeight == null) t('bsa_body_weight'),
                if (patientData.desiredHbIncrease == null) t('ped_desired_hb'),
              ]),
          const SizedBox(height: 8),
          PdfExportButton(
            filename: 'pediatric',
            tabTitleKey: 'tab_pediatric',
            buildSections: () => buildPediatricPdfSections(patientData),
          ),
          SourceButton(refs: [
            AppSources.oldeen2020,
            AppSources.ramakrishnan2023,
            AppSources.finck,
            AppSources.linderkamp1977,
            AppSources.howie,
            AppSources.davies,
            AppSources.icshZwart1996,
          ]),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  /// Resolves the {or} token in the Finck cells for the current language.
  List<List<String>> _translated(List<List<String>> rows) {
    final or = t('ped_or');
    return [for (final r in rows) [for (final c in r) finckOr(c, or)]];
  }

  /// Small explanatory line under an input - same visual weight as the
  /// note rows on the cardioplegia tab.
  Widget _hintRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 6, bottom: 2, right: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 14, color: kTextMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(color: kTextMuted, fontSize: 11.5, height: 1.35)),
          ),
        ]),
      );

  Widget _sectionTitle(String title) =>
      Text(title, style: const TextStyle(color: kGold, fontSize: 15, fontWeight: FontWeight.bold));

  Widget _bvResult(String label, double factor) {
    final w = patientData.pediatricWeight ?? 0;
    return ResultCard(
      label: '$label (${factor.toInt()} ml/kg)',
      unit: 'ml',
      value: w * factor,
      decimals: 0,
      missingInputs: patientData.pediatricWeight == null ? [t('bsa_body_weight')] : const [],
    );
  }

  /// Suggested full ECMO flow for the entered weight, from the same bands
  /// the Finck table above is built from. l/min with two decimals, as an
  /// ECMO console shows it; the hint names the ml/kg/min range and the
  /// table row used, so a boundary weight is visibly attributed.
  Widget _fullFlowResult() {
    final w = patientData.pediatricWeight;
    final band = finckFullFlowBand(w);
    if (w == null || band == null) {
      return ResultCard(
        label: t('ped_full_flow'),
        unit: 'l/min',
        value: 0,
        missingInputs: [t('bsa_body_weight')],
      );
    }
    final lo = band.minLpm(w).toStringAsFixed(2);
    final hi = band.maxLpm(w).toStringAsFixed(2);
    return ResultCard(
      label: t('ped_full_flow'),
      unit: 'l/min',
      value: band.minLpm(w),
      // No-break space before the dash: if the range has to wrap, it
      // breaks after the dash ("0.60 –" / "1.00"), never before it.
      valueText: band.isSingleValue ? lo : '$lo\u00a0\u2013 $hi',
      rangeHint: '${band.flowLabel} ml/kg/min '
          '${t('ped_full_flow_at')} ${band.weightLabel}\u00a0kg',
    );
  }

  Widget _fancyTable({required List<String> headers, required List<List<String>> rows, required List<int> flexes}) {
    return Container(
      decoration: BoxDecoration(color: kCardColor, borderRadius: BorderRadius.circular(12), border: Border.all(color: kDivider)),
      child: Column(children: [
        Container(
          decoration:  BoxDecoration(color: kTableHeaderBg, borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
          child: Row(children: headers.asMap().entries.map((e) =>
            Expanded(flex: flexes[e.key],
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Text(e.value, style: const TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 13))))).toList()),
        ),
        ...rows.asMap().entries.map((e) {
          final i = e.key; final r = e.value; final isLast = i == rows.length - 1;
          return Container(
            decoration: BoxDecoration(
              color: i.isOdd ? kRowStripeA : kRowStripeB,
              borderRadius: isLast ? const BorderRadius.vertical(bottom: Radius.circular(12)) : BorderRadius.zero,
              border: isLast ? null :  Border(bottom: BorderSide(color: kSurfaceWash)),
            ),
            child: Row(children: r.asMap().entries.map((ce) =>
              Expanded(flex: flexes[ce.key],
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Text(ce.value, style: TextStyle(
                    color: ce.key == 0 ? kGold : kText,
                    fontSize: 14,
                    fontWeight: ce.key == 0 ? FontWeight.w600 : FontWeight.normal))))).toList()),
          );
        }),
      ]),
    );
  }
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildPediatricPdfSections(PatientData pd) {
  // Read here rather than passed in, like the del Nido ratio in the
  // cardioplegia export. The hematocrit MUST appear in the PDF: without it
  // the transfusion volume is not reproducible, and a reader six months
  // later cannot tell which product it was calculated for.
  final hctPercent = TransfusionSettings.instance.rbcUnitHematocritPercent;
  return [
    PdfSection(title: t('pdf_inputs'), rows: [
      PdfRow.numeric(label: t('bsa_body_weight'), value: pd.pediatricWeight,   unit: 'kg'),
      PdfRow.quantity(kind: UnitKind.hemoglobin, label: t('ped_desired_hb'), value: pd.desiredHbIncrease, decimals: 1),
      // resultIf, NOT the bare value (self-audit v0.4.12): the RBC unit's
      // hematocrit comes from a setting and is ALWAYS present — entered here
      // unfiltered, the pediatric tab therefore contained a number even when
      // nobody had touched it. The combined report filters on "contains at
      // least one value that is not —" and would consequently have attached
      // the tab to EVERY report.
      //
      // The same trap that natriumSollTouched and bsaCardiacIndexTouched
      // already defuse elsewhere: a default value is not an entry.
      PdfRow.numeric(label: t('ped_hct_in_ek'),
          value: resultIf([pd.pediatricWeight, pd.desiredHbIncrease], hctPercent),
          unit: '%', decimals: 0),
    ]),
    PdfSection(title: t('pdf_results'), rows: [
      PdfRow.numeric(label: t('ped_transfusion_vol'),
          value: pd.transfusionVolume(hctPercent), unit: 'ml', decimals: 0,
          note: '${t('ped_hct_in_ek')}: ${hctPercent.toStringAsFixed(0)} %'),
    ]),
  ];
}
