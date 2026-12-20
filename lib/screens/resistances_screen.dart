import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../models/patient_data.dart';
import '../models/ranges.dart';
import '../i18n/app_strings.dart';
import '../utils/pdf_export.dart';

class ResistancesScreen extends StatefulWidget {
  final PatientData patientData;
  final VoidCallback onChanged;
  const ResistancesScreen({super.key, required this.patientData, required this.onChanged});
  @override
  State<ResistancesScreen> createState() => _ResistancesScreenState();
}

class _ResistancesScreenState extends State<ResistancesScreen> {
  PatientData get patientData => widget.patientData;

  void onChanged() {
    if (mounted) setState(() {});
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    List<String> missing(List<({Object? v, String label})> fields) =>
        fields.where((f) => f.v == null).map((f) => f.label).toList();

    // One cardiac output feeds both results, so it comes first.
    final hCo  = (v: patientData.hzvRes, label: t('res_co'));
    final hMap = (v: patientData.map,    label: 'MAP');
    final hCvp = (v: patientData.cvp,    label: 'CVP');
    final hPap = (v: patientData.pap,    label: 'PAP');
    final hLap = (v: patientData.lap,    label: 'LAP');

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
        ResultCard(label: 'SVR', unit: 'dyns/cm\u2075', value: patientData.svr,
            rangeHint: '(900-1200 dyns/cm\u2075)', decimals: 0,
            missingInputs: missing([hCo, hMap, hCvp])),
        // ── Pulmonary ── a small gap sets the second block apart.
        const SizedBox(height: 20),
        InputCard(label: 'PAP', unit: 'mmHg', value: patientData.pap,
            range: Ranges.pap,
            onChanged: (v) { patientData.pap = v; onChanged(); }),
        InputCard(label: 'LAP', unit: 'mmHg', value: patientData.lap,
            range: Ranges.lap,
            onChanged: (v) { patientData.lap = v; onChanged(); }),
        ResultCard(label: 'PVR', unit: 'dyns/cm\u2075', value: patientData.pvr,
            rangeHint: '(150-300 dyns/cm\u2075)', decimals: 0,
            missingInputs: missing([hCo, hPap, hLap])),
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
    PdfRow.numeric(label: 'SVR', value: pd.svr, unit: 'dyns/cm\u2075', decimals: 0),
    PdfRow.numeric(label: 'PVR', value: pd.pvr, unit: 'dyns/cm\u2075', decimals: 0),
  ]),
];
