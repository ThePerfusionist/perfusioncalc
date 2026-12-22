import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, visibleForTesting, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'screens/bsa_screen.dart';
import 'screens/o2_delivery_screen.dart';
import 'screens/resistances_screen.dart';
import 'screens/electrolytes_screen.dart';
import 'screens/ultrafiltration_screen.dart';
import 'screens/tube_volume_screen.dart';
import 'screens/zoll_chairre_screen.dart';
import 'screens/hypothermia_screen.dart';
import 'screens/cardioplegia_screen.dart';
import 'screens/pediatric_screen.dart';
import 'screens/reference_pressure_screen.dart';
import 'screens/heart_anatomy_screen.dart';
import 'screens/glossary_screen.dart';
import 'screens/intro_screen.dart';
import 'models/patient_data.dart';
import 'models/bga_model.dart';
import 'models/cardioplegia_alarm_settings.dart';
import 'models/cardioplegia_settings.dart';
import 'models/example_case.dart';
import 'models/favourite_tabs.dart';
import 'models/intro_state.dart';
import 'models/transfusion_settings.dart';
import 'utils/cardioplegia_alarm.dart';
import 'utils/notification_service.dart';
import 'widgets/in_app_alert.dart';
import 'widgets/tab_help.dart';
import 'i18n/app_strings.dart';
import 'i18n/material_labels.dart';
import 'theme/app_theme.dart';
import 'utils/external_link.dart';
import 'utils/pdf_export.dart';
import 'widgets/common.dart' show kGold, kCardColor, kText, kTextSecondary,
    kTextTertiary, kTextMuted, kTextFaint, kDivider, kSurfaceWash, kLetterbox, kLink, JoinedSelection;

const kAppVersion = '0.4.50';

void main() async {
  // Load language + theme from SharedPreferences before the UI is rendered,
  // so the first rebuild already shows the correct language/appearance.
  WidgetsFlutterBinding.ensureInitialized();
  await LocaleNotifier.instance.load();
  await ThemeNotifier.instance.load();
  await CardioplegiaAlarmSettings.instance.load();
  await CardioplegiaSettings.instance.load();
  await TransfusionSettings.instance.load();
  await FavouriteTabs.instance.load();
  await IntroState.instance.load();
  await CardioplegiaNotifications.instance.initialise();
  runApp(const PerfusionCalcApp());
}

class PerfusionCalcApp extends StatelessWidget {
  const PerfusionCalcApp({super.key});

  @override
  Widget build(BuildContext context) {
    // AnimatedBuilder listens for language AND theme. On any change, the
    // entire widget tree is rebuilt, so all t() calls and all theme-
    // dependent color getters (kGold, kCardColor, ...) see the current
    // state.
    return AnimatedBuilder(
      animation: Listenable.merge([LocaleNotifier.instance, ThemeNotifier.instance]),
      builder: (context, _) => MaterialApp(
        title: t('app_title'),
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(dark: false),
        darkTheme: buildAppTheme(dark: true),
        themeMode: ThemeNotifier.instance.mode,
        // German labels in the copy menu of selected text (v0.4.41),
        // see i18n/material_labels.dart.
        localizationsDelegates: const [
          AppMaterialLocalizations.delegate,
          AppCupertinoLocalizations.delegate,
        ],
        // The re-dose alarm banner sits ABOVE the Navigator (v0.4.47): it
        // has to stay visible on every tab and over dialogs until it is
        // acknowledged. See widgets/in_app_alert.dart.
        builder: (context, child) =>
            CardioplegiaAlarmHost(child: child ?? const SizedBox.shrink()),
        home: const MainScreen(),
      ),
    );
  }
}

/// Every tab that can contribute to the combined report — in the order of
/// the tab bar.
///
/// Extracted and @visibleForTesting (self-audit v0.4.12): the list was a
/// hand-maintained copy of the tab order in the middle of a private method.
/// A new calculating tab would have had to be added here, and nothing would
/// have been a reminder — the same class of defect as the previously
/// hard-wired `TabController(length: 12)`, only quieter: instead of an
/// exception at start-up, a chapter would simply have been missing from the
/// delivered report.
///
/// [MainScreen.kTabs] holds two further tabs that deliberately do NOT appear
/// here: `tab_reference` and `tab_anatomy` show static reference material
/// only and have no PDF sections. A test asserts exactly that difference.
@visibleForTesting
List<PdfTabReport> buildCombinedReportCandidates(PatientData pd, BgaModel bga) {
  // Chapters filled from the example patient say so in their title.
  final title = ExampleCase.instance.reportTitle;
  return [
  PdfTabReport(tabTitle: title('tab_bsa'),             sections: buildBsaPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_o2'),              sections: buildO2PdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_hypothermia'),     sections: buildHypothermiaPdfSections(bga)),
  PdfTabReport(tabTitle: title('tab_cardioplegia'),    sections: buildCardioplegiaPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_electrolytes'),    sections: buildElectrolytesPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_ultrafiltration'), sections: buildUltrafiltrationPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_resistances'),     sections: buildResistancesPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_pediatric'),       sections: buildPediatricPdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_tube_volume'),     sections: buildTubeVolumePdfSections(pd)),
  PdfTabReport(tabTitle: title('tab_zoll'),            sections: buildZollPdfSections(pd)),
  ];
}

/// Tabs without calculated results — pure reference material.
@visibleForTesting
const kNonComputingTabKeys = {'tab_reference', 'tab_anatomy'};

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  /// Tab definition: icon is static, label is freshly translated via t() on
  /// every build. When the language switches, the AnimatedBuilder above
  /// triggers a rebuild and _tabsList() is re-evaluated.
  ///
  /// Order chosen deliberately: BSA and O2 as the central calculations
  /// first, then hypothermia (Severinghaus, didactically especially
  /// important), followed by electrolytes and resistances (downstream
  /// hemodynamic quantities). Then pediatric and tube-related
  /// calculations, and finally the pure reference/anatomy tabs.
  ///
  /// A record type instead of `List<Map<String, dynamic>>`: the map version
  /// needed an `as String` / `as IconData` cast at every single access, and
  /// a typo in a field name would only have shown up at runtime.
  @visibleForTesting
  static const List<({String key, IconData icon})> kTabs = [
    (key: 'tab_bsa',            icon: Icons.monitor_heart_outlined),
    (key: 'tab_o2',             icon: Icons.air),
    (key: 'tab_hypothermia',    icon: Icons.ac_unit),
    (key: 'tab_cardioplegia',   icon: Icons.bloodtype_outlined),
    (key: 'tab_electrolytes',   icon: Icons.science_outlined),
    (key: 'tab_ultrafiltration', icon: Icons.opacity),
    (key: 'tab_resistances',    icon: Icons.compress),
    (key: 'tab_pediatric',      icon: Icons.child_care_outlined),
    (key: 'tab_tube_volume',    icon: Icons.linear_scale),
    (key: 'tab_zoll',           icon: Icons.straighten),
    (key: 'tab_reference',      icon: Icons.table_chart_outlined),
    (key: 'tab_anatomy',        icon: Icons.favorite_border),
  ];

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;

  /// The tabs in display order: favourites first, then [MainScreen.kTabs].
  /// Everything on this screen that works with a tab INDEX refers to this
  /// list; kTabs stays the canonical order (and that of the PDF report).
  late List<({String key, IconData icon})> _tabs = _orderedTabs();

  static List<({String key, IconData icon})> _orderedTabs() {
    final byKey = {for (final tab in MainScreen.kTabs) tab.key: tab};
    return [
      for (final key in FavouriteTabs.order(byKey.keys.toList(), FavouriteTabs.instance.keys))
        byKey[key]!,
    ];
  }

  final PatientData _patientData = PatientData();
  final BgaModel _bgaModel = BgaModel();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The alarm outlives every tab, so it is bound to the case data here,
    // where PatientData lives - not in the cardioplegia screen, whose State
    // is disposed whenever another tab is shown.
    CardioplegiaAlarm.instance.attach(_patientData);
    ExampleCase.instance.attach(_patientData, _bgaModel);
    ExampleCase.instance.addListener(_onExampleChanged);
    FavouriteTabs.instance.addListener(_onFavouritesChanged);
    // Derived, not a literal 12 next to a 12-entry list - the classic way
    // for a new tab to be added and the controller to be forgotten.
    _tabController = TabController(length: _tabs.length, vsync: this);
    // IMPORTANT for performance: the listener must NOT trigger setState on
    // every animation frame, or the entire widget tree (AppBar, TabBar, all
    // 12 TabBarView children) would rebuild 60x/second. We only rebuild
    // when the target index actually changes - that's only needed for the
    // active highlight in the drawer.
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _welcome());
  }

  /// First start: the short guide, language selection included, then the
  /// disclaimer. Every further start: the disclaimer alone. The disclaimer
  /// follows whichever way the guide is left (finished, skipped, back).
  Future<void> _welcome() async {
    if (!IntroState.instance.seen) {
      await showIntro(context, animated: false);
      await IntroState.instance.markSeen();
      if (!mounted) return;
    }
    _showDisclaimerDialog();
  }

  /// The example patient changes inputs from outside the screens, so they
  /// all have to rebuild once.
  void _onExampleChanged() {
    if (mounted) setState(() {});
  }

  /// Re-sorts the tabs and stays on the one currently shown. A new
  /// controller rather than a new index on the old one: assigning an index
  /// would first animate through the re-sorted tabs.
  void _onFavouritesChanged() {
    if (!mounted) return;
    final current = _tabs[_tabController.index].key;
    final old = _tabController;
    old.removeListener(_onTabChanged);
    setState(() {
      _tabs = _orderedTabs();
      final index = _tabs.indexWhere((tab) => tab.key == current);
      _lastTabIndex = index;
      _tabController = TabController(length: _tabs.length, initialIndex: index, vsync: this)
        ..addListener(_onTabChanged);
    });
    // TabBar and TabBarView let go of the old controller in this rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Called by the OS when light/dark changes (e.g. an automatic switch at
  /// sunset). Only relevant if the user has chosen "System" as the theme
  /// mode - ThemeNotifier checks this itself and otherwise ignores the
  /// call.
  @override
  void didChangePlatformBrightness() {
    ThemeNotifier.instance.handlePlatformBrightnessChanged();
  }

  int _lastTabIndex = 0;
  void _onTabChanged() {
    final idx = _tabController.index;
    if (idx != _lastTabIndex) {
      _lastTabIndex = idx;
      // Just a light rebuild for the drawer highlight; the TabBar itself
      // updates internally via the shared controller.
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    CardioplegiaAlarm.instance.detach();
    ExampleCase.instance.removeListener(_onExampleChanged);
    ExampleCase.instance.detach();
    FavouriteTabs.instance.removeListener(_onFavouritesChanged);
    WidgetsBinding.instance.removeObserver(this);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _goToTab(int index) {
    Navigator.pop(context); // close drawer
    _tabController.animateTo(index);
  }

  /// Deliberately empty: screens update their own results locally (local
  /// setState in the respective screen state). See the comment on
  /// TabBarView.
  void _noop() {}

  // ── Dialogs ──────────────────────────────────────────────────────────────
  void _showDisclaimerDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(t('disclaimer_title'),
            style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 20)),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _dLine(Icons.warning_amber_rounded, kGold,          t('disclaimer_clinical'),    bold: true),
            _dLine(Icons.school_outlined,       kTextSecondary, t('disclaimer_education')),
            _dLine(Icons.person_outline,        kTextSecondary, t('disclaimer_personal')),
            _dLine(Icons.info_outline,          kTextSecondary, t('disclaimer_noguarantee')),
            Divider(color: kDivider, height: 24),
            Text(t('disclaimer_legal_title'),
                style: TextStyle(color: kText, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            Text(t('disclaimer_legal_1'),
                style: TextStyle(color: kTextSecondary, fontSize: 13, height: 1.5)),
            const SizedBox(height: 8),
            Text(t('disclaimer_legal_2'),
                style: TextStyle(color: kTextSecondary, fontSize: 13, height: 1.5)),
            const SizedBox(height: 8),
            Text(t('disclaimer_legal_3'),
                style: TextStyle(color: kTextTertiary, fontSize: 13, height: 1.5, fontStyle: FontStyle.italic)),
          ]),
        ),
        actions: [TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(t('disclaimer_understand'),
              style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 15)),
        )],
      ),
    );
  }

  Widget _dLine(IconData icon, Color color, String text, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(text,
          style: TextStyle(color: color, fontSize: 14,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
    ]),
  );

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(t('info_title'),
            style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 18)),
        // Copyable like the source dialog (v0.4.48): one SelectionArea, plain
        // Text inside, the JoinedSelection inside the scroll view. Copied as
        // "Version: v0.4.48", one entry per line.
        content: SelectionArea(child: SingleChildScrollView(child: JoinedSelection(
          separator: '\n',
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          _iRow(Icons.tag,                 t('info_version'), 'v$kAppVersion'),
          const SizedBox(height: 10),
          _iRow(Icons.gavel_outlined,      t('info_license'), 'GNU General Public License v3.0'),
          const SizedBox(height: 10),
          _iRow(Icons.smart_toy_outlined,  t('info_created'), t('info_created_value')),
          const SizedBox(height: 10),
          _iRow(Icons.code,                t('info_github'),  'github.com/ThePerfusionist/perfusioncalc',
              onTap: () => _openFromInfo(ctx, Uri.https('github.com', '/ThePerfusionist/perfusioncalc'),
                  'https://github.com/ThePerfusionist/perfusioncalc')),
          const SizedBox(height: 10),
          _iRow(Icons.mail_outline,        t('info_contact'), 'perfusioncalc@unbox.at',
              onTap: () => _openFromInfo(ctx, Uri(scheme: 'mailto', path: 'perfusioncalc@unbox.at'),
                  'perfusioncalc@unbox.at')),
          ]),
        ))),
        actions: [TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(t('close'), style: TextStyle(color: kGold)),
        )],
      ),
    );
  }

  /// Opens a link from the info dialog. If nothing on the device can open it
  /// (no mail program, say), the address goes to the clipboard instead, so
  /// the tap is never without effect. The dialog closes first in that case:
  /// a SnackBar would otherwise sit behind its barrier.
  Future<void> _openFromInfo(BuildContext dialogContext, Uri uri, String address) async {
    if (await openExternalLink(uri)) return;
    await Clipboard.setData(ClipboardData(text: address));
    if (dialogContext.mounted) Navigator.pop(dialogContext);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${t('link_open_failed')}: $address'), duration: const Duration(seconds: 6)),
    );
  }

  /// One entry of the info dialog. With [onTap] the whole row is a link; a
  /// long press or mouse drag on it still selects the text.
  Widget _iRow(IconData icon, String label, String value, {VoidCallback? onTap}) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: kGold, size: 18),
        const SizedBox(width: 10),
        Expanded(child: JoinedSelection(
          separator: ': ',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: kTextMuted, fontSize: 11, fontWeight: FontWeight.w600)),
            Text(value, style: onTap == null
                ? TextStyle(color: kText, fontSize: 14)
                : TextStyle(color: kLink, fontSize: 14,
                    decoration: TextDecoration.underline, decorationColor: kLink)),
          ]),
        )),
      ],
    );
    if (onTap == null) return row;
    return MergeSemantics(
      child: Semantics(link: true, child: InkWell(onTap: onTap, child: row)),
    );
  }

  // ── Combined report (combined PDF export across multiple tabs) ─────────────
  //
  // Ten tabs with an actual patient/case data connection belong in a
  // "patient report" (BSA, O2 delivery, hypothermia/BGA correction,
  // cardioplegia, electrolytes, ultrafiltration, resistances, pediatrics,
  // tube volume, Charrière). Their models (_patientData, _bgaModel) live
  // in MainScreen and are passed down to the respective screens - which is
  // exactly why they can be accessed directly here, without needing to
  // know the currently visible tab widgets. Reference pressures and heart
  // anatomy are pure, patient-independent reference tools and are
  // excluded - which is why they have no PDF export at all.
  //
  // "Only filled-in tabs": a tab is only included if at least one of its
  // rows has a real value (not just "—"). This keeps the report compact
  // even if the user has only worked through part of the tabs.
  Future<void> _exportCombinedReport() async {
    final candidates = buildCombinedReportCandidates(_patientData, _bgaModel);
    final filled = candidates.where((tab) =>
        tab.sections.any((s) => s.rows.any((r) => r.value != '—'))).toList();

    if (filled.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('combined_report_empty')), duration: const Duration(seconds: 4)),
      );
      return;
    }

    try {
      await exportCombinedReportAsPdf(tabs: filled);
    } catch (e, stack) {
      debugPrint('[CombinedReport] export failed: $e');
      debugPrint('$stack');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${t('pdf_export_failed')}: $e'),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  // ── Drawer ───────────────────────────────────────────────────────────────
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: kCardColor,
      // AnimatedBuilder listens for language AND theme. Without this
      // wrapper, the drawer wouldn't re-render on a change, because it sits
      // as an overlay above the app - the global MaterialApp rebuild
      // doesn't reach the drawer content while it's open.
      child: AnimatedBuilder(
        animation: Listenable.merge([LocaleNotifier.instance, ThemeNotifier.instance]),
        builder: (context, _) => SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('PerfusionCalc',
                    style: TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.bold)),
              )),
              const SizedBox(width: 8),
              Text('v$kAppVersion', style: TextStyle(color: kTextFaint, fontSize: 11)),
            ]),
          ),
          Divider(color: kDivider, height: 1),
          Expanded(
            child: Builder(
              builder: (context) {
                // fetch tabs once per build, so it's not re-evaluated 11x.
                final tabs = _tabs;
                return ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: tabs.length,
                  itemBuilder: (ctx, i) {
                    final isActive = _tabController.index == i;
                    final isFavourite = FavouriteTabs.instance.contains(tabs[i].key);
                    return Container(
                      decoration: BoxDecoration(
                        color: isActive ? kGold.withValues(alpha: 0.12) : Colors.transparent,
                        border: isActive
                            ? Border(left: BorderSide(color: kGold, width: 3))
                            : const Border(left: BorderSide(color: Colors.transparent, width: 3)),
                      ),
                      child: Row(children: [
                      Expanded(child: Semantics(
                      button: true,
                      selected: isActive,
                      label: t(tabs[i].key),
                      excludeSemantics: true,
                      child: InkWell(
                      onTap: () => _goToTab(i),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 0, 14),
                        child: Row(children: [
                          Icon(tabs[i].icon,
                              color: isActive ? kGold : kTextMuted, size: 20),
                          const SizedBox(width: 14),
                          Expanded(child: Text(t(tabs[i].key),
                              style: TextStyle(
                                color: isActive ? kGold : kTextSecondary,
                                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                                fontSize: 14,
                              ))),
                        ]),
                      ),
                      ),
                      )),
                      IconButton(
                        icon: Icon(isFavourite ? Icons.star : Icons.star_border,
                            color: isFavourite ? kGold : kTextFaint, size: 20),
                        tooltip: '${t(isFavourite ? 'fav_remove' : 'fav_add')}: ${t(tabs[i].key)}',
                        onPressed: () => FavouriteTabs.instance.toggle(tabs[i].key),
                      ),
                      ]),
                    );
                  },
                );
              },
            ),
          ),
          // ── Below the tab list: two rows, no more (v0.4.50) ───────────────
          // The menu is for navigating. Everything else used to take half of
          // it on a phone, so it is kept to one row of actions and one row
          // of settings. Labels shrink instead of wrapping, which also keeps
          // the height the same at every system font size.
          Divider(color: kDivider, height: 1),
          Row(children: [
            _drawerAction(Icons.picture_as_pdf_outlined, t('combined_report_short'),
                _exportCombinedReport, description: t('combined_report_button')),
            _drawerAction(Icons.menu_book_outlined, t('intro_menu'), () => showIntro(context)),
            _drawerAction(Icons.abc, t('glossary_title'), () => showGlossary(context)),
          ]),
          Divider(color: kDivider, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Row(children: [
              for (final (mode, icon, labelKey) in const [
                (ThemeMode.system, Icons.brightness_auto, 'theme_system'),
                (ThemeMode.light, Icons.light_mode, 'theme_light'),
                (ThemeMode.dark, Icons.dark_mode, 'theme_dark'),
              ])
                _drawerOption(
                  description: '${t('theme')}: ${t(labelKey)}',
                  isActive: ThemeNotifier.instance.mode == mode,
                  onTap: () => ThemeNotifier.instance.setMode(mode),
                  child: (color) => Icon(icon, size: 18, color: color),
                ),
              const SizedBox(width: 14),
              for (final loc in AppLocale.values)
                _drawerOption(
                  description: '${t('language')}: ${loc.displayName}',
                  isActive: LocaleNotifier.instance.current == loc,
                  onTap: () => LocaleNotifier.instance.setLocale(loc),
                  // The code, not the flag: Windows has no flag glyphs.
                  child: (color) => Text(loc.name.toUpperCase(),
                      style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold)),
                ),
            ]),
          ),
        ]),
      ),
      ),
    );
  }

  /// One of the three actions below the tab list: icon above a one-line
  /// label. [open] runs with the drawer already closed, so "back" leads to
  /// the tab, not to the menu.
  Widget _drawerAction(IconData icon, String label, VoidCallback open, {String? description}) =>
      Expanded(
        child: Semantics(
          button: true,
          label: description ?? label,
          excludeSemantics: true,
          child: InkWell(
            onTap: () {
              Navigator.pop(context);
              open();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: kGold, size: 20),
                const SizedBox(height: 3),
                SizedBox(
                  height: 16,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1, style: TextStyle(color: kText, fontSize: 12)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );

  /// One choice in the settings row. The visible box is 36 dp high, the
  /// touch target 48.
  Widget _drawerOption({
    required String description,
    required bool isActive,
    required VoidCallback onTap,
    required Widget Function(Color color) child,
  }) =>
      Expanded(
        child: Tooltip(
          message: description,
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            selected: isActive,
            label: '$description${isActive ? ", ${t('a11y_selected')}" : ""}',
            excludeSemantics: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isActive ? kGold.withValues(alpha: 0.18) : kSurfaceWash,
                  border: Border.all(color: isActive ? kGold : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: child(isActive ? kGold : kTextSecondary),
                ),
              ),
            ),
          ),
        ),
      );

  /// The screen belonging to a tab key.
  ///
  /// onChanged is deliberately a no-op: each screen updates its own results
  /// via a local setState. A global rebuild of MainScreen (and thus all 12
  /// tabs) is not necessary and was the main cause of the janky typing
  /// behavior.
  Widget _screenFor(String key) => switch (key) {
        'tab_bsa' => BSAScreen(patientData: _patientData, onChanged: _noop),
        'tab_o2' => O2DeliveryScreen(patientData: _patientData, onChanged: _noop),
        'tab_hypothermia' => HypothermiaScreen(bgaModel: _bgaModel, onChanged: _noop),
        'tab_cardioplegia' => CardioplegiaScreen(patientData: _patientData, onChanged: _noop),
        'tab_electrolytes' => ElectrolytesScreen(patientData: _patientData, onChanged: _noop),
        'tab_ultrafiltration' => UltrafiltrationScreen(patientData: _patientData, onChanged: _noop),
        'tab_resistances' => ResistancesScreen(patientData: _patientData, onChanged: _noop),
        'tab_pediatric' => PediatricScreen(patientData: _patientData, onChanged: _noop),
        'tab_tube_volume' => TubeVolumeScreen(patientData: _patientData, onChanged: _noop),
        'tab_zoll' => ZollChairreScreen(patientData: _patientData, onChanged: _noop),
        'tab_reference' => ReferencePressureScreen(),
        'tab_anatomy' => HeartAnatomyScreen(),
        _ => throw ArgumentError.value(key, 'key', 'tab without a screen'),
      };

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // AnimatedBuilder listens for language AND theme. This makes the
    // entire MainScreen (incl. TabBar, AppBar, TabBarView, and all embedded
    // screens) rebuild immediately on every language or theme switch -
    // without the user having to tap a tab first.
    return AnimatedBuilder(
      animation: Listenable.merge([LocaleNotifier.instance, ThemeNotifier.instance]),
      builder: (context, _) => Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(children: [
          // Burger menu — left
          IconButton(
            icon: Icon(Icons.menu, color: kText),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            tooltip: t('a11y_open_menu'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          // Shrinks instead of overflowing: with three actions next to it
          // the title no longer fits a 320 dp phone or a large text size.
          const Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('PerfusionCalc', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ]),
        actions: [
          // Help for the tab currently shown, incl. example patient
          IconButton(
            icon: Icon(Icons.help_outline, color: kText),
            onPressed: () => showTabHelp(context, _tabs[_tabController.index].key),
            tooltip: t('help_button'),
          ),
          // Info button
          IconButton(
            icon: Icon(Icons.info_outline, color: kText),
            onPressed: _showInfoDialog,
            tooltip: t('a11y_app_info'),
          ),
          // Close button — rightmost. Android only: SystemNavigator.pop()
          // is a no-op on web, and an app that terminates itself is a
          // documented App Store rejection reason under the iOS HIG.
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            IconButton(
              icon: Icon(Icons.close, color: kText),
              onPressed: () => SystemNavigator.pop(),
              tooltip: t('a11y_close_app'),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: kCardColor,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorColor: kGold,
              labelColor: kText,
              unselectedLabelColor: kTextMuted,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              unselectedLabelStyle: const TextStyle(fontSize: 13),
              tabs: [
                for (final tab in _tabs)
                  Tab(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (FavouriteTabs.instance.contains(tab.key)) ...[
                        const Icon(Icons.star, color: kGold, size: 13),
                        const SizedBox(width: 4),
                      ],
                      Text(t(tab.key)),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: _webResponsiveBody(
        TabBarView(
          controller: _tabController,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            for (final tab in _tabs)
              // The banner slot is always there, so the screen below keeps
              // its State when the example is filled in or removed.
              Column(key: ValueKey(tab.key), children: [
                ExampleBanner(tabKey: tab.key),
                Expanded(child: _screenFor(tab.key)),
              ]),
          ],
        ),
      ),
      ),
    );
  }

  // ── Responsive wrapper: constrains width on wide screens (web/tablet) ─────
  Widget _webResponsiveBody(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // On wide screens center the content in a max-width column
        if (constraints.maxWidth > 640) {
          return Row(children: [
            Expanded(
              child: Container(color: kLetterbox),
            ),
            SizedBox(
              width: 600,
              child: child,
            ),
            Expanded(
              child: Container(color: kLetterbox),
            ),
          ]);
        }
        // On narrow screens (phone/tablet portrait) use full width
        return child;
      },
    );
  }
}
