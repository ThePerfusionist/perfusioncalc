import 'package:material_ui/material_ui.dart';
import '../widgets/common.dart';
import '../i18n/app_strings.dart';
import '../utils/line_breaks.dart';

class HeartAnatomyScreen extends StatelessWidget {
  const HeartAnatomyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          const SizedBox(height: 8),

          // ── 1. Anterior view ───────────────────────────────────────────────
          _sectionTitle(t('anat_coronary_ant')),
          const SizedBox(height: 8),
          _imageCard(
            assetPath: 'assets/heart_anterior.jpg',
            caption: t('anat_desc_ant'),
            isSvg: false,
          ),

          const SizedBox(height: 20),

          // ── 2. Posterior view ──────────────────────────────────────────────
          _sectionTitle(t('anat_coronary_post')),
          const SizedBox(height: 8),
          _imageCard(
            assetPath: 'assets/heart_posterior.jpg',
            caption: t('anat_desc_post'),
            isSvg: false,
          ),

          const SizedBox(height: 20),

          // ── 3. Cross-section ───────────────────────────────────────────────
          _sectionTitle(t('anat_cross_section')),
          const SizedBox(height: 8),
          _imageCard(
            assetPath: 'assets/heart_cross_section.jpg',
            caption: t('anat_desc_cross'),
            isSvg: false,
            whiteBg: true,
          ),

          const SizedBox(height: 20),

          // ── 4. Coronary arteries schematic ───────────────────────────────
          // Vorher als SVG, konvertiert zu JPG (1600x1029, 252 KB) wegen
          // besserer Browser-Kompatibilitaet mit BrowserSafeImage.
          _sectionTitle(t('anat_coronary_arteries')),
          const SizedBox(height: 8),
          _imageCard(
            assetPath: 'assets/coronary_arteries.jpg',
            caption: t('anat_desc_schema'),
            isSvg: false,
            whiteBg: true,
          ),

          const SizedBox(height: 16),

          // ── Source ────────────────────────────────────────────────────────
          SourceButton(refs: [
            AppSources.blausenMedical,
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  // ── Section title identical to other tabs ─────────────────────────────────
  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.bold),
  );

  // ── Image card with caption and zoom dialog ───────────────────────────────
  Widget _imageCard({
    required String assetPath,
    required String caption,
    required bool isSvg,
    bool whiteBg = false,
  }) {
    return Builder(
      builder: (context) => Semantics(
        button: true,
        label: t('anat_tap_zoom'),
        child: GestureDetector(
        onTap: () => _showFullscreen(context, assetPath, isSvg, whiteBg: whiteBg),
        child: Container(
          decoration: BoxDecoration(
            color: kCardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kDivider),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Image with max-height so it doesn't blow up on wide screens.
            // Uses BrowserSafeImage which renders via webHtmlElementStrategy:
            // prefer (a native <img> in the DOM), so it works in browsers
            // without WebGL (privacy browsers, fingerprinting protection).
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: Container(
                  color: whiteBg ? Colors.white : null,
                  child: BrowserSafeImage(
                    assetPath: assetPath,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            // Caption + zoom hint
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  tidyBreaks(caption),
                  style:  TextStyle(color: kTextSecondary, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 6),
                Row(children: [
                   Icon(Icons.zoom_in, color: kTextGhost, size: 14),
                  const SizedBox(width: 4),
                  Text(t('anat_tap_zoom'), style:  TextStyle(color: kTextGhost, fontSize: 11)),
                ]),
              ]),
            ),
          ]),
        ),
        ),
      ),
    );
  }

  // ── Full-screen zoom dialog ───────────────────────────────────────────────
  void _showFullscreen(BuildContext context, String assetPath, bool isSvg,
      {bool whiteBg = false}) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: whiteBg ? Colors.white : const Color(0xFF0A0A0A),
        insetPadding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Stack(children: [
          // Zoomable image
          Padding(
            padding: const EdgeInsets.all(4),
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 6.0,
              child: Center(
                child: BrowserSafeImage(assetPath: assetPath, fit: BoxFit.contain),
              ),
            ),
          ),
          // Close button
          Positioned(
            top: 8, right: 8,
            child: Semantics(
              button: true,
              label: t('a11y_close_fullscreen'),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2C),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 18),
                ),
              ),
            ),
          ),
          // Zoom hint
          Positioned(
            bottom: 12, left: 0, right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  t('anat_pinch_zoom'),
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
