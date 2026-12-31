// Tests for the info dialog (v0.4.48)
// ====================================
// Maintainer request: copy text out of the info dialog as in the source
// dialog, open the repository in the browser and the contact address in the
// mail program. Both live on the same widgets, so the point to guard is that
// they do not get in each other's way: a tap opens, a long press selects.
// Whether the real browser or mail program appears needs a device.

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/main.dart';
import 'package:perfusion_calc/models/intro_state.dart';
import 'package:perfusion_calc/utils/external_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _github = 'github.com/ThePerfusionist/perfusioncalc';
const _mail = 'perfusioncalc@unbox.at';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final originalLauncher = externalLinkLauncher;
  String? clipboard;
  late List<Uri> opened;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocaleNotifier.instance.setLocale(AppLocale.en);
    // Not a first start: the short guide would come before the disclaimer.
    await IntroState.instance.markSeen();
    clipboard = null;
    opened = [];
    externalLinkLauncher = (uri) async {
      opened.add(uri);
      return true;
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      if (call.method == 'Clipboard.hasStrings') return <String, Object>{'value': false};
      return null;
    });
  });

  tearDown(() {
    externalLinkLauncher = originalLauncher;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// Starts the app, accepts the disclaimer and opens the info dialog.
  Future<void> openDialog(WidgetTester tester) async {
    await tester.pumpWidget(const PerfusionCalcApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('disclaimer_understand')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t('a11y_app_info')));
    await tester.pumpAndSettle();
  }

  testWidgets('Tap on GitHub opens the repository, the dialog stays', (tester) async {
    await openDialog(tester);
    await tester.tap(find.text(_github));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.toString()), ['https://$_github']);
    expect(find.text(_github), findsOneWidget);
    expect(clipboard, isNull);
  });

  testWidgets('Tap on the address opens a mail to it', (tester) async {
    await openDialog(tester);
    await tester.tap(find.text(_mail));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.toString()), ['mailto:$_mail']);
  });

  testWidgets('Tap on the privacy policy opens it', (tester) async {
    await openDialog(tester);
    await tester.tap(find.text('perfusioncalc.de/privacy.html'));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.toString()), ['https://perfusioncalc.de/privacy.html']);
  });

  testWidgets('Tap on the legal notice opens it', (tester) async {
    await openDialog(tester);
    await tester.tap(find.text('perfusioncalc.de/impressum.html'));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.toString()), ['https://perfusioncalc.de/impressum.html']);
  });

  testWidgets('A mouse click opens the link too', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await openDialog(tester);
      await tester.tap(find.text(_github), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Entries without a link do nothing on tap', (tester) async {
    await openDialog(tester);
    await tester.tap(find.text('v$kAppVersion'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
  });

  testWidgets('Long press on a link selects instead of opening', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await openDialog(tester);
      await tester.longPress(find.text(_mail));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(find.text('Copy'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Select all, then Copy: one entry per line', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await openDialog(tester);
      await tester.longPress(find.text(_mail));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard,
          'Version: v$kAppVersion\n'
          'License: GNU General Public License v3.0\n'
          'Created: ${t('info_created_value')}\n'
          'GitHub: $_github\n'
          'Contact: $_mail\n'
          'Privacy policy: perfusioncalc.de/privacy.html\n'
          'Legal notice: perfusioncalc.de/impressum.html');
      expect(opened, isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Nothing can open it: address copied, message shown', (tester) async {
    externalLinkLauncher = (_) async => false;
    await openDialog(tester);
    await tester.tap(find.text(_mail));
    await tester.pumpAndSettle();
    expect(clipboard, _mail);
    expect(find.text('${t('link_open_failed')}: $_mail'), findsOneWidget);
    expect(find.text(_github), findsNothing); // dialog closed
  });

  testWidgets('A platform error counts as not opened', (tester) async {
    externalLinkLauncher = (_) async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    await openDialog(tester);
    await tester.tap(find.text(_github));
    await tester.pumpAndSettle();
    expect(clipboard, 'https://$_github');
  });
}
