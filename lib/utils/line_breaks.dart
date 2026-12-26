/// Decides where a displayed text may wrap (v0.4.52).
///
/// Flutter breaks a line at every space, and also after a hyphen, a slash
/// and a dash. That separated what has to be read as one thing: "45" from
/// "min", "ml/" from "kg", "90–" from "100", "≤" from "7 kg".
///
/// [tidyBreaks] replaces nothing but white space and adds zero-width
/// characters; the visible characters stay the same.
///
/// For display only, applied where a text is handed to a Text widget. The
/// translations and the PDF keep their plain text, and what is copied from
/// the app gets it back through [withoutTidyBreaks].
library;

/// No-break space.
const _nbsp = '\u00a0';

/// Zero-width no-break space, "no break here". U+2060 is the newer character
/// for it, but Roboto has no glyph for that one, and the web version would go
/// looking for a fallback font.
const _join = '\ufeff';

/// Zero-width space, "a break is fine here".
const _allow = '\u200b';

const _units = '°C|%|mmHg|kPa|mmol|mg|kg|g|ml|l|min|mm|cm|WU|Ch|Fr';

/// The unit must end there: "5 g" but not "5 große".
const _end = r'(?![A-Za-zÄÖÜäöüß])';

final List<(RegExp, String Function(Match))> _rules = [
  // "z. B." / "e.g. 90", "max. 70", "Eq. 3", "CI 2.4"
  (RegExp(r'\bz\. B\.'), (_) => 'z.${_nbsp}B.'),
  (RegExp(r'\b(ca|max|min|approx|e\.g|z\.\u00a0B|Eq|Gl)\. (?=[\d≈])'),
      (m) => '${m[1]}.$_nbsp'),
  (RegExp(r'\bCI (?=\d)'), (_) => 'CI$_nbsp'),
  // "SVR & PVR"
  (RegExp(r' & (?=[A-Z]{2,4}\b)'), (_) => '$_nbsp&$_nbsp'),
  // "≤ 7", "> 5.0", "− 5"
  (RegExp(r'([<>≤≥≈−+]) (?=\d)'), (m) => '${m[1]}$_nbsp'),
  // "45 min", "100 %", "(20 ml/kg)". Not "120 – 200 ml/kg/min": as one piece
  // that is wider than its card on a small phone.
  (RegExp('(\\d) (?=(?:$_units)$_end)(?!ml/kg/min)'), (m) => '${m[1]}$_nbsp'),
  // "= 80 dyn·s/cm⁵". Only here: "(900–1200 dyn·s/cm⁵)" is too long for a
  // small phone and may wrap before its unit.
  (RegExp(r'(= \d+) (?=dyn)'), (m) => '${m[1]}$_nbsp'),
  // "120 – 200" and "90–100". A line may end after a dash even when a no-break
  // space follows, hence the joiner in both.
  (RegExp(r'(\d) – (?=\d)'), (m) => '${m[1]}$_nbsp–$_join$_nbsp'),
  (RegExp(r'(\d)–(?=\d)'), (m) => '${m[1]}–$_join'),
  // "ml/kg", "ml/min/m²", "mmol/h", "g/mol", "dyn·s/cm⁵", "%/°C", "mmHg / °C"
  (RegExp('(\\b(?:mmol|mmHg|kPa|mg|kg|ml|g|l|min|s)|%)/(?=(?:kg|min|h|m²|cm⁵|dl|l|ml|mol|°C)$_end)'),
      (m) => '${m[1]}/$_join'),
  (RegExp(r'(\S) / (?=°C)'), (m) => '${m[1]}$_nbsp/$_nbsp'),
  // Short abbreviations around a slash: "LAD / RIVA"
  (RegExp(r'\b(\w{1,4}) / (?=\w{1,4}\b)'), (m) => '${m[1]}$_nbsp/$_nbsp'),
  // "Hb-Anstieg", "BGA-Wert": no two-letter stub at the end of a line.
  // Longer second halves may still wrap ("KCl-" / "Konzentration").
  (RegExp(r'(?<![\p{L}\p{N}\-])([\p{L}\p{N}]{1,4})-(?=\p{L}{2,9}(?![\p{L}\-]))', unicode: true),
      (m) => '${m[1]}-$_join'),
  // "Finck 2025", "Oldeen et al. 2020", "Severinghaus 1979, Eq. 3"
  (RegExp(r' et al\. (?=(?:19|20)\d\d\b)'), (_) => '${_nbsp}et${_nbsp}al.$_nbsp'),
  (RegExp(r'(\p{L}{3,}) (?=(?:19|20)\d\d\b)', unicode: true), (m) => '${m[1]}$_nbsp'),
  (RegExp(r'(\d{4}), (?=Eq\.)'), (m) => '${m[1]},$_nbsp'),
  // A dash, a dot or an equals sign between two parts ends a line, it never
  // starts one.
  (RegExp(r'( +)([–·=])(?= )'), (m) => '${_nbsp * m[1]!.length}${m[2]}'),
  // References: "PMID: 8655699" stays together, a DOI may wrap after its
  // prefix. Without that a long one was split wherever the line was full.
  (RegExp(r'PMID: (?=\d)'), (_) => 'PMID:$_nbsp'),
  (RegExp(r'\b(10\.\d{4,5}/)(?!\u200b)'), (m) => '${m[1]}$_allow'),
  // "Tris(hydroxymethyl)aminomethane"
  (RegExp(r'\)(?=\p{Ll})', unicode: true), (_) => ')$_allow'),
];

/// [text] with its line breaks at sensible places. See the library comment.
String tidyBreaks(String text) {
  var s = text;
  for (final (pattern, replace) in _rules) {
    s = s.replaceAllMapped(pattern, replace);
  }
  return s;
}

/// The plain text back, for the clipboard: nobody wants invisible characters
/// in a DOI.
String withoutTidyBreaks(String text) =>
    text.replaceAll(_nbsp, ' ').replaceAll(_join, '').replaceAll(_allow, '');

/// [text] as a unit that never wraps, for short table entries.
String unbreakable(String text) => tidyBreaks(text).replaceAll(' ', _nbsp);
