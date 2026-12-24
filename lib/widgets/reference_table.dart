import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../utils/line_breaks.dart';
import 'common.dart';

// ── Reference table with fitted columns (v0.4.52) ─────────────────────────────
//
// The small reference tables were Rows of Expanded cells with fixed flex
// factors. The factors knew nothing about the content: on a phone the column
// "Kreisl.-Stillstand" was a few pixels too narrow and Flutter put the last
// letter on a line of its own, while the column next to it had room to spare.
//
// Here the columns get their width from their entries:
//
// * Every column is at least as wide as its longest word, so no word is ever
//   split.
// * What is left goes to the entries first (one line each), then to the
//   headers, then to all columns alike.
// * A value that still does not fit wraps at its space, and then every value
//   of that column does, so the rows look alike.
// * Only when even the longest words do not fit side by side (small phone
//   plus large text) does the font of the table shrink, just as far as needed.
//
// For tables with more columns than a phone can show see FrozenColumnTable.

/// One entry to be measured.
typedef FitCell = ({String text, TextStyle style});

/// One column: its header, and its entries.
typedef FitColumn = ({FitCell header, List<FitCell> cells});

/// Column widths found by [fitColumns].
class ColumnFit {
  /// Including the padding on both sides.
  final List<double> widths;

  /// Columns whose values wrap at every space.
  final List<bool> stacked;

  /// Horizontal padding of a cell.
  final double padding;

  /// Factor for all font sizes, 1 unless the words do not fit otherwise.
  final double fontScale;

  const ColumnFit(this.widths, this.stacked, this.padding, this.fontScale);

  /// [cell] as it has to be drawn in column [c].
  String textFor(int c, String cell) => stacked[c] ? cell.replaceAll(' ', '\n') : cell;

  TextStyle styleFor(TextStyle style) =>
      fontScale == 1 ? style : style.copyWith(fontSize: style.fontSize! * fontScale);
}

/// Width of [text] on one line.
double measureText(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  // Rounded up, so that rounding alone can never cause a wrap.
  return width.ceilToDouble() + 1;
}

/// The parts of [text] between its possible line breaks: spaces, and hyphens
/// inside a word. The other candidates are taken care of by [tidyBreaks],
/// which therefore has to come first.
Iterable<String> unbreakableParts(String text) => text
    .split(RegExp(r'[ \n\u200b]|(?<=\S-)(?=[A-Za-zÄÖÜäöü])'))
    .where((w) => w.isNotEmpty);

ColumnFit fitColumns(BuildContext context,
    {required double maxWidth, required List<FitColumn> columns}) {
  const wide = 12.0, narrow = 8.0;
  final n = columns.length;

  var scale = 1.0;
  // The loop is for text scalers that are not linear (Android 14 and later):
  // half the font size is not exactly half the width there.
  for (var attempt = 0; ; attempt++) {
    double width(FitCell c, String text) => measureText(
        context, text, c.style.copyWith(fontSize: c.style.fontSize! * scale));
    double longestWord(FitCell c) =>
        unbreakableParts(c.text).map((w) => width(c, w)).fold(0.0, math.max);

    final least = <double>[], body = <double>[], full = <double>[];
    for (final col in columns) {
      least.add([col.header, ...col.cells].map(longestWord).fold(0.0, math.max));
      body.add(col.cells.map((c) => width(c, c.text)).fold(least.last, math.max));
      full.add(math.max(body.last, width(col.header, col.header.text)));
    }
    double sum(List<double> v) => v.fold(0, (a, b) => a + b);

    ColumnFit spread(List<double> text, double padding, List<bool> stacked) {
      final extra = math.max(0.0, maxWidth - sum(text) - 2 * padding * n) / n;
      return ColumnFit([for (final w in text) w + 2 * padding + extra], stacked, padding, scale);
    }

    final none = List.filled(n, false);
    // Everything on one line.
    for (final padding in const [wide, narrow]) {
      if (sum(full) + 2 * padding * n <= maxWidth) return spread(full, padding, none);
    }

    final available = maxWidth - 2 * narrow * n;
    if (sum(least) > available && attempt < 5) {
      scale *= math.min(0.98, available / sum(least));
      continue;
    }

    // Longest words first, then whatever can still go on one line — the
    // columns that need least first, so that as many as possible do.
    final text = [...least];
    var left = available - sum(least);
    List<int> byNeed(List<double> goal) => List.generate(n, (i) => i)
      ..sort((a, b) => (goal[a] - text[a]).compareTo(goal[b] - text[b]));
    final stacked = [...none];
    for (final i in byNeed(body)) {
      final need = body[i] - text[i];
      if (need <= left) {
        text[i] += need;
        left -= need;
      } else {
        // The first column holds names, not values: those wrap where needed.
        stacked[i] = i > 0;
      }
    }
    for (final i in byNeed(full)) {
      final need = full[i] - text[i];
      if (need > 0 && need <= left) {
        text[i] += need;
        left -= need;
      }
    }
    return spread(text, narrow, stacked);
  }
}

class ReferenceTable extends StatelessWidget {
  final List<String> headers;

  /// Each row has headers.length entries; the first one is the row's name.
  /// An ordinary space in an entry is a place where it may wrap; pass
  /// [unbreakable] text where it must not.
  final List<List<String>> rows;

  final double fontSize;

  /// Colour and weight of single entries. The first column is gold and bold
  /// by itself.
  final TextStyle? Function(int row, int column)? styleOf;

  /// Small print below the last row.
  final String? footnote;

  const ReferenceTable({
    super.key,
    required this.headers,
    required this.rows,
    this.fontSize = 13,
    this.styleOf,
    this.footnote,
  });

  static const _headerStyle =
      TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 13);

  TextStyle _cellStyle(int row, int column) => (column == 0
          ? TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: fontSize)
          : TextStyle(color: kText, fontWeight: FontWeight.normal, fontSize: fontSize))
      .merge(styleOf?.call(row, column));

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: kCardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kDivider),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, box) => _table(context, box.maxWidth)),
            if (footnote != null)
              Container(
                color: kRowStripeB,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                child: Text(tidyBreaks(footnote!),
                    style: TextStyle(color: kTextGhost, fontSize: 10)),
              ),
          ]),
        ),
      );

  Widget _table(BuildContext context, double maxWidth) {
    final head = [for (final h in headers) tidyBreaks(h)];
    final body = [for (final r in rows) [for (final c in r) tidyBreaks(c)]];
    final fit = fitColumns(context, maxWidth: maxWidth, columns: [
      for (var c = 0; c < head.length; c++)
        (
          header: (text: head[c], style: _headerStyle),
          cells: [
            for (var r = 0; r < body.length; r++) (text: body[r][c], style: _cellStyle(r, c)),
          ],
        ),
    ]);

    Widget cell(String text, TextStyle style, double vertical) => Padding(
          padding: EdgeInsets.symmetric(horizontal: fit.padding, vertical: vertical),
          child: Text(text, style: fit.styleFor(style)),
        );

    return Table(
      columnWidths: {
        for (var c = 0; c < head.length; c++) c: FixedColumnWidth(fit.widths[c]),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(color: kTableHeaderBg),
          children: [for (final h in head) cell(h, _headerStyle, 11)],
        ),
        for (var r = 0; r < body.length; r++)
          TableRow(
            decoration: BoxDecoration(
              color: r.isOdd ? kRowStripeA : kRowStripeB,
              border: r == body.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: kSurfaceWash)),
            ),
            children: [
              for (var c = 0; c < head.length; c++)
                cell(fit.textFor(c, body[r][c]), _cellStyle(r, c), 12),
            ],
          ),
      ],
    );
  }
}
