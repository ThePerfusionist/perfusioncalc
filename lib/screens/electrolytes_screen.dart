import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/unit_cards.dart';
import '../models/patient_data.dart';
import '../models/ranges.dart';
import '../models/unit_settings.dart';
import '../i18n/app_strings.dart';
import '../utils/pdf_export.dart';

class ElectrolytesScreen extends StatefulWidget {
  final PatientData patientData;
  const ElectrolytesScreen({super.key, required this.patientData});
  @override
  State<ElectrolytesScreen> createState() => _ElectrolytesScreenState();
}

class _ElectrolytesScreenState extends State<ElectrolytesScreen>
    with RebuildOnUnitChange {
  PatientData get patientData => widget.patientData;

  /// Local rebuild: updates only this screen, not the whole MainScreen.
  void onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Helper lists per formula - collect the missing required inputs.
    // If even one is missing, "—" is shown instead of a number.
    List<String> missing(List<({Object? v, String label})> fields) =>
        fields.where((f) => f.v == null).map((f) => f.label).toList();

    final hWeight  = (v: patientData.bodyWeightElec, label: t('bsa_body_weight'));
    final hNaIst   = (v: patientData.natriumIst,     label: t('elec_sodium_current'));
    final hNaSoll  = (v: patientData.natriumSoll,    label: t('elec_sodium_target'));
    final hKIst    = (v: patientData.kaliumIst,      label: t('elec_potassium_current'));
    final hKSoll   = (v: patientData.kaliumSoll,     label: t('elec_potassium_target'));
    final hCaIst   = (v: patientData.calziumIst,     label: t('elec_calcium_current'));
    final hCaSoll  = (v: patientData.calziumSoll,    label: t('elec_calcium_target'));
    final hBE      = (v: patientData.baseExcess,     label: t('elec_base_excess'));

    return SingleChildScrollView(
      child: Column(children: [
        const SizedBox(height: 8),
        InputCard(label: t('bsa_body_weight'), unit: 'kg', value: patientData.bodyWeightElec,
            range: Ranges.weight,
            onChanged: (v) { patientData.bodyWeightElec = v; onChanged(); }),
        SectionHeader(t('elec_section_sodium')),
        InputCard(label: t('elec_sodium_current'), unit: 'mmol/l', value: patientData.natriumIst,
            range: Ranges.natrium,
            onChanged: (v) { patientData.natriumIst = v; onChanged(); }),
        InputCard(label: t('elec_sodium_target'), unit: 'mmol/l', value: patientData.natriumSoll,
            range: Ranges.natrium,
            onChanged: (v) { patientData.natriumSoll = v; patientData.natriumSollTouched = true; onChanged(); }),
        ResultCard(label: t('elec_sodium_need'), unit: 'ml NaCl 10%', value: patientData.natriumBedarf,
            missingInputs: missing([hWeight, hNaIst, hNaSoll])),
        SectionHeader(t('elec_section_potassium')),
        InputCard(label: t('elec_potassium_current'), unit: 'mmol/l', value: patientData.kaliumIst,
            range: Ranges.kalium,
            onChanged: (v) { patientData.kaliumIst = v; onChanged(); }),
        InputCard(label: t('elec_potassium_target'), unit: 'mmol/l', value: patientData.kaliumSoll,
            range: Ranges.kalium,
            onChanged: (v) { patientData.kaliumSoll = v; patientData.kaliumSollTouched = true; onChanged(); }),
        ResultCard(label: t('elec_potassium_need'), unit: 'ml KCl 7,45%', value: patientData.kaliumBedarf,
            missingInputs: missing([hWeight, hKIst, hKSoll])),
        SectionHeader(t('elec_section_calcium')),
        UnitInputCard(kind: UnitKind.calcium, label: t('elec_calcium_current'), value: patientData.calziumIst,
            range: Ranges.calzium,
            onChanged: (v) { patientData.calziumIst = v; onChanged(); }),
        UnitInputCard(kind: UnitKind.calcium, label: t('elec_calcium_target'), value: patientData.calziumSoll,
            range: Ranges.calzium,
            onChanged: (v) { patientData.calziumSoll = v; patientData.calziumSollTouched = true; onChanged(); }),
        ResultCard(label: t('elec_calcium_need'), unit: 'ml Ca.gluc. 10%', value: patientData.calziumBedarf,
            missingInputs: missing([hWeight, hCaIst, hCaSoll])),
        SectionHeader(t('elec_section_buffer')),
        InputCard(label: t('elec_base_excess'), unit: 'mmol/l', value: patientData.baseExcess,
            range: Ranges.baseExcess,
            onChanged: (v) { patientData.baseExcess = v; onChanged(); }),
        ResultCard(label: 'NaBic 8,4%', unit: 'ml', value: patientData.nabic,
            missingInputs: missing([hWeight, hBE])),
        ResultCard(label: 'TRIS 36,34%', unit: 'ml', value: patientData.tris,
            missingInputs: missing([hWeight, hBE])),
        const SizedBox(height: 8),
        PdfExportButton(
          filename: 'electrolytes',
          tabTitleKey: 'tab_electrolytes',
          buildSections: () => buildElectrolytesPdfSections(patientData),
        ),
        SourceButton(refs: [
          AppSources.mellemgaardAstrup1960,
          AppSources.nahas1959,
          AppSources.adrogueMadias2000,
        ]),
        const SizedBox(height: 16),
      ]),
    );
  }
}

// ── PDF sections (extracted, for the single-tab export and the combined report) ─
List<PdfSection> buildElectrolytesPdfSections(PatientData pd) => [
  PdfSection(title: t('pdf_inputs'), rows: [
    PdfRow.numeric(label: t('bsa_body_weight'),       value: pd.bodyWeightElec, unit: 'kg'),
    PdfRow.numeric(label: t('elec_sodium_current'),   value: pd.natriumIst,     unit: 'mmol/l'),
    PdfRow.numeric(label: t('elec_sodium_target'),
        value: pd.natriumSollTouched ? pd.natriumSoll : null, unit: 'mmol/l'),
    PdfRow.numeric(label: t('elec_potassium_current'),value: pd.kaliumIst,      unit: 'mmol/l'),
    PdfRow.numeric(label: t('elec_potassium_target'),
        value: pd.kaliumSollTouched ? pd.kaliumSoll : null, unit: 'mmol/l'),
    PdfRow.quantity(kind: UnitKind.calcium, label: t('elec_calcium_current'), value: pd.calziumIst),
    PdfRow.quantity(kind: UnitKind.calcium, label: t('elec_calcium_target'),
        value: pd.calziumSollTouched ? pd.calziumSoll : null),
    // BE 0 is a normal, entered finding - not a missing input.
    PdfRow.numeric(label: t('elec_base_excess'),      value: pd.baseExcess,     unit: 'mmol/l', zeroIsValid: true),
  ]),
  // resultIf + zeroIsValid: here a 0 is a result, not a missing input. If
  // the base excess is 0 — i.e. normal — the correct answer is "0 ml NaBic,
  // no correction needed"; the PDF printed "—" for that while the ResultCard
  // next to it showed 0.0. The same applies when an electrolyte's current
  // and target values are equal.
  PdfSection(title: t('pdf_results'), rows: [
    PdfRow.numeric(label: t('elec_sodium_need'),
        value: resultIf([pd.bodyWeightElec, pd.natriumIst, pd.natriumSoll], pd.natriumBedarf),
        unit: 'ml NaCl 10%',     decimals: 1, zeroIsValid: true),
    PdfRow.numeric(label: t('elec_potassium_need'),
        value: resultIf([pd.bodyWeightElec, pd.kaliumIst, pd.kaliumSoll], pd.kaliumBedarf),
        unit: 'ml KCl 7,45%',    decimals: 1, zeroIsValid: true),
    PdfRow.numeric(label: t('elec_calcium_need'),
        value: resultIf([pd.bodyWeightElec, pd.calziumIst, pd.calziumSoll], pd.calziumBedarf),
        unit: 'ml Ca.gluc. 10%', decimals: 1, zeroIsValid: true),
    PdfRow.numeric(label: 'NaBic 8,4%',
        value: resultIf([pd.bodyWeightElec, pd.baseExcess], pd.nabic),
        unit: 'ml',              decimals: 1, zeroIsValid: true),
    PdfRow.numeric(label: 'TRIS 36,34%',
        value: resultIf([pd.bodyWeightElec, pd.baseExcess], pd.tris),
        unit: 'ml',              decimals: 1, zeroIsValid: true),
  ]),
];
