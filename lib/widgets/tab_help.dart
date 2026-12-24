// Help per tab ("?") and example patient banner
// ==============================================
// The "?" in the app bar opens a sheet about the tab currently shown: what
// it is for, what to enter, how to read the results. From there the example
// patient can be filled in (models/example_case.dart). While an example is
// active, ExampleBanner stays at the top of that tab.

import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../models/example_case.dart';
import '../models/unit_settings.dart';
import '../screens/glossary_screen.dart';
import '../utils/line_breaks.dart';
import 'common.dart';

/// i18n keys of the help texts, per tab key. Written out rather than
/// assembled from the tab key, so the consistency check can see that every
/// text exists and is used. A test asserts that no tab is missing.
const Map<String, ({String purpose, String inputs, String reading})> kTabHelp = {
  'tab_bsa': (purpose: 'help_bsa_purpose', inputs: 'help_bsa_inputs', reading: 'help_bsa_reading'),
  'tab_o2': (purpose: 'help_o2_purpose', inputs: 'help_o2_inputs', reading: 'help_o2_reading'),
  'tab_hypothermia': (purpose: 'help_hypothermia_purpose', inputs: 'help_hypothermia_inputs', reading: 'help_hypothermia_reading'),
  'tab_cardioplegia': (purpose: 'help_cardioplegia_purpose', inputs: 'help_cardioplegia_inputs', reading: 'help_cardioplegia_reading'),
  'tab_electrolytes': (purpose: 'help_electrolytes_purpose', inputs: 'help_electrolytes_inputs', reading: 'help_electrolytes_reading'),
  'tab_ultrafiltration': (purpose: 'help_ultrafiltration_purpose', inputs: 'help_ultrafiltration_inputs', reading: 'help_ultrafiltration_reading'),
  'tab_resistances': (purpose: 'help_resistances_purpose', inputs: 'help_resistances_inputs', reading: 'help_resistances_reading'),
  'tab_pediatric': (purpose: 'help_pediatric_purpose', inputs: 'help_pediatric_inputs', reading: 'help_pediatric_reading'),
  'tab_tube_volume': (purpose: 'help_tube_volume_purpose', inputs: 'help_tube_volume_inputs', reading: 'help_tube_volume_reading'),
  'tab_zoll': (purpose: 'help_zoll_purpose', inputs: 'help_zoll_inputs', reading: 'help_zoll_reading'),
  'tab_reference': (purpose: 'help_reference_purpose', inputs: 'help_reference_inputs', reading: 'help_reference_reading'),
  'tab_anatomy': (purpose: 'help_anatomy_purpose', inputs: 'help_anatomy_inputs', reading: 'help_anatomy_reading'),
};

/// Quantities with a unit switch, per tab, in the order of the help text.
const Map<String, List<UnitKind>> kTabUnits = {
  'tab_bsa': [UnitKind.hemoglobin],
  'tab_o2': [UnitKind.gasPressure, UnitKind.hemoglobin],
  'tab_hypothermia': [UnitKind.gasPressure],
  'tab_electrolytes': [UnitKind.calcium],
  'tab_ultrafiltration': [UnitKind.hemoglobin],
  'tab_resistances': [UnitKind.resistance],
  'tab_pediatric': [UnitKind.hemoglobin],
};

/// How the units of a quantity relate, as shown in the help.
String unitHelp(UnitKind kind) => switch (kind) {
      UnitKind.gasPressure => t('help_unit_gas'),
      UnitKind.hemoglobin => t('help_unit_hb'),
      UnitKind.calcium => t('help_unit_calcium'),
      UnitKind.resistance => t('help_unit_resistance'),
    };

/// Takes the cursor away from the input field for good.
///
/// A field with the cursor does not take over the example value (InputCard
/// never rewrites the text under a cursor). The fields' own onTapOutside only
/// unfocuses the SCOPE, which remembers its field and hands the cursor back
/// as soon as the sheet closes. FocusNode.unfocus() makes it forget, but does
/// nothing on a node that is not focused right now - hence the request first;
/// both take effect together, so no keyboard flickers up.
void _releaseField(BuildContext context) => FocusScope.of(context).focusedChild
  ?..requestFocus()
  ..unfocus();

Future<void> showTabHelp(BuildContext context, String tabKey) {
  _releaseField(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: kCardColor,
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (ctx) => _TabHelpSheet(tabKey: tabKey, parentContext: context),
  );
}

class _TabHelpSheet extends StatelessWidget {
  final String tabKey;

  /// Context below the sheet, for opening the abbreviations once it is
  /// closed.
  final BuildContext parentContext;
  const _TabHelpSheet({required this.tabKey, required this.parentContext});

  @override
  Widget build(BuildContext context) {
    final help = kTabHelp[tabKey]!;
    final example = ExampleCase.instance;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t(tabKey),
            style: const TextStyle(color: kGold, fontSize: 19, fontWeight: FontWeight.bold)),
        _section(Icons.calculate_outlined, t('help_purpose'), t(help.purpose)),
        _section(Icons.edit_outlined, t('help_inputs'), t(help.inputs)),
        _section(Icons.insights_outlined, t('help_reading'), t(help.reading)),
        if (kTabUnits[tabKey] case final units?)
          _section(Icons.swap_horiz, t('help_units'),
              [t('help_units_text'), ...units.map(unitHelp)].join('\n')),
        if (example.isAvailable(tabKey)) ...[
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: example.isActive(tabKey)
                ? OutlinedButton.icon(
                    icon: const Icon(Icons.undo),
                    label: Text(t('example_remove')),
                    onPressed: () {
                      Navigator.pop(context);
                      example.remove(tabKey);
                    },
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: kGold, foregroundColor: Colors.black),
                    icon: const Icon(Icons.person_outline),
                    label: Text(t('example_apply')),
                    onPressed: () {
                      Navigator.pop(context);
                      example.apply(tabKey);
                    },
                  ),
          ),
          const SizedBox(height: 6),
          Text(t('example_note'),
              style: TextStyle(color: kTextMuted, fontSize: 12, height: 1.35)),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          icon: const Icon(Icons.abc),
          label: Text(t('glossary_title')),
          onPressed: () {
            Navigator.pop(context);
            showGlossary(parentContext);
          },
        ),
      ]),
    );
  }

  Widget _section(IconData icon, String title, String body) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: kGold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(color: kText, fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 3),
              Text(tidyBreaks(body), style: TextStyle(color: kTextSecondary, fontSize: 14, height: 1.4)),
            ]),
          ),
        ]),
      );
}

/// Strip above a tab whose inputs come from the example patient; takes no
/// space otherwise.
class ExampleBanner extends StatelessWidget {
  final String tabKey;
  const ExampleBanner({super.key, required this.tabKey});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ExampleCase.instance,
        builder: (context, _) {
          if (!ExampleCase.instance.isActive(tabKey)) return const SizedBox.shrink();
          return Material(
            color: kGold,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
              child: Row(children: [
                const Icon(Icons.person_outline, color: Colors.black, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(t('example_banner'),
                      style: const TextStyle(
                          color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.black),
                  onPressed: () {
                    _releaseField(context);
                    ExampleCase.instance.remove(tabKey);
                  },
                  child: Text(t('example_banner_remove'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                ),
              ]),
            ),
          );
        },
      );
}
