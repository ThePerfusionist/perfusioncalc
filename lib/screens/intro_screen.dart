// Short guide
// ===========
// Language selection plus four pages. Opens by itself on the first start,
// BEFORE the disclaimer (see _welcome() in main.dart), and from the menu at
// any time.
//
// The language comes first so everything after it, disclaimer included, is
// already in the chosen language.

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../theme/app_theme.dart';
import '../utils/line_breaks.dart';
import '../widgets/common.dart';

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
    if (mounted) _goTo(1);
  }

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
                        onPageChanged: (p) => setState(() => _page = p),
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
        const SizedBox(height: 24),
        for (final locale in const [AppLocale.de, AppLocale.en])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              width: 280,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kText,
                  backgroundColor: kCardColor,
                  side: const BorderSide(color: kGold),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _choose(locale),
                child: Text(locale.displayName,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
      ];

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

  /// The language page has no "Next": tapping a language is the way on.
  Widget _buttons() {
    final last = _page == _pages.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: _page == 0
            ? null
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
}
