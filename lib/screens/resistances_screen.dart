import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/unit_cards.dart';
import '../models/calculation_steps.dart';
import '../models/patient_data.dart';
import '../models/ranges.dart';
import '../models/unit_settings.dart';
import '../i18n/app_strings.dart';
import '../utils/line_breaks.dart';
import '../utils/pdf_export.dart';

class ResistancesScreen extends StatefulWidget {
  final PatientData patientData;
  const ResistancesScreen({super.key, required this.patientData});
  @override
  State<ResistancesScreen> createState() => _ResistancesScreenState();
}

class _ResistancesScreenState extends State<ResistancesScreen>
    with RebuildOnUnitChange {
  PatientData get patientData => widget.patientData;

  void onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    List<String> missing(List<({Object? v, String label})> fields) =>
        fields.where((f) => f.v == null).map((f) => f.label).toList();

    // The source stands for the factor 80, which a Wood unit does not need.
    final factor80 = UnitSettings.instance.of(UnitKind.resistance) == UnitKind.resistance.base;

    // One cardiac output feeds both results, so it comes first.
    final hCo  = (v: patientData.hzvRes, label: t('res_co'));
    final hMap = (v: patientData.map,    label: 'MAP');
    final hCvp = (v: patientData.cvp,    label: 'CVP');
    final hPap = (v: patientData.pap,    label: 'PAP');
    final hLap = (v: patientData.lap,    label: 'LAP');

    // A resistance is a pressure DROP divided by a flow. With the upstream
    // pressure at or below the downstream one the result is zero or
    // negative, which no vessel can be - almost always the two values ended
    // up in the wrong fields (PAP 10 / LAP 20 are both inside their
    // plausibility ranges, so neither field warns on its own). The tab used
    // to print "-160 dyn·s/cm⁵" as a result and say nothing. Same remedy
    // as the ultrafiltration tab, which has warned about its own impossible
    // case since v0.4.44.
    final svrImpossible = patientData.map != null && patientData.cvp != null &&
        patientData.map! <= patientData.cvp!;
    final pvrImpossible = patientData.pap != null && patientData.lap != null &&
        patientData.pap! <= patientData.lap!;

    return SingleChildScrollView(
      child: Column(children: [
        const SizedBox(height: 8),
        InputCard(label: t('res_co'), unit: 'l/min', value: patientData.hzvRes,
            range: Ranges.co,
            onChanged: (v) { patientData.hzvRes = v; onChanged(); }),
        // ── Systemic ── a small gap after the shared cardiac output.
        const SizedBox(height: 20),
        InputCard(label: 'MAP', unit: 'mmHg', value: patientData.map,
            range: Ranges.map,
            onChanged: (v) { patientData.map = v; onChanged(); }),
        InputCard(label: 'CVP', unit: 'mmHg', value: patientData.cvp,
            range: Ranges.cvp,
            onChanged: (v) { patientData.cvp = v; onChanged(); }),
        UnitResultCard(kind: UnitKind.resistance, switchable: true, label: 'SVR', value: patientData.svr,
            rangeHint: unitRangeHint(UnitKind.resistance, 900, 1200), decimals: 0,
            missingInputs: missing([hCo, hMap, hCvp]),
            steps: resistanceSteps(patientData, systemic: true),
            stepSources: factor80 ? const [AppSources.barrettBoyes] : const []),
        if (svrImpossible) _impossibleWarning(t('res_warning_svr')),
        // ── Pulmonary ── a small gap sets the second block apart.
        const SizedBox(height: 20),
        InputCard(label: 'PAP', unit: 'mmHg', value: patientData.pap,
            range: Ranges.pap,
            onChanged: (v) { patientData.pap = v; onChanged(); }),
        InputCard(label: 'LAP', unit: 'mmHg', value: patientData.lap,
            range: Ranges.lap,
            onChanged: (v) { patientData.lap = v; onChanged(); }),
        UnitResultCard(kind: UnitKind.resistance, switchable: true, label: 'PVR', value: patientData.pvr,
            rangeHint: unitRangeHint(UnitKind.resistance, 150, 300), decimals: 0,
            missingInputs: missing([hCo, hPap, hLap]),
            steps: resistanceSteps(patientData, systemic: false),
            stepSources: factor80 ? const [AppSources.barrettBoyes] : const []),
        if (pvrImpossible) _impossibleWarning(t('res_warning_pvr')),
        const SizedBox(height: 8),
        PdfExportButton(
          filename: 'resistances',
          tabTitleKey: 'tab_resistances',
          buildSections: () => buildResistancesPdfSections(patientData),
        ),
        SourceButton(refs: [
          AppSources.barrettBoyes,
          AppSources.skimming,
        ]),
        const SizedBox(height: 16),
      ]),
    );
  }

  /// Same look as the warning on the ultrafiltration tab.
  Widget _impossibleWarning(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFFFA726), size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text(tidyBreaks(text),
              style: TextStyle(color: kTextSecondary, fontSize: 12))),
        ]),
      );
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildResistancesPdfSections(PatientData pd) => [
  PdfSection(title: t('pdf_inputs'), rows: [
    // Same order as on screen: the shared cardiac output first.
    PdfRow.numeric(label: t('res_co'), value: pd.hzvRes, unit: 'l/min'),
    PdfRow.numeric(label: 'MAP',       value: pd.map,    unit: 'mmHg'),
    // CVP/LAP of 0 mmHg is a real measurement, not an empty field.
    PdfRow.numeric(label: 'CVP',       value: pd.cvp,    unit: 'mmHg', zeroIsValid: true),
    PdfRow.numeric(label: 'PAP',       value: pd.pap,    unit: 'mmHg'),
    PdfRow.numeric(label: 'LAP',       value: pd.lap,    unit: 'mmHg', zeroIsValid: true),
  ]),
  PdfSection(title: t('pdf_results'), rows: [
    PdfRow.quantity(kind: UnitKind.resistance, label: 'SVR', value: pd.svr, decimals: 0),
    PdfRow.quantity(kind: UnitKind.resistance, label: 'PVR', value: pd.pvr, decimals: 0),
  ]),
];
