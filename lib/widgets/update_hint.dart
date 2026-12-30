// What the user sees of the update check (v0.4.56)
// =================================================
//   UpdateBanner         strip above the tabs, never a dialog in the way
//   UpdateMenuRow        row in the menu: check now, switch
//   UpdatePrivacyNotice  what a yes means; in the short guide and in front of
//                        the switch
//   showUpdateDialog     the manual check
//
// When something is shown is decided in models/update_check.dart. The app
// installs and reloads nothing by itself: entered values live in memory only
// and would be gone.

import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../models/update_check.dart';
import '../utils/line_breaks.dart';
import 'common.dart';

// Fixed addresses. The answer to a check is a version number and never a
// place to download from, so nobody can lead the user elsewhere with it.
final Uri kApkDownload = Uri.https('github.com',
    '/ThePerfusionist/perfusioncalc/releases/latest/download/PerfusionCalc.apk');
final Uri kReleasePage =
    Uri.https('github.com', '/ThePerfusionist/perfusioncalc/releases/latest');
final Uri kPlayPage =
    Uri.https('play.google.com', '/store/apps/details', {'id': 'com.perfusioncalc'});

String _withVersion(String key, [String? version]) => tidyBreaks(
    t(key).replaceAll('{v}', version ?? UpdateCheck.instance.newVersion ?? ''));

/// "30.12.2026" in German, "2026-12-30" in English.
String _date(DateTime d) {
  final y = '${d.year}', m = '${d.month}'.padLeft(2, '0'), day = '${d.day}'.padLeft(2, '0');
  return LocaleNotifier.instance.current == AppLocale.de ? '$day.$m.$y' : '$y-$m-$day';
}

/// Starts the new version: a reload on the web, the download in the browser
/// on Android, the release page for the offline package.
void _update(BuildContext context, {BuildContext? dialog}) {
  final check = UpdateCheck.instance;
  switch (check.channel) {
    case UpdateChannel.web:
      check.reload();
    case UpdateChannel.apk:
      unawaited(openLinkOrCopy(context, kApkDownload, dialog: dialog));
    case UpdateChannel.windows:
      unawaited(openLinkOrCopy(context, kReleasePage, dialog: dialog));
    case UpdateChannel.play:
      unawaited(openLinkOrCopy(context, kPlayPage, dialog: dialog));
    case UpdateChannel.none:
  }
}

/// Switches the check on. Where that means contacting GitHub, only after
/// saying so.
Future<void> _switchOn(BuildContext context) async {
  final check = UpdateCheck.instance;
  if (check.channel == UpdateChannel.apk) {
    final on = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: kDialogInset,
        title: DialogTitle(t('update_on_title')),
        content: SingleChildScrollView(
          child: UpdatePrivacyNotice(
              onOpen: (uri) => unawaited(openLinkOrCopy(context, uri, dialog: ctx))),
        ),
        actions: [
          _button(t('update_cancel'), () => Navigator.pop(ctx, false)),
          _button(t('update_on_confirm'), () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (!(on ?? false)) return;
  }
  await check.setAutomatic(true);
}

/// Switches the check off, after saying what that means.
Future<void> _switchOff(BuildContext context) async {
  final check = UpdateCheck.instance;
  final off = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kCardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: kDialogInset,
      title: DialogTitle(t('update_off_title')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          _text(t('update_off_intro')),
          for (final (icon, key) in const [
            (Icons.calculate_outlined, 'update_off_errors'),
            (Icons.menu_book_outlined, 'update_off_literature'),
            (Icons.lock_outline, 'update_off_security'),
            (Icons.phonelink_erase, 'update_off_system'),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: kGold, size: 20),
                const SizedBox(width: 10),
                Expanded(child: _text(t(key))),
              ]),
            ),
          const SizedBox(height: 14),
          _text(t(switch (check.channel) {
            UpdateChannel.web => 'update_off_outro_web',
            UpdateChannel.windows => 'update_off_outro_windows',
            _ => 'update_off_outro',
          })),
        ]),
      ),
      // Both answers look the same on purpose: switching off is a right of
      // the user, the dialog informs and does not persuade.
      actions: [
        _button(t('update_off_confirm'), () => Navigator.pop(ctx, true)),
        _button(t('update_off_keep'), () => Navigator.pop(ctx, false)),
      ],
    ),
  );
  if (off ?? false) await check.setAutomatic(false);
}

Widget _text(String text, {bool muted = false}) => Text(tidyBreaks(text),
    style: TextStyle(
        color: muted ? kTextMuted : kTextSecondary, fontSize: muted ? 12 : 14, height: 1.4));

Widget _button(String label, VoidCallback onPressed) => TextButton(
      style: TextButton.styleFrom(foregroundColor: kGold),
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );

/// What a yes to the update check means, with both privacy statements. Shown
/// before the yes counts: consent is only valid for what one was told.
class UpdatePrivacyNotice extends StatelessWidget {
  final void Function(Uri uri) onOpen;

  /// Text and links, or the links alone below a text of its own.
  final bool linksOnly;
  // Not const: the texts have to follow a language switch.
  // ignore: prefer_const_constructors_in_immutables
  UpdatePrivacyNotice({super.key, required this.onOpen, this.linksOnly = false});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!linksOnly) _text(t('update_notice')),
          _link(t('update_link_privacy'), () => onOpen(privacyPolicyUri)),
          _link(t('update_link_github'), () => onOpen(githubPrivacyUri)),
        ],
      );
}

Widget _link(String label, VoidCallback onTap) => Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(tidyBreaks(label),
              style: TextStyle(
                  color: kLink,
                  fontSize: 13.5,
                  decoration: TextDecoration.underline,
                  decorationColor: kLink)),
        ),
      ),
    );

// ── Strip above the tabs ──────────────────────────────────────────────────────

/// Takes no space without a hint.
class UpdateBanner extends StatelessWidget {
  // Not const: the texts have to follow a language switch.
  // ignore: prefer_const_constructors_in_immutables
  UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: UpdateCheck.instance,
        builder: (context, _) {
          final check = UpdateCheck.instance;
          final (icon, text, actions) = switch (check.hint) {
            UpdateHint.none => (null, '', const <Widget>[]),
            UpdateHint.question => (
                Icons.update,
                tidyBreaks(t('update_question')),
                [
                  // No is as easy as yes, without a second question.
                  _button(t('update_no'), () => unawaited(check.setAutomatic(false))),
                  _button(t('update_yes'), () => unawaited(_switchOn(context))),
                ],
              ),
            UpdateHint.available => (
                Icons.system_update_alt,
                _withVersion(check.channel == UpdateChannel.web
                    ? 'update_ready_web'
                    : 'update_available_apk'),
                [
                  _button(t('update_later'), () => unawaited(check.later())),
                  _button(
                      t(check.channel == UpdateChannel.web ? 'update_reload' : 'update_download'),
                      () => _update(context)),
                ],
              ),
            UpdateHint.outdated => (
                Icons.event_outlined,
                tidyBreaks(t('update_outdated')),
                [
                  _button(t('update_later'), () => unawaited(check.later())),
                  _button(t('update_more'), () => unawaited(showUpdateDialog(context))),
                ],
              ),
          };
          if (icon == null) return const SizedBox.shrink();
          return Semantics(
            container: true,
            liveRegion: true,
            child: Material(
              color: kCardColor,
              shape: const Border(bottom: BorderSide(color: kGold, width: 2)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 2),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, color: kGold, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(text,
                          style: TextStyle(color: kText, fontSize: 13.5, height: 1.35)),
                    ),
                    const SizedBox(width: 8),
                  ]),
                  Wrap(alignment: WrapAlignment.end, children: actions),
                ]),
              ),
            ),
          );
        },
      );
}

// ── Row in the menu ───────────────────────────────────────────────────────────

/// Left: check now. Right: the switch for the automatic check. The version
/// from Google Play has no switch, Play does the updating there.
class UpdateMenuRow extends StatelessWidget {
  /// Closes the menu and opens the update dialog.
  final VoidCallback onOpen;
  const UpdateMenuRow({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: UpdateCheck.instance,
        builder: (context, _) {
          final check = UpdateCheck.instance;
          final label = t(check.asksServer ? 'update_check' : 'update_title');
          return SizedBox(
            height: 48,
            child: Row(children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: label,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 20, right: 8),
                      child: Row(children: [
                        const Icon(Icons.update, color: kGold, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(label,
                                maxLines: 1, style: TextStyle(color: kText, fontSize: 13)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              if (check.hasSwitch)
                Tooltip(
                  message: t(check.asksServer ? 'update_auto_long' : 'update_auto_age'),
                  excludeFromSemantics: true,
                  child: MergeSemantics(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Semantics(
                        label: t(check.asksServer ? 'update_auto_long' : 'update_auto_age'),
                        excludeSemantics: true,
                        child: SizedBox(
                          width: 66,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(t(check.asksServer ? 'update_auto' : 'update_auto_hint'),
                                maxLines: 1,
                                style: TextStyle(color: kTextSecondary, fontSize: 12)),
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: 0.75,
                        child: Switch(
                          value: check.automatic,
                          activeTrackColor: kGold,
                          activeThumbColor: Colors.black,
                          onChanged: (on) =>
                              unawaited(on ? _switchOn(context) : _switchOff(context)),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ]),
                  ),
                ),
            ]),
          );
        },
      );
}

// ── Manual check ──────────────────────────────────────────────────────────────

/// "Check for updates" from the menu. Works with the automatic check switched
/// off, too: a tap is a request.
Future<void> showUpdateDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => _UpdateDialog(parentContext: context),
    );

class _UpdateDialog extends StatefulWidget {
  /// Context below the dialog, for the message when a link cannot be opened.
  final BuildContext parentContext;
  const _UpdateDialog({required this.parentContext});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  final _check = UpdateCheck.instance;

  /// null while asking.
  UpdateResult? _result;

  @override
  void initState() {
    super.initState();
    if (_check.asksServer) unawaited(_ask());
  }

  Future<void> _ask() async {
    setState(() => _result = null);
    final result = await _check.checkNow();
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _check,
        builder: (context, _) {
          final (body, action) = _content();
          return AlertDialog(
            backgroundColor: kCardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            insetPadding: kDialogInset,
            title: DialogTitle(t('update_title')),
            content: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...body,
                    if (_check.channel == UpdateChannel.apk) ...[
                      const SizedBox(height: 16),
                      _text(t('update_privacy_note'), muted: true),
                      UpdatePrivacyNotice(linksOnly: true, onOpen: _open),
                    ],
                  ]),
            ),
            actions: [
              _button(t('close'), () => Navigator.pop(context)),
              ?action,
            ],
          );
        },
      );

  /// Texts and, where there is something to do, the button for it.
  (List<Widget>, Widget?) _content() {
    final update = switch (_check.channel) {
      UpdateChannel.web => t('update_reload'),
      UpdateChannel.apk => t('update_download'),
      _ => t('update_open_page'),
    };
    Widget button() => _button(update, () => _update(widget.parentContext, dialog: context));

    if (_check.channel == UpdateChannel.play) {
      return ([_text(t('update_play'))], button());
    }
    if (_check.channel == UpdateChannel.windows) {
      final built = _check.buildDate;
      return (
        [
          _heading(built == null
              ? '${t('info_version')} ${_check.currentVersion}'
              : '${t('info_version')} ${_check.currentVersion}, ${_date(built)}'),
          _text(t('update_windows')),
          _link('github.com/ThePerfusionist/perfusioncalc/releases', () => _open(kReleasePage)),
        ],
        button(),
      );
    }

    var result = _result;
    if (result == UpdateResult.loading) result = _check.loadingProgress;
    return switch (result) {
      null => ([_waiting(t('update_asking'))], null),
      UpdateResult.current => (
          [
            _heading(t('update_current')),
            _text('${t('info_version')} ${_check.currentVersion}'),
          ],
          null
        ),
      UpdateResult.loading => ([_waiting(_withVersion('update_loading'))], null),
      UpdateResult.available => (
          _check.channel == UpdateChannel.web
              ? [_text(_withVersion('update_ready_web'))]
              : [_heading(_withVersion('update_available_apk')), _text(t('update_apk_steps'))],
          button()
        ),
      UpdateResult.failed => (
          [
            _text(_result == UpdateResult.loading
                ? _withVersion('update_loading_failed')
                : t('update_failed')),
          ],
          _button(t('update_retry'), () => unawaited(_ask()))
        ),
    };
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(tidyBreaks(text),
            style: TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.bold)),
      );

  Widget _waiting(String text) => Row(children: [
        const SizedBox(
            width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: kGold)),
        const SizedBox(width: 14),
        Expanded(child: _text(text)),
      ]);

  void _open(Uri uri) =>
      unawaited(openLinkOrCopy(widget.parentContext, uri, dialog: context));
}
