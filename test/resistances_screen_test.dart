// Tests for the resistances tab layout
// ====================================
// SVR and PVR used to have a cardiac output field each. The tab now asks for
// it once, at the top, followed by the systemic block (MAP, CVP, SVR) and,
// after a small gap, the pulmonary block (PAP, LAP, PVR). The PDF lists the
// inputs in the same order.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/models/patient_data.dart';
import 'package:perfusion_calc/screens/resistances_screen.dart';
import 'package:perfusion_calc/widgets/common.dart';

Future<void> _pump(WidgetTester tester, PatientData pd,
    {double width = 360, double textScale = 1.0}) async {
  const height = 3000.0;
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: Size(width, height), textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: ResistancesScreen(patientData: pd)),
    ),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleNotifier.instance.setLocale(AppLocale.en);
  });

  group('Resistances tab', () {
    testWidgets('One cardiac output field, first, then MAP, CVP, SVR, PAP, LAP, PVR',
        (tester) async {
      await _pump(tester, PatientData());
      expect(tester.takeException(), isNull);
      final inputs = tester.widgetList<InputCard>(find.byType(InputCard))
          .map((c) => c.label).toList();
      expect(inputs, [t('res_co'), 'MAP', 'CVP', 'PAP', 'LAP']);
      final results = tester.widgetList<ResultCard>(find.byType(ResultCard))
          .map((c) => c.label).toList();
      expect(results, ['SVR', 'PVR']);
      // SVR sits between the systemic and the pulmonary inputs.
      double y(Finder f) => tester.getTopLeft(f).dy;
      expect(y(find.text('CVP')), lessThan(y(find.text('SVR'))));
      expect(y(find.text('SVR')), lessThan(y(find.text('PAP'))));
      expect(y(find.text('LAP')), lessThan(y(find.text('PVR'))));
    });

    testWidgets('The shared cardiac output fills both results (DE, text ×2.0)',
        (tester) async {
      await LocaleNotifier.instance.setLocale(AppLocale.de);
      await _pump(tester,
          PatientData()..hzvRes = 5..map = 80..cvp = 5..pap = 20..lap = 10,
          textScale: 2.0);
      expect(tester.takeException(), isNull);
      expect(find.text('1200'), findsOneWidget);
      expect(find.text('160'), findsOneWidget);
    });

    testWidgets('A resistance that cannot be negative says so', (tester) async {
      // PAP 10 and LAP 20 are both inside their plausibility ranges, so
      // neither field warns - but the PVR comes out at -160 dyn·s/cm⁵. The
      // tab used to print that as a result and say nothing.
      await _pump(tester, PatientData()..hzvRes = 5..map = 80..cvp = 5..pap = 10..lap = 20);
      expect(tester.takeException(), isNull);
      expect(find.text(t('res_warning_pvr')), findsOneWidget);
      // Only the affected one: SVR is fine here.
      expect(find.text(t('res_warning_svr')), findsNothing);
    });

    testWidgets('No warning while the pressures are in the usual order',
        (tester) async {
      await _pump(tester, PatientData()..hzvRes = 5..map = 80..cvp = 5..pap = 20..lap = 10);
      expect(find.text(t('res_warning_svr')), findsNothing);
      expect(find.text(t('res_warning_pvr')), findsNothing);
    });

    testWidgets('An equal pair warns too - the resistance would be zero',
        (tester) async {
      await _pump(tester, PatientData()..hzvRes = 5..map = 60..cvp = 60..pap = 20..lap = 10);
      expect(find.text(t('res_warning_svr')), findsOneWidget);
    });

    test('PDF inputs follow the screen order, one cardiac output row', () {
      final sections = buildResistancesPdfSections(PatientData());
      expect(sections.first.rows.map((r) => r.label).toList(),
          [t('res_co'), 'MAP', 'CVP', 'PAP', 'LAP']);
    });
  });
}
