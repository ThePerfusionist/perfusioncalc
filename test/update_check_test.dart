// Tests for the update check (v0.4.56)
// =====================================
// Three things must hold whatever else changes: a build asks a server only
// if it was published for that, the APK asks GitHub only after a yes and not
// after a no, and entered values are never thrown away without a tap.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfusion_calc/i18n/app_strings.dart';
import 'package:perfusion_calc/main.dart';
import 'package:perfusion_calc/models/favourite_tabs.dart';
import 'package:perfusion_calc/models/intro_state.dart';
import 'package:perfusion_calc/models/update_check.dart';
import 'package:perfusion_calc/utils/external_link.dart';
import 'package:perfusion_calc/utils/update_platform.dart';
import 'package:perfusion_calc/utils/update_platform_io.dart';
import 'package:perfusion_calc/widgets/common.dart' show InputCard;
import 'package:perfusion_calc/widgets/update_hint.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shown_text.dart';

/// Answers without a network and counts how often it was asked.
class FakePlatform extends UpdatePlatform {
  /// null: no connection.
  String? latest;
  int asked = 0;
  int reloads = 0;
  Completer<bool>? loading;
  FakePlatform([this.latest]);

  @override
  Future<String> fetchLatestVersion() async {
    asked++;
    return latest ?? (throw const SocketException('offline'));
  }

  @override
  Future<bool> prepare(String version) => loading?.future ?? Future.value(true);

  @override
  void reload() => reloads++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePlatform server;
  var now = DateTime(2026, 12, 30, 12);

  /// The check as it is after a start of the app.
  Future<UpdateCheck> start(UpdateChannel channel, {String buildDate = ''}) async {
    final check = UpdateCheck(
        channel: channel,
        platform: server,
        currentVersion: '0.4.56',
        buildDate: buildDate,
        now: () => now);
    await check.load();
    return check;
  }

  Future<Set<String>> stored() async => (await SharedPreferences.getInstance())
      .getKeys()
      .where((k) => k.startsWith('update_'))
      .toSet();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakePlatform('0.4.57');
    now = DateTime(2026, 12, 30, 12);
  });

  group('Which build does what', () {
    test('Every build gets its channel', () {
      UpdateChannel parse(String define, {bool web = false, bool android = false}) =>
          UpdateChannel.parse(define, isWeb: web, isAndroid: android);
      expect(parse('apk', android: true), UpdateChannel.apk);
      expect(parse('play', android: true), UpdateChannel.play);
      expect(parse('windows', web: true), UpdateChannel.windows);
      expect(parse('', web: true), UpdateChannel.web);
      // Built locally, without a mark: like the published APK.
      expect(parse('', android: true), UpdateChannel.apk);
      expect(parse(''), UpdateChannel.none);
      expect(parse('apk'), UpdateChannel.none);
      expect(UpdateChannel.ofThisBuild, UpdateChannel.none);
    });

    test('Google Play, offline package and other builds never ask a server', () async {
      for (final channel in [UpdateChannel.play, UpdateChannel.windows, UpdateChannel.none]) {
        final check = await start(channel, buildDate: '2020-01-01');
        await check.checkIfDue();
        await check.checkNow();
        expect(server.asked, 0, reason: channel.name);
      }
    });
  });

  group('Version numbers', () {
    test('Are compared as numbers', () {
      expect(UpdateCheck.isNewer('0.4.57', '0.4.56'), isTrue);
      expect(UpdateCheck.isNewer('0.4.100', '0.4.99'), isTrue);
      expect(UpdateCheck.isNewer('0.5.0', '0.4.99'), isTrue);
      expect(UpdateCheck.isNewer('1.0.0', '0.99.99'), isTrue);
      expect(UpdateCheck.isNewer('0.4.56', '0.4.56'), isFalse);
      expect(UpdateCheck.isNewer('0.4.9', '0.4.56'), isFalse);
      expect(UpdateCheck.isNewer('nonsense', '0.4.56'), isFalse);
    });

    test('Jumps to any later version are found, whatever was skipped', () {
      // Oldest first. Every version has to offer itself to all before it, and
      // to none after it.
      const history = [
        '0.4.56', '0.5.0', '0.5.1', '0.5.9', '0.5.10', '0.9.0', '0.10.0', //
        '1.0.0', '1.0.3', '1.0.12', '1.2.0', '1.10.0', '2.0.0', '10.0.0',
      ];
      for (var i = 0; i < history.length; i++) {
        for (var j = 0; j < history.length; j++) {
          expect(UpdateCheck.isNewer(history[j], history[i]), j > i,
              reason: '${history[i]} installed, ${history[j]} published');
        }
      }
    });

    test('The app carries the version of pubspec.yaml', () {
      // The website compares kAppVersion with version.json, which Flutter
      // writes from pubspec.yaml. If they differ, the hint never goes away.
      final version = RegExp(r'^version: (\d+\.\d+\.\d+)\+\d+\s*$', multiLine: true)
          .firstMatch(File('pubspec.yaml').readAsStringSync());
      expect(version?.group(1), kAppVersion);
      expect(UpdateCheck.isVersion(kAppVersion), isTrue);
    });

    test('GitHub: only a release of this repository counts as an answer', () {
      const base = 'https://github.com/ThePerfusionist/perfusioncalc/releases/tag/';
      expect(GitHubReleases.versionFromRedirect('${base}v0.4.57'), '0.4.57');
      expect(GitHubReleases.versionFromRedirect('${base}v1.0.3'), '1.0.3');
      for (final wrong in [
        null,
        '',
        'http://wifi.example/login',
        '${base}v0.4.57-beta',
        '${base}v1.0', // refused by release.yml
        '${base}v0.4.57?x=1',
        'https://github.com/ThePerfusionist/perfusioncalc/releases',
        'https://github.com/someone/perfusioncalc/releases/tag/v0.4.57',
        'http://github.com/ThePerfusionist/perfusioncalc/releases/tag/v0.4.57',
        'https://example.org/?https://github.com/ThePerfusionist/perfusioncalc/releases/tag/v9.9.9',
      ]) {
        expect(() => GitHubReleases.versionFromRedirect(wrong), throwsFormatException,
            reason: '$wrong');
      }
      expect(GitHubReleases.latestRelease.scheme, 'https');
    });

    // The binding replaces HttpClient with one that answers 400 to
    // everything, hence the zone with a real one.
    test('GitHub: one HEAD request, not followed, without version or device', () async {
      final local = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <HttpRequest>[];
      local.listen((r) {
        requests.add(r);
        r.response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader,
              'https://github.com/ThePerfusionist/perfusioncalc/releases/tag/v0.4.57')
          ..headers.set(HttpHeaders.setCookieHeader, 'id=1');
        unawaited(r.response.close());
      });
      final platform = GitHubReleases(Uri.parse('http://127.0.0.1:${local.port}/latest'));
      await HttpOverrides.runWithHttpOverrides(() async {
        expect(await platform.fetchLatestVersion(), '0.4.57');
        expect(await platform.fetchLatestVersion(), '0.4.57');
      }, _RealHttp());
      await local.close(force: true);
      expect(requests, hasLength(2));
      expect(requests.last.method, 'HEAD');
      expect(requests.last.headers.value(HttpHeaders.userAgentHeader), 'PerfusionCalc');
      expect(requests.last.cookies, isEmpty);
      final names = <String>{};
      requests.last.headers.forEach((name, _) => names.add(name));
      expect(names.difference({'user-agent', 'accept-encoding', 'host', 'content-length'}),
          isEmpty);
    });
  });

  group('Android app from GitHub', () {
    test('Asks nobody before the yes, then at once', () async {
      final check = await start(UpdateChannel.apk);
      expect(check.hint, UpdateHint.question);
      expect(check.automatic, isFalse);
      await check.checkIfDue();
      expect(server.asked, 0);
      expect(await stored(), isEmpty);

      await check.setAutomatic(true);
      await pumpEventQueue();
      expect(server.asked, 1);
      expect(await stored(),
          {'update_auto', 'update_consent', 'update_last_check', 'update_found'});
      expect(check.hint, UpdateHint.available);
      expect(check.newVersion, '0.4.57');
    });

    test('A check by hand before that is allowed and leaves no trace', () async {
      final check = await start(UpdateChannel.apk);
      expect(await check.checkNow(), UpdateResult.available);
      expect(check.hint, UpdateHint.question);
      expect(await stored(), isEmpty);
      expect((await start(UpdateChannel.apk)).hint, UpdateHint.question);
    });

    test('Asks once a week, across restarts', () async {
      server.latest = '0.4.56';
      await (await start(UpdateChannel.apk)).setAutomatic(true);
      await pumpEventQueue();
      expect(server.asked, 1);
      now = now.add(const Duration(days: 6, hours: 23));
      await (await start(UpdateChannel.apk)).checkIfDue();
      expect(server.asked, 1);
      now = now.add(const Duration(hours: 1));
      await (await start(UpdateChannel.apk)).checkIfDue();
      expect(server.asked, 2);
    });

    test('Without a connection the check stays due', () async {
      server.latest = null;
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(true);
      await pumpEventQueue();
      expect(server.asked, 1);
      await check.checkIfDue(); // too soon
      expect(server.asked, 1);
      now = now.add(const Duration(minutes: 11));
      await check.checkIfDue();
      expect(server.asked, 2);

      server.latest = '0.4.57';
      final restarted = await start(UpdateChannel.apk);
      await restarted.checkIfDue();
      expect(server.asked, 3);
      expect(restarted.hint, UpdateHint.available);
    });

    test('A version found stays known until it is installed', () async {
      await (await start(UpdateChannel.apk)).setAutomatic(true);
      await pumpEventQueue();
      final restarted = await start(UpdateChannel.apk);
      expect(restarted.hint, UpdateHint.available);

      final updated = UpdateCheck(
          channel: UpdateChannel.apk,
          platform: server,
          currentVersion: '0.4.57',
          now: () => now);
      await updated.load();
      expect(updated.hint, UpdateHint.none);
      expect(await stored(), isNot(contains('update_found')));
    });

    test('Later: quiet for a week', () async {
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(true);
      await pumpEventQueue();
      await check.later();
      expect(check.hint, UpdateHint.none);
      now = now.add(const Duration(days: 6));
      expect((await start(UpdateChannel.apk)).hint, UpdateHint.none);
      now = now.add(const Duration(days: 1));
      expect((await start(UpdateChannel.apk)).hint, UpdateHint.available);
    });

    test('Off: asks nobody any more and forgets everything but the choice', () async {
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(true);
      await pumpEventQueue();
      await check.later();
      await check.setAutomatic(false);
      expect(await stored(), {'update_auto'});
      server.asked = 0;
      final restarted = await start(UpdateChannel.apk);
      expect(restarted.automatic, isFalse);
      expect(restarted.hint, UpdateHint.none);
      await restarted.checkIfDue();
      expect(server.asked, 0);

      // By hand it still works, and leaves no trace.
      expect(await restarted.checkNow(), UpdateResult.available);
      expect(restarted.hint, UpdateHint.none);
      expect(await stored(), {'update_auto'});
    });

    test('A yes keeps its day and the wording it was given to', () async {
      Future<String?> consent() async =>
          (await SharedPreferences.getInstance()).getString('update_consent');
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(true);
      await pumpEventQueue();
      const record = '2026-12-30, notice ${UpdateCheck.noticeVersion}';
      expect(await consent(), record);

      // Checks on later days do not move the date.
      now = now.add(const Duration(days: 8));
      final restarted = await start(UpdateChannel.apk);
      await restarted.checkIfDue();
      expect(await consent(), record);

      await restarted.setAutomatic(false);
      expect(await consent(), isNull);
      await restarted.setAutomatic(true);
      await pumpEventQueue();
      expect(await consent(), startsWith('2027-01-07'));
    });

    test('A yes from before v0.5.1 still counts, without a made-up date', () async {
      SharedPreferences.setMockInitialValues({'update_auto': true});
      final check = await start(UpdateChannel.apk);
      expect(check.automatic, isTrue);
      expect(check.hint, UpdateHint.none);
      await check.checkIfDue();
      expect(server.asked, 1);
      expect(await stored(), isNot(contains('update_consent')));
    });

    test('A no holds across restarts and is not questioned again', () async {
      await (await start(UpdateChannel.apk)).setAutomatic(false);
      final restarted = await start(UpdateChannel.apk);
      await restarted.checkIfDue();
      expect(restarted.hint, UpdateHint.none);
      expect(restarted.needsChoice, isFalse);
      expect(server.asked, 0);
    });

    test('On again: asks at once, without the question', () async {
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(false);
      await check.setAutomatic(true);
      await pumpEventQueue();
      expect(server.asked, 1);
      expect(check.hint, UpdateHint.available);
    });

    test('A wrong clock blocks neither the check nor the hint', () async {
      now = DateTime(2035);
      final check = await start(UpdateChannel.apk);
      await check.setAutomatic(true);
      await pumpEventQueue();
      await check.later();
      now = DateTime(2027);
      final restarted = await start(UpdateChannel.apk);
      expect(restarted.hint, UpdateHint.available);
      server.asked = 0;
      await restarted.checkIfDue();
      expect(server.asked, 1);
    });

    test('Two checks at the same time are one request', () async {
      final check = await start(UpdateChannel.apk);
      final results = await Future.wait([check.checkNow(), check.checkNow()]);
      expect(results, [UpdateResult.available, UpdateResult.available]);
      expect(server.asked, 1);
    });

    test('Stored values of a foreign type do no harm', () async {
      SharedPreferences.setMockInitialValues({'update_auto': 'x', 'update_last_check': 'y'});
      final check = await start(UpdateChannel.apk);
      expect(check.automatic, isFalse);
      expect(check.hint, UpdateHint.question);
    });
  });

  group('Web', () {
    test('Asks on every start and stores nothing about it', () async {
      for (var i = 1; i <= 3; i++) {
        final check = await start(UpdateChannel.web);
        await check.checkIfDue();
        await check.checkIfDue();
        expect(server.asked, i);
        expect(check.hint, UpdateHint.available);
      }
      expect(await stored(), isEmpty);
    });

    test('Left open it asks again after a week', () async {
      server.latest = '0.4.56';
      final check = await start(UpdateChannel.web);
      await check.checkIfDue();
      now = now.add(const Duration(days: 3));
      await check.checkIfDue();
      expect(server.asked, 1);
      now = now.add(const Duration(days: 4));
      await check.checkIfDue();
      expect(server.asked, 2);
    });

    testWidgets('The hint waits until the new version is stored', (tester) async {
      server.loading = Completer();
      final check = await start(UpdateChannel.web);
      final result = check.checkNow();
      await tester.pump(const Duration(seconds: 4));
      expect(await result, UpdateResult.loading);
      expect(check.hint, UpdateHint.none);
      server.loading!.complete(true);
      await tester.pump();
      expect(check.hint, UpdateHint.available);
      expect(check.loadingProgress, UpdateResult.available);
    });

    testWidgets('Loading that breaks off leaves the check due', (tester) async {
      server.loading = Completer();
      final check = await start(UpdateChannel.web);
      final result = check.checkNow();
      await tester.pump(const Duration(seconds: 4));
      await result;
      server.loading!.complete(false);
      await tester.pump();
      expect(check.hint, UpdateHint.none);
      expect(check.loadingProgress, UpdateResult.failed);
      server.loading = null;
      now = now.add(const Duration(minutes: 11));
      await check.checkIfDue();
      expect(server.asked, 2);
      expect(check.hint, UpdateHint.available);
    });

    testWidgets('Asks when the connection comes back, and only while running', (tester) async {
      server.latest = null;
      final check = await start(UpdateChannel.web);
      check.start();
      await tester.pump();
      expect(server.asked, 1);
      server.latest = '0.4.57';
      server.onOnline!();
      await tester.pump();
      expect(server.asked, 2);
      check.stop();
      expect(server.onOnline, isNull);
    });
  });

  group('Offline package', () {
    test('Points out its age after six months, not before', () async {
      final check = await start(UpdateChannel.windows, buildDate: '2026-12-30');
      now = DateTime(2027, 6, 29, 23, 59);
      expect(check.hint, UpdateHint.none);
      now = DateTime(2027, 6, 30);
      expect(check.hint, UpdateHint.outdated);
      await check.later();
      expect(check.hint, UpdateHint.none);
      now = DateTime(2027, 7, 31);
      expect(check.hint, UpdateHint.outdated);
      await check.setAutomatic(false);
      expect(check.hint, UpdateHint.none);
      expect(server.asked, 0);
    });

    test('Without a build date it says nothing', () async {
      now = DateTime(2040);
      expect((await start(UpdateChannel.windows)).hint, UpdateHint.none);
      expect((await start(UpdateChannel.windows, buildDate: 'x')).hint, UpdateHint.none);
    });
  });

  group('On screen', () {
    final original = UpdateCheck.instance;
    final originalLauncher = externalLinkLauncher;
    late List<String> opened;

    setUpAll(() async {
      final loader = FontLoader('Roboto');
      for (final f in ['Regular', 'Bold']) {
        loader.addFont(File('assets/fonts/Roboto-$f.ttf')
            .readAsBytes()
            .then((b) => b.buffer.asByteData()));
      }
      await loader.load();
    });

    setUp(() {
      opened = [];
      externalLinkLauncher = (uri) async {
        opened.add('$uri');
        return true;
      };
    });

    tearDown(() {
      UpdateCheck.instance = original;
      externalLinkLauncher = originalLauncher;
    });

    /// The app after the disclaimer, in German.
    Future<void> startApp(WidgetTester tester, UpdateChannel channel,
        {Map<String, Object> prefs = const {},
        String buildDate = '',
        Size size = const Size(360, 740),
        double textScale = 1}) async {
      SharedPreferences.setMockInitialValues(
          {'intro_seen': true, 'app_locale': 'de', ...prefs});
      await LocaleNotifier.instance.load();
      await IntroState.instance.load();
      await FavouriteTabs.instance.load();
      UpdateCheck.instance = await start(channel, buildDate: buildDate);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const PerfusionCalcApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('disclaimer_understand')));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> openMenu(WidgetTester tester) =>
        tap(tester, find.byTooltip(t('a11y_open_menu')));

    testWidgets('A build without update check shows nothing of all this', (tester) async {
      await startApp(tester, UpdateChannel.none);
      expect(find.byType(TextButton), findsNothing);
      await openMenu(tester);
      expect(find.byType(UpdateMenuRow), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('APK updated from an older version: question, privacy notice, yes, download',
        (tester) async {
      await startApp(tester, UpdateChannel.apk);
      expect(findShown(t('update_question')), findsOneWidget);
      await tap(tester, find.text(t('update_yes')));
      // Told first, asked GitHub afterwards.
      expect(findShown(t('update_notice')), findsOneWidget);
      expect(server.asked, 0);
      await tap(tester, find.text(t('update_link_privacy')));
      await tap(tester, find.text(t('update_link_github')));
      expect(opened, [
        'https://perfusioncalc.de/privacy.html',
        'https://docs.github.com/site-policy/privacy-policies/github-privacy-statement',
      ]);
      opened.clear();
      await tap(tester, find.text(t('update_on_confirm')));
      expect(server.asked, 1);
      expect(findShown(t('update_question')), findsNothing);
      expect(findShown('Version 0.4.57 ist verfügbar.'), findsOneWidget);
      await tap(tester, find.text(t('update_download')));
      expect(opened, [
        'https://github.com/ThePerfusionist/perfusioncalc/releases/latest/download/PerfusionCalc.apk'
      ]);
    });

    testWidgets('Web: entered values survive until the user reloads', (tester) async {
      await startApp(tester, UpdateChannel.web);
      expect(findShown('Version 0.4.57 ist bereit. Beim Neuladen gehen eingegebene Werte verloren.'),
          findsOneWidget);
      final height = find.descendant(
          of: find.widgetWithText(InputCard, t('bsa_body_height')), matching: find.byType(TextField));
      await tester.enterText(height, '181');
      await tester.pumpAndSettle();
      await tap(tester, find.text(t('update_later')));
      expect(find.text(t('update_reload')), findsNothing);
      expect(tester.widget<TextField>(height).controller!.text, '181');
      expect(server.reloads, 0);

      await openMenu(tester);
      await tap(tester, find.text(t('update_check')));
      await tap(tester, find.text(t('update_reload')));
      expect(server.reloads, 1);
    });

    testWidgets('The hint does not reset the tab below it', (tester) async {
      server.latest = '0.4.56';
      await startApp(tester, UpdateChannel.web);
      final height = find.descendant(
          of: find.widgetWithText(InputCard, t('bsa_body_height')), matching: find.byType(TextField));
      await tester.enterText(height, '181');
      server.latest = '0.4.57';
      await UpdateCheck.instance.checkNow();
      await tester.pumpAndSettle();
      expect(find.text(t('update_reload')), findsOneWidget);
      expect(tester.widget<TextField>(height).controller!.text, '181');
    });

    testWidgets('Switching off warns first; keeping it on changes nothing', (tester) async {
      await startApp(tester, UpdateChannel.apk, prefs: {'update_auto': true});
      await openMenu(tester);
      await tap(tester, find.byType(Switch));
      for (final key in ['update_off_errors', 'update_off_literature', 'update_off_security', 'update_off_system']) {
        expect(findShown(t(key)), findsOneWidget, reason: key);
      }
      await tap(tester, find.text(t('update_off_keep')));
      expect(UpdateCheck.instance.automatic, isTrue);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

      // A tap beside the dialog is no answer either.
      await tap(tester, find.byType(Switch));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(UpdateCheck.instance.automatic, isTrue);

      await tap(tester, find.byType(Switch));
      await tap(tester, find.text(t('update_off_confirm')));
      expect(UpdateCheck.instance.automatic, isFalse);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

      // On again: the privacy notice first, and a way back.
      await tap(tester, find.byType(Switch));
      expect(findShown(t('update_notice')), findsOneWidget);
      await tap(tester, find.text(t('update_cancel')));
      expect(UpdateCheck.instance.automatic, isFalse);
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text(t('update_on_confirm')));
      expect(UpdateCheck.instance.automatic, isTrue);
    });

    testWidgets('Web: the switch goes on without a notice, nobody new is contacted',
        (tester) async {
      await startApp(tester, UpdateChannel.web, prefs: {'update_auto': false});
      await openMenu(tester);
      await tap(tester, find.byType(Switch));
      expect(UpdateCheck.instance.automatic, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('No to the question is one tap and final', (tester) async {
      await startApp(tester, UpdateChannel.apk);
      await tap(tester, find.text(t('update_no')));
      expect(find.byType(AlertDialog), findsNothing);
      expect(findShown(t('update_question')), findsNothing);
      expect(UpdateCheck.instance.automatic, isFalse);
      expect(server.asked, 0);
    });

    testWidgets('Manual check: up to date, offline, again', (tester) async {
      server.latest = '0.4.56';
      await startApp(tester, UpdateChannel.apk, prefs: {'update_auto': false});
      expect(server.asked, 0);
      await openMenu(tester);
      await tap(tester, find.text(t('update_check')));
      expect(findShown(t('update_current')), findsOneWidget);
      expect(findShown(t('update_privacy_note')), findsOneWidget);
      await tap(tester, find.text(t('update_link_privacy')));
      expect(opened, ['https://perfusioncalc.de/privacy.html']);
      await tap(tester, find.text(t('close')));

      server.latest = null;
      await openMenu(tester);
      await tap(tester, find.text(t('update_check')));
      expect(findShown(t('update_failed')), findsOneWidget);
      server.latest = '0.4.57';
      await tap(tester, find.text(t('update_retry')));
      expect(findShown(t('update_apk_steps')), findsOneWidget);
      expect(find.text(t('update_download')), findsOneWidget);
    });

    testWidgets('Offline package: age, download page, no request', (tester) async {
      await startApp(tester, UpdateChannel.windows, buildDate: '2026-05-04');
      expect(findShown(t('update_outdated')), findsOneWidget);
      await tap(tester, find.text(t('update_more')));
      expect(findShown('Version 0.4.56, 04.05.2026'), findsOneWidget);
      await tap(tester, find.text(t('update_open_page')));
      expect(opened, ['https://github.com/ThePerfusionist/perfusioncalc/releases/latest']);
      expect(server.asked, 0);
    });

    testWidgets('Google Play: no switch, the menu leads to the store', (tester) async {
      await startApp(tester, UpdateChannel.play);
      await openMenu(tester);
      expect(find.byType(Switch), findsNothing);
      await tap(tester, find.text(t('update_title')));
      await tap(tester, find.text(t('update_open_page')));
      expect(opened, ['https://play.google.com/store/apps/details?id=com.perfusioncalc']);
      expect(server.asked, 0);
    });

    testWidgets('Fits a small phone at double text size', (tester) async {
      for (final channel in [UpdateChannel.apk, UpdateChannel.web, UpdateChannel.windows]) {
        await startApp(tester, channel,
            buildDate: '2020-01-01', size: const Size(320, 568), textScale: 2);
        await openMenu(tester);
        // The tabs keep most of the menu, see onboarding_test.dart.
        expect(tester.getSize(find.byType(UpdateMenuRow)).height, 48);
        await tap(tester, find.byType(Switch));
        await tap(tester, find.text(
            t(channel == UpdateChannel.apk ? 'update_cancel' : 'update_off_keep')));
        await tap(tester, find.byIcon(Icons.update).last);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull, reason: channel.name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    /// First start on a phone: nothing stored, the short guide is open.
    Future<void> firstStart(WidgetTester tester, UpdateChannel channel,
        {Size size = const Size(360, 740), double textScale = 1}) async {
      SharedPreferences.setMockInitialValues({});
      await LocaleNotifier.instance.load();
      await IntroState.instance.load();
      await FavouriteTabs.instance.load();
      UpdateCheck.instance = await start(channel);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const PerfusionCalcApp());
      await tester.pumpAndSettle();
    }

    FilledButton next(WidgetTester tester) => tester.widget<FilledButton>(
        find.ancestor(of: find.text(t('intro_next')), matching: find.byType(FilledButton)));

    testWidgets('First start, yes: language, question, notice, then GitHub', (tester) async {
      await firstStart(tester, UpdateChannel.apk);
      expect(find.text('Automatisch nach Updates suchen?'), findsNothing);
      await tap(tester, find.text('Deutsch'));
      expect(find.text('Automatisch nach Updates suchen?'), findsOneWidget);
      expect(findShown(t('update_notice')), findsNothing);
      expect(next(tester).onPressed, isNull);

      // No way around the question, not even by swiping.
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text(t('intro_welcome_title')), findsNothing);

      await tap(tester, find.text('Ja'));
      expect(findShown(t('update_notice')), findsOneWidget);
      await tap(tester, find.text(t('update_link_github')));
      expect(opened, hasLength(1));
      expect(UpdateCheck.instance.needsChoice, isTrue);
      expect(server.asked, 0);

      await tap(tester, find.text(t('intro_next')));
      expect(find.text(t('intro_welcome_title')), findsOneWidget);
      expect(UpdateCheck.instance.automatic, isTrue);
      expect(server.asked, 1);

      await tap(tester, find.text(t('intro_skip')));
      await tap(tester, find.text(t('disclaimer_understand')));
      expect(findShown(t('update_question')), findsNothing);
      expect(find.text(t('update_download')), findsOneWidget);
    });

    testWidgets('First start, no: what that means, and nobody is asked', (tester) async {
      await firstStart(tester, UpdateChannel.apk);
      await tap(tester, find.text('English'));
      await tap(tester, find.text('Yes'));
      await tap(tester, find.text('No'));
      expect(findShown(t('update_no_note')), findsOneWidget);
      expect(findShown(t('update_notice')), findsNothing);
      await tap(tester, find.text('Next'));
      await tap(tester, find.text('Skip'));
      await tap(tester, find.text(t('disclaimer_understand')));
      expect(findShown(t('update_question')), findsNothing);
      expect(server.asked, 0);
      expect(await stored(), {'update_auto'});
    });

    testWidgets('Leaving the first page without an answer leaves the question open',
        (tester) async {
      await firstStart(tester, UpdateChannel.apk);
      await tap(tester, find.text('Deutsch'));
      await tap(tester, find.text('Ja'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.text(t('disclaimer_understand')));
      expect(findShown(t('update_question')), findsOneWidget);
      expect(server.asked, 0);
    });

    testWidgets('From the menu the guide shows the present choice', (tester) async {
      await startApp(tester, UpdateChannel.apk, prefs: {'update_auto': false});
      await openMenu(tester);
      await tap(tester, find.text(t('intro_menu')));
      expect(findShown(t('update_no_note')), findsOneWidget);
      expect(next(tester).onPressed, isNotNull);
      await tap(tester, find.text(t('intro_next')));
      expect(UpdateCheck.instance.automatic, isFalse);
    });

    testWidgets('Web, offline package and Google Play ask for the language only',
        (tester) async {
      for (final channel in [UpdateChannel.web, UpdateChannel.windows, UpdateChannel.play]) {
        await firstStart(tester, channel);
        await tap(tester, find.text('Deutsch'));
        expect(find.text(t('intro_welcome_title')), findsOneWidget, reason: channel.name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('First page on a small phone at double text size: the notice is in view',
        (tester) async {
      await firstStart(tester, UpdateChannel.apk, size: const Size(320, 568), textScale: 2);
      await tap(tester, find.text('Deutsch'));
      await tester.ensureVisible(find.text('Ja'));
      await tap(tester, find.text('Ja'));
      expect(tester.takeException(), isNull);
      final end = tester.getBottomLeft(findShown(t('update_link_github'))).dy;
      expect(end, lessThan(tester.getTopLeft(find.text(t('intro_next'))).dy));
    });
  });
}

class _RealHttp extends HttpOverrides {}
