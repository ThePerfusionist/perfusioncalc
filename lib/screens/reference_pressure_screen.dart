import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../widgets/reference_table.dart';
import '../i18n/app_strings.dart';
import '../utils/line_breaks.dart';

/// One row of the reference table: label, typical value, normal range.
typedef RefRow = ({String label, String typical, String range});

/// One section of the reference table.
typedef RefSection = ({String title, List<RefRow> rows});

class ReferencePressureScreen extends StatelessWidget {
  const ReferencePressureScreen({super.key});

  // Records instead of Map<String, dynamic> (self-audit v0.4.12): the
  // previous accesses needed `s['rows'] as List<List<String>>` and
  // `s['title'] as String`, and the columns were addressed via
  // r[0]/r[1]/r[2]. A typo in a key, or a row with too few columns, would
  // only have surfaced at runtime — in a table of clinical reference values
  // that nobody recalculates, because it is only ever displayed. Same
  // conversion as for MainScreen.kTabs.
  //
  // Still a method rather than a constant: the labels come from t() and have
  // to be resolved again on every language switch.
  List<RefSection> _sections() => [
    (
      title: t('ref_section_arterial'),
      rows: [
        (label: t('ref_systolic'), typical: '130 mmHg', range: '90 – 140 mmHg'),
        (label: t('ref_diastolic'), typical: '70 mmHg', range: '60 – 90 mmHg'),
        (label: t('ref_mean'), typical: '85 mmHg', range: '70 – 105 mmHg'),
      ],
    ),
    (
      title: t('ref_section_lv'),
      rows: [
        (label: t('ref_systolic'), typical: '130 mmHg', range: '90 – 140 mmHg'),
        (label: t('ref_diastolic'), typical: '7 mmHg', range: '4 – 12 mmHg'),
      ],
    ),
    (
      title: t('ref_section_la'),
      rows: [(label: t('ref_mean'), typical: '8 mmHg', range: '2 – 12 mmHg')],
    ),
    (
      title: t('ref_section_ra'),
      rows: [(label: t('ref_mean'), typical: '4 mmHg', range: '0 – 8 mmHg')],
    ),
    (
      title: t('ref_section_rv'),
      rows: [
        (label: t('ref_systolic'), typical: '24 mmHg', range: '15 – 28 mmHg'),
        (label: t('ref_diastolic'), typical: '4 mmHg', range: '0 – 8 mmHg'),
      ],
    ),
    (
      title: t('ref_section_pcwp'),
      rows: [(label: t('ref_mean'), typical: '9 mmHg', range: '6 – 18 mmHg')],
    ),
    (
      title: t('ref_section_pap'),
      rows: [
        (label: t('ref_systolic'), typical: '24 mmHg', range: '15 – 28 mmHg'),
        (label: t('ref_diastolic'), typical: '10 mmHg', range: '5 – 16 mmHg'),
        (label: t('ref_mean'), typical: '16 mmHg', range: '10 – 22 mmHg'),
      ],
    ),
    (
      title: t('ref_section_cvp'),
      rows: [
        // mmHg only, like the rest of the table (maintainer request,
        // v0.4.49). The former row "2 – 8 cmH2O" was this same range in the
        // other unit (1 mmHg = 1.36 cmH2O).
        (label: t('ref_spontaneous'), typical: '', range: '1 – 6 mmHg'),
      ],
    ),
  ];

  static const _headerStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.bold);
  static const _labelStyle =
      TextStyle(color: kGold, fontSize: 13, fontWeight: FontWeight.w600);
  static const _valueStyle = TextStyle(fontSize: 13);

  @override
  Widget build(BuildContext context) {
    final sections = _sections();
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(t('ref_title_main'),
                style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, box) {
              // One set of column widths for all cards, so the values line up
              // from card to card. 2: the border of the cards.
              final rows = [for (final s in sections) ...s.rows];
              FitColumn column(String header, TextStyle style, String Function(RefRow) text) => (
                    header: (text: header, style: _headerStyle),
                    cells: [for (final r in rows) (text: tidyBreaks(text(r)), style: style)],
                  );
              final fit = fitColumns(context, maxWidth: box.maxWidth - 2, columns: [
                column('', _labelStyle, (r) => r.label),
                column(t('ref_col_normal'), _valueStyle, (r) => r.typical),
                column(t('ref_col_range'), _valueStyle, (r) => r.range),
              ]);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
                  child: _row(fit, ['', t('ref_col_normal'), t('ref_col_range')],
                      [_labelStyle, _headerStyle, _headerStyle], vertical: 0),
                ),
                const SizedBox(height: 4),
                for (final s in sections) _sectionCard(s, fit),
              ]);
            }),
            SourceButton(refs: [
              AppSources.barrettBoyes,
              AppSources.skimming,
            ]),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _row(ColumnFit fit, List<String> texts, List<TextStyle> styles,
          {required double vertical}) =>
      Row(children: [
        for (var c = 0; c < texts.length; c++)
          SizedBox(
            width: fit.widths[c],
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: fit.padding, vertical: vertical),
              child: Text(fit.textFor(c, tidyBreaks(texts[c])),
                  style: TextStyle(color: kText).merge(fit.styleFor(styles[c]))),
            ),
          ),
      ]);

  Widget _sectionCard(RefSection s, ColumnFit fit) {
    final rows = s.rows;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kSurfaceWash),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: fit.padding, vertical: 10),
          decoration:  BoxDecoration(
            color: kTableHeaderBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Text(s.title,
              style: const TextStyle(color: kGold, fontSize: 14, fontWeight: FontWeight.bold)),
        ),
        ...rows.asMap().entries.map((e) {
          final i = e.key;
          final r = e.value;
          final isLast = i == rows.length - 1;
          return Container(
            decoration: BoxDecoration(
              color: i.isOdd ? kRowStripeA : kRowStripeB,
              borderRadius: isLast
                  ? const BorderRadius.vertical(bottom: Radius.circular(12))
                  : BorderRadius.zero,
              border: isLast
                  ? null
                  : Border(bottom: BorderSide(color: kText.withValues(alpha: 0.07))),
            ),
            child: _row(fit, [r.label, r.typical, r.range],
                const [_labelStyle, _valueStyle, _valueStyle], vertical: 11),
          );
        }),
      ]),
    );
  }
}
