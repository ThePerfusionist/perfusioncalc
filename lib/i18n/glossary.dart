// List of abbreviations
// =====================
// Every abbreviation the app itself uses, spelled out in both languages.
// Kept as data next to app_strings.dart rather than inside it: an entry is
// two abbreviations plus two terms, and both languages are required
// constructor arguments, so an entry with only one language does not
// compile.
//
// Scope rule: only abbreviations that appear on a screen of the app, and
// only what the letters stand for - no reference values here, those belong
// in the tabs with their sources.

import 'app_strings.dart';

class GlossaryEntry {
  /// Abbreviation as the English / German interface shows it.
  final String abbrEn, abbrDe;

  /// What it stands for.
  final String en, de;

  const GlossaryEntry(this.abbrEn, this.abbrDe, this.en, this.de);

  /// Same abbreviation in both languages.
  const GlossaryEntry.same(String abbr, this.en, this.de)
      : abbrEn = abbr,
        abbrDe = abbr;

  String abbr(AppLocale l) => l == AppLocale.de ? abbrDe : abbrEn;
  String term(AppLocale l) => l == AppLocale.de ? de : en;
}

const List<GlossaryEntry> kGlossary = [
  GlossaryEntry.same('AKI', 'Acute kidney injury', 'Akute Nierenschädigung (acute kidney injury)'),
  GlossaryEntry.same('AP', 'Arterial pressure', 'Arterieller Druck'),
  GlossaryEntry.same('BE', 'Base excess', 'Basenabweichung (base excess)'),
  GlossaryEntry.same('BGA', 'Blood gas analysis', 'Blutgasanalyse'),
  GlossaryEntry('BSA', 'KOF', 'Body surface area', 'Körperoberfläche'),
  GlossaryEntry.same('Ca-vDO₂', 'Arteriovenous oxygen content difference', 'Arteriovenöse Sauerstoffgehaltsdifferenz'),
  GlossaryEntry.same('CaO₂', 'Arterial oxygen content', 'Arterieller Sauerstoffgehalt'),
  GlossaryEntry.same('Ch', 'Charrière – 1 Ch is 1/3 mm', 'Charrière – 1 Ch entspricht 1/3 mm'),
  GlossaryEntry.same('CI', 'Cardiac index – cardiac output per m² body surface area', 'Herzindex (cardiac index) – Herzzeitvolumen pro m² Körperoberfläche'),
  GlossaryEntry('CO', 'HZV / CO', 'Cardiac output', 'Herzzeitvolumen (cardiac output)'),
  GlossaryEntry.same('CPB', 'Cardiopulmonary bypass', 'Kardiopulmonaler Bypass'),
  GlossaryEntry.same('CPL', 'Cardioplegia', 'Kardioplegie'),
  GlossaryEntry.same('CvO₂', 'Venous oxygen content', 'Venöser Sauerstoffgehalt'),
  GlossaryEntry.same('CVP', 'Central venous pressure', 'Zentralvenöser Druck (ZVD)'),
  GlossaryEntry.same('DL', 'Double lumen (cannula)', 'Doppellumen (Kanüle)'),
  GlossaryEntry.same('DO₂', 'Oxygen delivery', 'Sauerstoffangebot (oxygen delivery)'),
  GlossaryEntry.same('DO₂i', 'Oxygen delivery index – per m² body surface area', 'Sauerstoffangebots-Index – pro m² Körperoberfläche'),
  GlossaryEntry.same('ECMO', 'Extracorporeal membrane oxygenation', 'Extrakorporale Membranoxygenierung'),
  GlossaryEntry('RBC', 'EK', 'Red blood cells / red cell concentrate', 'Erythrozytenkonzentrat'),
  GlossaryEntry.same('Fr', 'French – same size as Charrière', 'French – gleiche Größe wie Charrière'),
  GlossaryEntry.same('GDP', 'Goal-directed perfusion', 'Zielgerichtete Perfusion (goal-directed perfusion)'),
  GlossaryEntry.same('Hb', 'Hemoglobin', 'Hämoglobin'),
  GlossaryEntry.same('HCO₃⁻', 'Bicarbonate', 'Bikarbonat'),
  GlossaryEntry('Hct', 'Hkt', 'Hematocrit', 'Hämatokrit'),
  GlossaryEntry.same('HTK', 'Histidine-tryptophan-ketoglutarate solution', 'Histidin-Tryptophan-Ketoglutarat-Lösung'),
  GlossaryEntry.same('KCl', 'Potassium chloride', 'Kaliumchlorid'),
  GlossaryEntry.same('LA', 'Left atrium', 'Linker Vorhof'),
  GlossaryEntry('LAD', 'LAD / RIVA', 'Left anterior descending artery', 'Ramus interventricularis anterior der linken Koronararterie'),
  GlossaryEntry.same('LAP', 'Left atrial pressure', 'Linker Vorhofdruck'),
  GlossaryEntry.same('LV', 'Left ventricle', 'Linker Ventrikel'),
  GlossaryEntry.same('MAP', 'Mean arterial pressure', 'Mittlerer arterieller Druck'),
  GlossaryEntry.same('MgSO₄', 'Magnesium sulfate', 'Magnesiumsulfat'),
  GlossaryEntry.same('MUF', 'Modified ultrafiltration', 'Modifizierte Ultrafiltration'),
  GlossaryEntry.same('NaBic', 'Sodium bicarbonate', 'Natriumbikarbonat (Natriumhydrogencarbonat)'),
  GlossaryEntry.same('O₂-ER', 'Oxygen extraction ratio', 'Sauerstoffextraktionsrate'),
  GlossaryEntry.same('PaCO₂', 'Arterial partial pressure of carbon dioxide', 'Arterieller Kohlendioxidpartialdruck'),
  GlossaryEntry.same('PaO₂', 'Arterial partial pressure of oxygen', 'Arterieller Sauerstoffpartialdruck'),
  GlossaryEntry.same('PAP', 'Pulmonary artery pressure', 'Pulmonalarterieller Druck'),
  GlossaryEntry.same('PCWP', 'Pulmonary capillary wedge pressure', 'Pulmonalkapillärer Verschlussdruck (wedge pressure)'),
  GlossaryEntry.same('PvO₂', 'Venous partial pressure of oxygen', 'Venöser Sauerstoffpartialdruck'),
  GlossaryEntry.same('PVR', 'Pulmonary vascular resistance', 'Pulmonaler Gefäßwiderstand'),
  GlossaryEntry.same('RA', 'Right atrium', 'Rechter Vorhof'),
  GlossaryEntry.same('RCT', 'Randomized controlled trial', 'Randomisierte kontrollierte Studie'),
  GlossaryEntry.same('RV', 'Right ventricle', 'Rechter Ventrikel'),
  GlossaryEntry.same('SaO₂', 'Arterial oxygen saturation', 'Arterielle Sauerstoffsättigung'),
  GlossaryEntry.same('SvO₂', 'Venous oxygen saturation', 'Venöse Sauerstoffsättigung'),
  GlossaryEntry.same('SVR', 'Systemic vascular resistance', 'Systemischer Gefäßwiderstand'),
  GlossaryEntry.same('TRIS', 'Tris(hydroxymethyl)aminomethane, a buffer', 'Tris(hydroxymethyl)aminomethan, ein Puffer'),
  GlossaryEntry.same('UF', 'Ultrafiltration', 'Ultrafiltration'),
  GlossaryEntry.same('V-A', 'Veno-arterial (ECMO)', 'Venoarteriell (ECMO)'),
  GlossaryEntry.same('V-V', 'Veno-venous (ECMO)', 'Venovenös (ECMO)'),
  GlossaryEntry.same('VO₂', 'Oxygen consumption', 'Sauerstoffverbrauch'),
  GlossaryEntry.same('VO₂i', 'Oxygen consumption index – per m² body surface area', 'Sauerstoffverbrauchs-Index – pro m² Körperoberfläche'),
  GlossaryEntry.same('WU', 'Wood unit, 1 mmHg·min/l = 80 dyn·s/cm⁵', 'Wood-Einheit, 1 mmHg·min/l = 80 dyn·s/cm⁵'),
];

/// Lower case, subscripts as plain digits, umlauts folded, separators
/// dropped - so "do2i" finds DO₂i and "va" finds V-A.
String foldForSearch(String s) => s
    .toLowerCase()
    .replaceAll('₂', '2')
    .replaceAll('₃', '3')
    .replaceAll('₄', '4')
    .replaceAll('ä', 'a')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('è', 'e')
    .replaceAll(RegExp(r'[^a-z0-9ß]'), '');

/// The entries matching [query] in language [l], alphabetically.
List<GlossaryEntry> glossaryFor(AppLocale l, [String query = '']) {
  final q = foldForSearch(query);
  final hits = [
    for (final e in kGlossary)
      if (q.isEmpty ||
          foldForSearch(e.abbr(l)).contains(q) ||
          foldForSearch(e.term(l)).contains(q))
        e,
  ];
  hits.sort((a, b) => foldForSearch(a.abbr(l)).compareTo(foldForSearch(b.abbr(l))));
  return hits;
}
