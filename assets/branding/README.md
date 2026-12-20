# Icon sources

The app icon since v0.4.44: an anatomical heart with its great vessels; inside
it the letters P and C as two meshing gears (coarse teeth, set diagonally
towards the apex). Dark aubergine background, white heart, dark letters.

**Not listed as an asset in `pubspec.yaml`** and therefore not part of any
build. This folder holds the sources, not a delivery path.

## Sources

| File | Role |
|---|---|
| `pcalc-icon.svg` | full icon, 1024×1024, full bleed — the master |
| `pcalc-icon-foreground.svg` | Android adaptive foreground: heart on transparent, inside the 66 dp safe zone of the 108 dp canvas |
| `pcalc-icon-background.svg` | Android adaptive background: the radial gradient alone |
| `pcalc-icon-monochrome.svg` | Android 13+ themed icon: white silhouette, P and C cut out; only the alpha channel counts |
| `play-store-icon-512.png` | upload for *Play Console → Store listing → App icon* (512×512, opaque; Play applies the corner mask itself) |

The SVGs use gradients, masks and one Gaussian blur (drop shadow); they open
in Inkscape and every current browser. The PNGs in the repository were
rendered from them with `rsvg-convert` at each target size, not scaled down
from one bitmap.

## Where the rendered files live

| Platform | Files | Rendered from |
|---|---|---|
| Android, API 26+ | `mipmap-*/ic_launcher_{foreground,background,monochrome}.png`, `mipmap-anydpi-v26/ic_launcher*.xml` | foreground / background / monochrome SVG at 108 dp |
| Android, API 24–25 | `mipmap-*/ic_launcher.png` (rounded square), `mipmap-*/ic_launcher_round.png` (circle) | full SVG at 48 dp |
| iOS | `ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png` | full SVG, opaque RGB (no alpha — App Store requirement); iOS applies the mask |
| macOS | `macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png` | full SVG in the 824/1024 rounded body of the macOS grid, with shadow |
| Windows runner | `windows/runner/resources/app_icon.ico` (16–256 px) | full SVG, rounded square |
| Web, `purpose: any` | `web/icons/Icon-{192,512}.png` | full SVG, rounded square on transparent |
| Web, `purpose: maskable` | `web/icons/Icon-maskable-{192,512}.png` | full SVG, opaque; the heart stays inside the 80 % safe circle |
| Web, other | `web/apple-touch-icon.png` (180, opaque), `web/favicon.png` (32), `web/favicon.ico` (16/32/48) | full SVG |
| Repository | `assets/icon.png`, `assets/icon_foreground.png`, `assets/icon_background.png`, `assets/icon_rounded.png`, `android/app/src/main/res/ic_launcher_1024.png` | rendered copies for reference, referenced by no build |

`flutter_launcher_icons` is not configured in this project; the platform
files above are the delivered state. Regenerating them from the SVGs needs a
renderer that supports masks and filters (`rsvg-convert`, Inkscape, a
browser).

## When icons change

Raise the cache buster in `web/index.html`, `web/manifest.json`,
`web/sw.js` (`CORE_SHELL`), `web/anatomy.html`, `web/cannulas.html`,
`web/privacy.html` and `lib/utils/web_notifications_web.dart` together
(currently `?v=10`). Otherwise browsers and the service worker keep serving
the old icon, and the web notification icon misses the precache.

History: `?v=8` and `?v=9` belonged to the previous rendered heart with many
small gears. Copies of its v8 favicons used to sit in this folder; they were
removed with v0.4.44.
