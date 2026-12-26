import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/reference_table.dart';
import '../models/calculation_steps.dart';
import '../models/patient_data.dart';
import '../models/ranges.dart';
import '../i18n/app_strings.dart';
import '../utils/pdf_export.dart';

class TubeVolumeScreen extends StatefulWidget {
  final PatientData patientData;
  const TubeVolumeScreen({super.key, required this.patientData});
  @override
  State<TubeVolumeScreen> createState() => _TubeVolumeScreenState();
}

class _TubeVolumeScreenState extends State<TubeVolumeScreen> {
  PatientData get patientData => widget.patientData;

  void onChanged() {
    if (mounted) setState(() {});
  }

  // Reference table merged in from the former standalone Flow/Drainage-rate
  // tab. Static reference values (not patient-specific), so they don't
  // appear in the PDF export - same treatment as the other pure reference
  // tabs (e.g. ReferencePressureScreen).
  //
  // The unit lives in the column header since v0.4.40, on its own line:
  // in every cell it made the columns wider and wrapped as "l/" + "min",
  // and appended to the header text it wrapped the same way there.
  static const _flowRows = [
    ['3/16"', '< 1.3', '0.5 \u2013 0.65'],
    ['1/4"',  '< 3.0', '1.2 \u2013 1.6'],
    ['3/8"',  '> 5.0', '4.0 \u2013 4.5'],
    ['1/2"',  '> 5.0', '> 5.0'],
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(children: [
        const SizedBox(height: 8),
        InputCard(label: t('tube_length'), unit: 'cm', value: patientData.tubeLength,
            range: Ranges.tubeLength,
            step: 1, onChanged: (v) { patientData.tubeLength = v; onChanged(); }),
        SectionHeader(t('tube_section_fill')),
        Builder(builder: (_) {
          final missing = patientData.tubeLength == null ? [t('tube_length')] : const <String>[];
          return Column(children: [
            ResultCard(label: '1/2"',  unit: 'ml', value: patientData.tubeVol12,  decimals: 1, missingInputs: missing,
                steps: tubeVolumeSteps(patientData, PatientData.kTubeMlPerCm12, patientData.tubeVol12)),
            ResultCard(label: '3/8"',  unit: 'ml', value: patientData.tubeVol38,  decimals: 1, missingInputs: missing,
                steps: tubeVolumeSteps(patientData, PatientData.kTubeMlPerCm38, patientData.tubeVol38)),
            ResultCard(label: '1/4"',  unit: 'ml', value: patientData.tubeVol14,  decimals: 1, missingInputs: missing,
                steps: tubeVolumeSteps(patientData, PatientData.kTubeMlPerCm14, patientData.tubeVol14)),
            ResultCard(label: '3/16"', unit: 'ml', value: patientData.tubeVol316, decimals: 1, missingInputs: missing,
                steps: tubeVolumeSteps(patientData, PatientData.kTubeMlPerCm316, patientData.tubeVol316)),
          ]);
        }),
        SectionHeader(t('flow_title')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ReferenceTable(
            headers: [
              t('flow_col_tube'),
              '${t('flow_col_max_flow')}\n(l/min)',
              '${t('flow_col_max_drainage')}\n(l/min)',
            ],
            rows: _flowRows,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        PdfExportButton(
          filename: 'tube_volume',
          tabTitleKey: 'tab_tube_volume',
          buildSections: () => buildTubeVolumePdfSections(patientData),
        ),
        SourceButton(refs: [
          AppSources.oldeen2020,
        ]),
        const SizedBox(height: 16),
      ]),
    );
  }
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildTubeVolumePdfSections(PatientData pd) => [
  PdfSection(title: t('pdf_inputs'), rows: [
    PdfRow.numeric(label: t('tube_length'), value: pd.tubeLength, unit: 'cm', decimals: 0),
  ]),
  PdfSection(title: t('pdf_results'), rows: [
    PdfRow.numeric(label: '1/2"',  value: pd.tubeVol12,  unit: 'ml', decimals: 1),
    PdfRow.numeric(label: '3/8"',  value: pd.tubeVol38,  unit: 'ml', decimals: 1),
    PdfRow.numeric(label: '1/4"',  value: pd.tubeVol14,  unit: 'ml', decimals: 1),
    PdfRow.numeric(label: '3/16"', value: pd.tubeVol316, unit: 'ml', decimals: 1),
  ]),
];
