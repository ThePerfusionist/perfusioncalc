// Finding texts that went through tidyBreaks (lib/utils/line_breaks.dart).
// On screen they hold no-break spaces and zero-width characters; a test
// should not have to spell those out.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [s] with ordinary spaces and without zero-width characters.
String plainText(String s) =>
    s.replaceAll('\u00a0', ' ').replaceAll(RegExp('[\ufeff\u200b]'), '');

/// Like find.text, whatever the line-break characters.
Finder findShown(String text, {bool skipOffstage = true}) => find.byWidgetPredicate(
    (w) => w is Text && w.data != null && plainText(w.data!) == plainText(text),
    description: 'text "$text"',
    skipOffstage: skipOffstage);

/// Like find.textContaining, whatever the line-break characters.
Finder findShownContaining(String text) => find.byWidgetPredicate(
    (w) => w is Text && w.data != null && plainText(w.data!).contains(plainText(text)),
    description: 'text containing "$text"');
