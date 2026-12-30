// Short guide
// ===========
// Language selection plus four pages. Opens by itself on the first start,
// BEFORE the disclaimer (see _welcome() in main.dart), and from the menu at
// any time.
//
// The language comes first so everything after it, disclaimer included, is
// already in the chosen language. The APK asks one more thing on that page:
// may it look for updates on GitHub (v0.4.56)? Neither answer is preselected.
// The other builds have nothing to ask, see models/update_check.dart.

import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../models/intro_state.dart';
import '../models/update_check.dart';
import '../theme/app_theme.dart';
import '../utils/line_breaks.dart';
import '../widgets/common.dart';
import '../widgets/update_hint.dart';

/// [animated] is off at start-up: a transition would show the calculator
/// behind the guide for a moment.
Future<void> showIntro(BuildContext context, {bool animated = true}) =>
    Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: animated ? const Duration(milliseconds: 250) : Duration.zero,
      pageBuilder: (_, _, _) => const IntroScreen(),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ));

typedef _IntroPage = ({String titleKey, List<({IconData icon, String messageKey})> points});

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});
  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static const List<_IntroPage> _pages = [
    (titleKey: 'intro_welcome_title', points: [
      (icon: Icons.calculate_outlined, messageKey: 'intro_welcome_what'),
      (icon: Icons.groups_outlined, messageKey: 'intro_welcome_who'),
      (icon: Icons.school_outlined, messageKey: 'intro_welcome_edu'),
    ]),
    (titleKey: 'intro_nav_title', points: [
      (icon: Icons.swipe_outlined, messageKey: 'intro_nav_swipe'),
      (icon: Icons.menu, messageKey: 'intro_nav_menu'),
      (icon: Icons.star_border, messageKey: 'intro_nav_star'),
    ]),
    (titleKey: 'intro_calc_title', points: [
      (icon: Icons.edit_outlined, messageKey: 'intro_calc_input'),
      (icon: Icons.warning_amber_rounded, messageKey: 'intro_calc_warning'),
      (icon: Icons.help_outline, messageKey: 'intro_calc_help'),
      (icon: Icons.info_outline, messageKey: 'intro_calc_source'),
    ]),
    (titleKey: 'intro_more_title', points: [
      (icon: Icons.picture_as_pdf_outlined, messageKey: 'intro_more_pdf'),
      (icon: Icons.abc, messageKey: 'intro_more_abbr'),
      (icon: Icons.tune, messageKey: 'intro_more_settings'),
    ]),
  ];

  final PageController _controller = PageController();

  /// 0 = language, 1.._pages.length = the guide.
  int _page = 0;

  /// Whether the first page has a second question.
  final bool _asksForUpdates = UpdateCheck.instance.channel == UpdateChannel.apk;

  /// The answers on the first page, null while open. Opened from the menu the
  /// guide shows what is set already.
  AppLocale? _language = IntroState.instance.seen ? LocaleNotifier.instance.current : null;
  bool? _updates =
      UpdateCheck.instance.needsChoice ? null : UpdateCheck.instance.automatic;

  final GlobalKey _updateNote = GlobalKey();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) => _controller.animateToPage(page,
      duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  void _close() => Navigator.of(context).pop();

  Future<void> _choose(AppLocale locale) async {
    await LocaleNotifier.instance.setLocale(locale);
    if (!mounted) return;
    if (_asksForUpdates) {
      setState(() => _language = locale);
    } else {
      _goTo(1);
    }
  }

  void _chooseUpdates(bool on) {
    setState(() => _updates = on);
    // On a small phone the text below would be off screen, and with it what
    // the answer means.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final note = _updateNote.currentContext;
      if (note != null && note.mounted) {
        unawaited(Scrollable.ensureVisible(note,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: const Duration(milliseconds: 200)));
      }
    });
  }

  /// The answer counts on leaving the first page, not on the first tap: what
  /// it means has been on screen by then.
  void _pageChanged(int page) {
    if (_page == 0 && _asksForUpdates && _updates != null) {
      unawaited(UpdateCheck.instance.setAutomatic(_updates!));
    }
    setState(() => _page = page);
  }

  bool get _firstPageDone => !_asksForUpdates || (_language != null && _updates != null);

  @override
  Widget build(BuildContext context) => PopScope(
        // System back: one page back, and out only from the first page.
        canPop: _page == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goTo(_page - 1);
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([LocaleNotifier.instance, ThemeNotifier.instance]),
          builder: (context, _) => Scaffold(
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(children: [
                    Expanded(
                      child: PageView(
                        controller: _controller,
                        // Swiping past an open question is no answer.
                        physics: _page == 0 && !_firstPageDone
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        onPageChanged: _pageChanged,
                        children: [
                          _scrollable(_languagePage()),
                          for (final page in _pages) _scrollable(_guidePage(page)),
                        ],
                      ),
                    ),
                    _dots(),
                    _buttons(),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );

  /// Centred while it fits, scrollable when it does not (small phone,
  /// large text, landscape).
  Widget _scrollable(List<Widget> children) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          // Narrower on a 320 dp phone: long words need the room there.
          padding: EdgeInsets.symmetric(
              horizontal: box.maxWidth < 350 ? 16 : 28, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minHeight: box.maxHeight > 40 ? box.maxHeight - 40 : 0,
                minWidth: double.infinity),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: children),
          ),
        ),
      );

  Widget _logo() => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset('assets/intro_icon.png',
            width: 96, height: 96, excludeFromSemantics: true),
      );

  List<Widget> _languagePage() => [
        _logo(),
        const SizedBox(height: 28),
        // Both languages at once: nobody has chosen one yet.
        Text('Sprache wählen\nChoose your language',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: kText, fontSize: 21, fontWeight: FontWeight.bold, height: 1.4)),
        const SizedBox(height: 20),
        _options([
          for (final locale in const [AppLocale.de, AppLocale.en])
            (
              label: locale.displayName,
              selected: _asksForUpdates && _language == locale,
              onTap: () => unawaited(_choose(locale)),
            ),
        ]),
        if (_asksForUpdates && _language != null) ..._updateQuestion(),
      ];

  /// Second question of the first page, in the language just chosen.
  List<Widget> _updateQuestion() => [
        const SizedBox(height: 28),
        Text(t('update_ask'),
            textAlign: TextAlign.center,
            style: TextStyle(color: kText, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        _options([
          for (final on in const [true, false])
            (
              label: t(on ? 'update_yes' : 'update_no'),
              selected: _updates == on,
              onTap: () => _chooseUpdates(on),
            ),
        ]),
        if (_updates case final on?)
          Container(
            key: _updateNote,
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 440),
            margin: const EdgeInsets.only(top: 14, bottom: 12),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            decoration: BoxDecoration(
                color: kCardColor, borderRadius: BorderRadius.circular(10)),
            child: on
                ? UpdatePrivacyNotice(
                    onOpen: (uri) => unawaited(openLinkOrCopy(context, uri)))
                : Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(tidyBreaks(t('update_no_note')),
                        style: TextStyle(color: kTextSecondary, fontSize: 14, height: 1.4)),
                  ),
          ),
      ];

  /// Two answers side by side, equal in size and weight.
  Widget _options(List<({String label, bool selected, VoidCallback onTap})> options) =>
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Row(children: [
          for (final (i, option) in options.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  selected: option.selected,
                  inMutuallyExclusiveGroup: true,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: option.selected ? Colors.black : kText,
                      backgroundColor: option.selected ? kGold : kCardColor,
                      side: const BorderSide(color: kGold),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: option.onTap,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(option.label,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );

  List<Widget> _guidePage(_IntroPage page) => [
        if (page == _pages.first) ...[_logo(), const SizedBox(height: 24)],
        Text(t(page.titleKey),
            textAlign: TextAlign.center,
            style: const TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 24),
        for (final point in page.points)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: kGold.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: Icon(point.icon, color: kGold, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(tidyBreaks(t(point.messageKey)),
                      style: TextStyle(color: kText, fontSize: 15.5, height: 1.4)),
                ),
              ),
            ]),
          ),
      ];

  Widget _dots() => Semantics(
        label: '${t('intro_page')} ${_page + 1} / ${_pages.length + 1}',
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i <= _pages.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == _page ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                  color: i == _page ? kGold : kTextGhost,
                  borderRadius: BorderRadius.circular(4)),
            ),
        ]),
      );

  /// With the language as its only question the first page has no "Next":
  /// tapping a language is the way on.
  Widget _buttons() {
    final last = _page == _pages.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: _page == 0
            ? _firstPageButton()
            : Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(child: TextButton(
                  onPressed: last ? () => _goTo(_page - 1) : _close,
                  child: Text(t(last ? 'intro_back' : 'intro_skip'),
                      style: TextStyle(color: kTextSecondary, fontSize: 15)),
                )),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: kGold, foregroundColor: Colors.black),
                  onPressed: last ? _close : () => _goTo(_page + 1),
                  child: Text(t(last ? 'intro_done' : 'intro_next'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ]),
      ),
    );
  }

  Widget? _firstPageButton() {
    if (!_asksForUpdates || _language == null) return null;
    return Align(
      alignment: Alignment.centerRight,
      heightFactor: 1,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: Colors.black),
        onPressed: _firstPageDone ? () => _goTo(1) : null,
        child: Text(t('intro_next'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
