import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../i18n/glossary.dart';
import '../utils/line_breaks.dart';
import '../widgets/common.dart';
import '../widgets/reference_table.dart';

Future<void> showGlossary(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const GlossaryScreen()));

/// List of abbreviations with a filter field. Data: i18n/glossary.dart.
class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});
  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String _query = '';

  static const _abbrStyle =
      TextStyle(color: kGold, fontSize: 15, fontWeight: FontWeight.bold);

  static const _termStyle = TextStyle(fontSize: 14, height: 1.35);

  /// Width of the column with the abbreviations: that of the longest one.
  /// Null where the longest word of the explanations ("Sauerstoffgehalts-
  /// differenz") has no room next to it; the explanation then goes below its
  /// abbreviation. Measured over all entries, not the filtered ones, so the
  /// layout does not jump while typing.
  double? _abbrWidth(BuildContext context, AppLocale locale, double rowWidth) {
    final abbr = [
      for (final e in kGlossary) measureText(context, tidyBreaks(e.abbr(locale)), _abbrStyle),
    ].reduce(math.max);
    final word = [
      for (final e in kGlossary)
        for (final w in unbreakableParts(tidyBreaks(e.term(locale))))
          measureText(context, w, _termStyle),
    ].reduce(math.max);
    return abbr + _gap + word <= rowWidth ? abbr : null;
  }

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final locale = LocaleNotifier.instance.current;
    final entries = glossaryFor(locale, _query);
    return Scaffold(
      appBar: AppBar(title: Text(t('glossary_title'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                onChanged: (s) => setState(() => _query = s),
                style: TextStyle(color: kText, fontSize: 15),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.filter_list, color: kTextMuted),
                  hintText: t('glossary_filter'),
                  hintStyle: TextStyle(color: kTextMuted),
                  filled: true,
                  fillColor: kCardColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text(t('glossary_empty'), style: TextStyle(color: kTextMuted)))
                  : LayoutBuilder(builder: (context, box) {
                      final abbrWidth = _abbrWidth(context, locale, box.maxWidth - 32);
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => Divider(color: kDivider, height: 1),
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          child: _entry(entries[i], locale, abbrWidth),
                        ),
                      );
                    }),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _entry(GlossaryEntry entry, AppLocale locale, double? abbrWidth) {
    final abbr = Text(tidyBreaks(entry.abbr(locale)), style: _abbrStyle);
    final term = Text(tidyBreaks(entry.term(locale)),
        style: TextStyle(color: kText).merge(_termStyle));
    if (abbrWidth == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        abbr,
        const SizedBox(height: 2),
        term,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: abbrWidth, child: abbr),
      const SizedBox(width: _gap),
      Expanded(child: term),
    ]);
  }
}
