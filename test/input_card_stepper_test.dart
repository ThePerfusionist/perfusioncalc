// Widget test for the stepper buttons on InputCard
// ================================================
// The reported defect (v0.4.34): tapping + or - changed the value, and every
// result on the screen followed — but the number inside the text field kept
// showing the old one. It only caught up once the field was tapped, as if
// for manual entry.
//
// Cause: a separate `_editing` flag was set on the field's `onTap` and
// cleared only by `onEditingComplete` or `onTapOutside`. Tapping a stepper
// triggers neither — both buttons sit inside the same InputCard, so the tap
// is not "outside" the field. The flag stayed true, and didUpdateWidget
// skipped the sync it guards.
//
// The flag is gone; focus is now the only signal. The test below on typing
// is what showed that the flag was wrong in the OTHER direction as well:
// `enterText` focuses the field without firing `onTap`, so the flag stayed
// false and the reformatted text overwrote a partial entry. The same thing
// happens on web and desktop when a field is reached with the Tab key.
//
// These are the first widget tests in the project. They exist because the
// defect is invisible to a unit test: the value was always correct, only its
// rendering was not.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/models/ranges.dart';
import 'package:perfusion_calc/screens/bsa_screen.dart';
import 'package:perfusion_calc/screens/o2_delivery_screen.dart';
import 'package:perfusion_calc/widgets/common.dart';

/// Minimal host that behaves like a real screen: it holds the value and
/// rebuilds on change, exactly as the screens do via _recalc().
class _Host extends StatefulWidget {
  final double? initial;
  final Range? range;
  final double step;
  const _Host({this.initial, this.range, this.step = 0.1});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  double? value;

  @override
  void initState() {
    super.initState();
    value = widget.initial;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: InputCard(
            label: 'Weight',
            unit: 'kg',
            value: value,
            range: widget.range,
            step: widget.step,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      );
}

void main() {
  _parsing();
  _handBuiltCards();

  /// The text currently rendered inside the field.
  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  Future<void> tapPlus(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
  }

  Future<void> tapMinus(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();
  }

  testWidgets('Plus updates the displayed number', (tester) async {
    await tester.pumpWidget(const _Host(initial: 70, range: null));
    expect(fieldText(tester), '70');
    await tapPlus(tester);
    expect(fieldText(tester), '70.1');
  });

  testWidgets('Minus updates the displayed number', (tester) async {
    await tester.pumpWidget(const _Host(initial: 70));
    await tapMinus(tester);
    expect(fieldText(tester), '69.9');
  });

  testWidgets('Stepping works after the field has been tapped', (tester) async {
    // The exact reported sequence: tap into the field (which sets _editing),
    // then use the stepper. This is what used to freeze the display.
    await tester.pumpWidget(const _Host(initial: 70));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tapPlus(tester);
    expect(fieldText(tester), '70.1',
        reason: 'the field must follow the value even after being focused');
    await tapPlus(tester);
    expect(fieldText(tester), '70.2');
  });

  testWidgets('Several steps in a row accumulate', (tester) async {
    await tester.pumpWidget(const _Host(initial: 5, step: 1));
    for (var i = 0; i < 4; i++) {
      await tapPlus(tester);
    }
    expect(fieldText(tester), '9');
  });

  testWidgets('Stepping from an empty field lands on the lower bound',
      (tester) async {
    await tester.pumpWidget(_Host(initial: null, range: Ranges.weight));
    expect(fieldText(tester), '');
    await tapMinus(tester);
    expect(fieldText(tester), '0.5');
  });

  testWidgets('Typing is not disturbed by the sync', (tester) async {
    // The guard exists for a reason: while typing, writing the reformatted
    // text back would move the cursor and swallow a partial entry. "82."
    // parses as 82, so an unguarded sync would drop the trailing dot the
    // moment it is typed — and with it the chance to type "82.5".
    //
    // enterText focuses the field WITHOUT firing onTap. That is exactly the
    // case in which the old `_editing` flag stayed false and the guard did
    // not engage; on web and desktop the Tab key produces the same state.
    await tester.pumpWidget(const _Host(initial: null));
    await tester.enterText(find.byType(TextField), '8');
    await tester.pump();
    expect(fieldText(tester), '8');
    await tester.enterText(find.byType(TextField), '82.');
    await tester.pump();
    expect(fieldText(tester), '82.',
        reason: 'a partial entry must survive the rebuild');
  });

  testWidgets('Losing focus catches up on what the guard suppressed',
      (tester) async {
    // "82." is displayed while typing but the model holds 82. Once focus
    // goes away the field has to show the canonical form again, otherwise a
    // dangling dot would stay on screen for good.
    await tester.pumpWidget(const _Host(initial: null));
    await tester.enterText(find.byType(TextField), '82.');
    await tester.pump();
    expect(fieldText(tester), '82.');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(fieldText(tester), '82');
  });

  testWidgets('After losing focus the field catches up with the value',
      (tester) async {
    // The counterpart to the guard: once focus is gone it must let go,
    // otherwise a value changed elsewhere would never reach the display.
    await tester.pumpWidget(const _Host(initial: 70));
    await tester.enterText(find.byType(TextField), '80.0');
    await tester.pump();
    expect(fieldText(tester), '80.0', reason: 'still focused, so untouched');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(fieldText(tester), '80',
        reason: 'after losing focus the text is normalised from the value');
  });

  testWidgets('A step after typing continues from the typed value',
      (tester) async {
    await tester.pumpWidget(const _Host(initial: null, step: 1));
    await tester.enterText(find.byType(TextField), '80');
    await tester.pump();
    await tapPlus(tester);
    expect(fieldText(tester), '81');
  });
}

// ── Every numeric field parses the same way (v0.4.53) ─────────────────────
//
// InputCard has guarded against Infinity since v0.4.2, but the guard was a
// private method on its State. The two hand-built cards - cardiac output /
// index on the O2 tab, cardiac index on the BSA tab - parsed with a bare
// double.tryParse and had neither the length limit nor the formatter. The
// rule now lives in one place, and the cards use it.
void _parsing() {
  group('safeParseFieldNumber', () {
    test('rejects what cannot be a measured value', () {
      expect(safeParseFieldNumber(''), isNull);
      expect(safeParseFieldNumber('abc'), isNull);
      expect(safeParseFieldNumber('Infinity'), isNull);
      expect(safeParseFieldNumber('-Infinity'), isNull);
      expect(safeParseFieldNumber('NaN'), isNull);
      // Overflows to Infinity, and consists of digits only - so the
      // formatter passes it through.
      expect(double.tryParse('1${'0' * 400}'), double.infinity);
      expect(safeParseFieldNumber('1${'0' * 400}'), isNull);
      expect(safeParseFieldNumber('1000001'), isNull);
    });

    test('takes the values a field is for', () {
      expect(safeParseFieldNumber('4.7'), 4.7);
      expect(safeParseFieldNumber('4,7'), 4.7);
      expect(safeParseFieldNumber('-3'), -3);
      expect(safeParseFieldNumber('0'), 0);
      expect(safeParseFieldNumber('1000000'), 1000000);
    });
  });
}

/// The two cards that are not an InputCard. Typing "Infinity" into the
/// cardiac output used to make DO2 read "Infinity" and O2-ER "NaN" - both
/// getters guard against a null cardiac output, neither against an infinite
/// one, and PatientData._safe does not cover do2.
void _handBuiltCards() {
  group('Hand-built numeric cards reject Infinity', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await LocaleNotifier.instance.setLocale(AppLocale.en);
    });

    testWidgets('O2 tab: cardiac output', (tester) async {
      tester.view.physicalSize = const Size(400, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Everything CaO2 needs, so DO2 is calculable the moment a cardiac
      // output arrives.
      final pd = PatientData()..artHb = 10..saO2 = 99..paO2 = 200..kof = 2.0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: O2DeliveryScreen(patientData: pd))));
      await tester.pump();

      final field = find.byType(TextField).first;
      for (final text in ['Infinity', '1${'0' * 400}']) {
        await tester.enterText(field, text);
        await tester.pump();
        expect(pd.hzv, isNull, reason: 'accepted $text');
        expect(pd.do2.isFinite, isTrue);
      }

      // A real value still arrives.
      await tester.enterText(field, '4.7');
      await tester.pump();
      expect(pd.hzv, 4.7);
    });

    testWidgets('BSA tab: cardiac index', (tester) async {
      tester.view.physicalSize = const Size(400, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pd = PatientData()..height = 175..weight = 80;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: BSAScreen(patientData: pd))));
      await tester.pumpAndSettle();

      // The cardiac index is the last field on the tab.
      final field = find.byType(TextField).last;
      await tester.enterText(field, 'Infinity');
      await tester.pump();
      expect(pd.bsaCardiacIndex.isFinite, isTrue);
      // The card label carries the index, so an infinite one would read
      // "(CI Infinity)" on screen.
      expect(find.textContaining('Infinity'), findsNothing);
    });
  });
}
