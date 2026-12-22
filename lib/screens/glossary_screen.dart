import 'package:material_ui/material_ui.dart';

import '../i18n/app_strings.dart';
import '../i18n/glossary.dart';
import '../widgets/common.dart';

Future<void> showGlossary(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const GlossaryScreen()));

/// List of abbreviations with a filter field. Data: i18n/glossary.dart.
class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});
  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final locale = LocaleNotifier.instance.current;
    final entries = glossaryFor(locale, _query);
    return Scaffold(
      appBar: AppBar(title: Text(t('glossary_title'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                onChanged: (s) => setState(() => _query = s),
                style: TextStyle(color: kText, fontSize: 15),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.filter_list, color: kTextMuted),
                  hintText: t('glossary_filter'),
                  hintStyle: TextStyle(color: kTextMuted),
                  filled: true,
                  fillColor: kCardColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text(t('glossary_empty'), style: TextStyle(color: kTextMuted)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => Divider(color: kDivider, height: 1),
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            flex: 2,
                            child: Text(entries[i].abbr(locale),
                                style: const TextStyle(
                                    color: kGold, fontSize: 15, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 5,
                            child: Text(entries[i].term(locale),
                                style: TextStyle(color: kText, fontSize: 14, height: 1.35)),
                          ),
                        ]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
