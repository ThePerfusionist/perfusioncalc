import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/reference_table.dart';
import '../models/calculation_steps.dart';
import '../models/patient_data.dart';
import '../models/ranges.dart';
import '../i18n/app_strings.dart';
import '../utils/pdf_export.dart';

class ZollChairreScreen extends StatefulWidget {
  final PatientData patientData;
  const ZollChairreScreen({super.key, required this.patientData});
  @override
  State<ZollChairreScreen> createState() => _ZollChairreScreenState();
}

class _ZollChairreScreenState extends State<ZollChairreScreen> {
  PatientData get patientData => widget.patientData;

  void onChanged() {
    if (mounted) setState(() {});
  }

  static const _rows = [
    ['3/16"', '4.7625 mm', '14.3 Ch'],
    ['1/4"',  '6.35 mm',   '19.1 Ch'],
    ['3/8"',  '9.525 mm',  '28.6 Ch'],
    ['1/2"',  '12.7 mm',   '38.1 Ch'],
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 8),
          Text(t('zoll_title_diameter'),
              style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ReferenceTable(
            headers: [t('zoll_col_size'), t('zoll_col_diameter'), t('zoll_col_charriere')],
            rows: _rows,
            fontSize: 14,
          ),
          const SizedBox(height: 20),
          Text(t('zoll_converter_title'),
              style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          InputCard(label: t('zoll_ch_to_mm'), unit: 'Ch', value: patientData.chInput,
              range: Ranges.ch,
              onChanged: (v) { patientData.chInput = v; onChanged(); }),
          ResultCard(label: t('zoll_result_mm'), unit: 'mm', value: patientData.chToMm, decimals: 4,
              missingInputs: patientData.chInput == null ? [t('zoll_ch_to_mm')] : const [],
              steps: charriereSteps(patientData, toMm: true)),
          InputCard(label: t('zoll_mm_to_ch'), unit: 'mm', value: patientData.mmInput,
              range: Ranges.mm,
              onChanged: (v) { patientData.mmInput = v; onChanged(); }),
          ResultCard(label: t('zoll_result_ch'), unit: 'Ch', value: patientData.mmToCh, decimals: 1,
              missingInputs: patientData.mmInput == null ? [t('zoll_mm_to_ch')] : const [],
              steps: charriereSteps(patientData, toMm: false)),
          const SizedBox(height: 16),
          PdfExportButton(
            filename: 'zoll_charriere',
            tabTitleKey: 'tab_zoll',
            buildSections: () => buildZollPdfSections(patientData),
          ),
          SourceButton(refs: [AppSources.oldeen2020]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildZollPdfSections(PatientData pd) => [
  PdfSection(title: t('pdf_inputs'), rows: [
    PdfRow.numeric(label: t('zoll_ch_to_mm'), value: pd.chInput, unit: 'Ch', decimals: 1),
    PdfRow.numeric(label: t('zoll_mm_to_ch'), value: pd.mmInput, unit: 'mm', decimals: 2),
  ]),
  PdfSection(title: t('pdf_results'), rows: [
    PdfRow.numeric(label: t('zoll_result_mm'), value: pd.chToMm, unit: 'mm', decimals: 4),
    PdfRow.numeric(label: t('zoll_result_ch'), value: pd.mmToCh, unit: 'Ch', decimals: 1),
  ]),
];
