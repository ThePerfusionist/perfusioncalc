// Example patient
// ===============
// Fills the inputs of ONE tab with a fictitious case, started from the "?"
// help of that tab (v0.4.49), so a new user sees at once what the tab
// calculates.
//
// SAFETY RULES - example numbers must never pass for a real case:
//   - Before filling, the previous inputs are kept; removing the example
//     puts them back.
//   - Removing looks at every field individually: a value the user has typed
//     over the example in the meantime stays, a field still holding the
//     example value never does.
//   - While an example is active, a banner stays on the tab (widgets/
//     tab_help.dart) and the tab title in every PDF is marked.
//   - Nothing is persisted. An example is gone after a restart, and the
//     Calafiore syringe - a persisted institutional setting - is only
//     overlaid, never written (CardioplegiaSettings.setExampleSyringe).
//   - Settings with a default (cardiac index, electrolyte targets, mixing
//     ratio, RBC haematocrit), the dose number and the re-dose timer are
//     not touched.
//
// The numbers are illustrative inputs, not reference values or
// recommendations. A test keeps each of them inside the plausibility range
// of its field.

import 'package:flutter/foundation.dart';

import '../i18n/app_strings.dart';
import 'bga_model.dart';
import 'calafiore_syringe.dart';
import 'cardioplegia_settings.dart';
import 'patient_data.dart';

/// One input: its example value (null = has to be empty for the example to
/// work, e.g. the CI when the CO is given) and access to the live value.
class ExampleField {
  final double? example;
  final double? Function() read;
  final void Function(double?) write;
  const ExampleField(this.example, this.read, this.write);
}

class ExampleCase extends ChangeNotifier {
  static final ExampleCase instance = ExampleCase._();
  ExampleCase._();

  /// Institutional example quoted on the cardioplegia tab: 40 ml KCl 14.9 %
  /// (2 mmol/ml) + 10 ml MgSO4 500 mg/ml (2 mmol/ml).
  static const CalafioreSyringe kSyringe = CalafioreSyringe(
      kclVolume: 40, kclStockConc: 2, mgVolume: 10, mgStockConc: 2);

  Map<String, List<ExampleField>> _fields = const {};

  /// Inputs as they were before the example, per active tab.
  final Map<String, List<double?>> _previous = {};

  /// Called by MainScreen, which owns both models.
  void attach(PatientData pd, BgaModel bga) {
    _previous.clear();
    _fields = fieldsFor(pd, bga);
  }

  void detach() {
    _previous.clear();
    _fields = const {};
    CardioplegiaSettings.instance.setExampleSyringe(null);
  }

  /// Whether [tabKey] has inputs an example could fill.
  bool isAvailable(String tabKey) => _fields.containsKey(tabKey);

  bool isActive(String tabKey) => _previous.containsKey(tabKey);

  void apply(String tabKey) {
    final fields = _fields[tabKey];
    if (fields == null || isActive(tabKey)) return;
    _previous[tabKey] = [for (final f in fields) f.read()];
    for (final f in fields) {
      f.write(f.example);
    }
    if (tabKey == 'tab_cardioplegia') {
      // Without a syringe the Perfusor rate stays empty. The user's own one
      // takes precedence if it is usable.
      final own = CardioplegiaSettings.instance.calafioreSyringe;
      if (own.resultingKConc <= 0) {
        CardioplegiaSettings.instance.setExampleSyringe(kSyringe);
      }
    }
    notifyListeners();
  }

  void remove(String tabKey) {
    final previous = _previous.remove(tabKey);
    final fields = _fields[tabKey];
    if (previous == null || fields == null) return;
    for (var i = 0; i < fields.length; i++) {
      // Still the example value -> back to what was there before. Anything
      // else was entered by the user and stays.
      if (fields[i].read() == fields[i].example) fields[i].write(previous[i]);
    }
    if (tabKey == 'tab_cardioplegia') {
      CardioplegiaSettings.instance.setExampleSyringe(null);
    }
    notifyListeners();
  }

  /// Tab title for a PDF, marked while the tab holds example values.
  String reportTitle(String tabKey) => isActive(tabKey)
      ? '${t(tabKey)} – ${t('example_pdf_mark')}'
      : t(tabKey);

  @visibleForTesting
  static Map<String, List<ExampleField>> fieldsFor(PatientData pd, BgaModel bga) => {
        'tab_bsa': [
          ExampleField(175, () => pd.height, (v) => pd.height = v),
          ExampleField(80, () => pd.weight, (v) => pd.weight = v),
          ExampleField(13.5, () => pd.currentHb, (v) => pd.currentHb = v),
          ExampleField(40, () => pd.currentHct, (v) => pd.currentHct = v),
          ExampleField(1400, () => pd.primingVolume, (v) => pd.primingVolume = v),
        ],
        'tab_o2': [
          ExampleField(4.7, () => pd.hzv, (v) => pd.hzv = v),
          ExampleField(null, () => pd.cardiacIndex, (v) => pd.cardiacIndex = v),
          ExampleField(1.96, () => pd.kof, (v) => pd.kof = v),
          ExampleField(200, () => pd.paO2, (v) => pd.paO2 = v),
          ExampleField(99, () => pd.saO2, (v) => pd.saO2 = v),
          ExampleField(10, () => pd.artHb, (v) => pd.artHb = v),
          ExampleField(38, () => pd.pvO2, (v) => pd.pvO2 = v),
          ExampleField(70, () => pd.svO2, (v) => pd.svO2 = v),
          ExampleField(10, () => pd.venHb, (v) => pd.venHb = v),
        ],
        'tab_hypothermia': [
          ExampleField(28, () => bga.temp, (v) => bga.temp = v),
          ExampleField(200, () => bga.paO2, (v) => bga.paO2 = v),
          ExampleField(40, () => bga.paCO2, (v) => bga.paCO2 = v),
          ExampleField(7.4, () => bga.pH, (v) => bga.pH = v),
        ],
        // All three visible protocols, so switching between them shows a
        // filled screen each time.
        'tab_cardioplegia': [
          ExampleField(200, () => pd.cardioplegiaCalafioreFlow,
              (v) => pd.cardioplegiaCalafioreFlow = v),
          ExampleField(4.5, () => pd.cardioplegiaCalafioreSerumK,
              (v) => pd.cardioplegiaCalafioreSerumK = v),
          ExampleField(250, () => pd.cardioplegiaBretschneiderFlow,
              (v) => pd.cardioplegiaBretschneiderFlow = v),
          ExampleField(7, () => pd.cardioplegiaBretschneiderTime,
              (v) => pd.cardioplegiaBretschneiderTime = v),
          ExampleField(800, () => pd.cardioplegiaDelNidoCrystalloid,
              (v) => pd.cardioplegiaDelNidoCrystalloid = v),
          ExampleField(250, () => pd.cardioplegiaDelNidoPumpFlow,
              (v) => pd.cardioplegiaDelNidoPumpFlow = v),
          ExampleField(80, () => pd.cardioplegiaWeight,
              (v) => pd.cardioplegiaWeight = v),
        ],
        'tab_electrolytes': [
          ExampleField(80, () => pd.bodyWeightElec, (v) => pd.bodyWeightElec = v),
          ExampleField(125, () => pd.natriumIst, (v) => pd.natriumIst = v),
          ExampleField(3.8, () => pd.kaliumIst, (v) => pd.kaliumIst = v),
          ExampleField(1, () => pd.calziumIst, (v) => pd.calziumIst = v),
          ExampleField(-4, () => pd.baseExcess, (v) => pd.baseExcess = v),
        ],
        // The Hct pair; the Hb pair has to be empty (one metric at a time).
        'tab_ultrafiltration': [
          ExampleField(6200, () => pd.ufCurrentVolume, (v) => pd.ufCurrentVolume = v),
          ExampleField(25, () => pd.ufCurrentHct, (v) => pd.ufCurrentHct = v),
          ExampleField(30, () => pd.ufTargetHct, (v) => pd.ufTargetHct = v),
          ExampleField(null, () => pd.ufCurrentHb, (v) => pd.ufCurrentHb = v),
          ExampleField(null, () => pd.ufTargetHb, (v) => pd.ufTargetHb = v),
        ],
        'tab_resistances': [
          ExampleField(5, () => pd.hzvRes, (v) => pd.hzvRes = v),
          ExampleField(70, () => pd.map, (v) => pd.map = v),
          ExampleField(5, () => pd.cvp, (v) => pd.cvp = v),
          ExampleField(20, () => pd.pap, (v) => pd.pap = v),
          ExampleField(10, () => pd.lap, (v) => pd.lap = v),
        ],
        // An infant - the only tab where the example is not the adult.
        'tab_pediatric': [
          ExampleField(5, () => pd.pediatricWeight, (v) => pd.pediatricWeight = v),
          ExampleField(2, () => pd.desiredHbIncrease, (v) => pd.desiredHbIncrease = v),
        ],
        'tab_tube_volume': [
          ExampleField(150, () => pd.tubeLength, (v) => pd.tubeLength = v),
        ],
        'tab_zoll': [
          ExampleField(21, () => pd.chInput, (v) => pd.chInput = v),
          ExampleField(8, () => pd.mmInput, (v) => pd.mmInput = v),
        ],
      };
}
