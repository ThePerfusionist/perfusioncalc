<div align="center">

# 🫀 PerfusionCalc

**An evidence-based learning app for cardiopulmonary bypass calculations**

[![Version](https://img.shields.io/badge/version-0.5.1-orange?style=flat-square)](https://github.com/ThePerfusionist/perfusioncalc/releases)
[![Platform](https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20Web-brightgreen?style=flat-square)](https://perfusioncalc.de/)
[![License](https://img.shields.io/badge/license-GNU%20GPL%20v3.0-blue?style=flat-square)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-≥%203.47-54C5F8?style=flat-square&logo=flutter)](https://flutter.dev)
[![WebApp](https://img.shields.io/badge/WebApp-live-success?style=flat-square)](https://perfusioncalc.de/)
[![Languages](https://img.shields.io/badge/i18n-EN%20%2F%20DE-blueviolet?style=flat-square)](#-internationalization)
[![Tests](https://img.shields.io/badge/tests-497%20passing-brightgreen?style=flat-square)](test/)
[![PWA](https://img.shields.io/badge/PWA-offline%20capable-5A0FC8?style=flat-square)](#-progressive-web-app)

</div>

---

> **⚠️ Disclaimer**
> **Intended purpose:** PerfusionCalc is intended **exclusively for education and training**
> in perfusion. It lets learners work through published formulas with fictitious or
> textbook cases and trace them to their sources.
>
> It is **not intended for any medical purpose**: not for calculating, cross-checking,
> monitoring or documenting anything for a real patient, and not for diagnosis or
> treatment decisions. It carries no CE marking, is not validated for clinical use and
> comes without any guarantee of accuracy.

---

## 📖 About

PerfusionCalc is a free, open-source mobile and web application for **learning and
teaching** the calculations used in cardiopulmonary bypass — for perfusion students,
trainees, and anyone who teaches or refreshes this knowledge.

All implemented formulas are derived from **peer-reviewed primary literature** —
every formula is traceable to its original publication via the in-app **Source / Quelle**
button. The app covers the full spectrum of perfusion calculations: from basic BSA
and oxygen delivery to goal-directed perfusion thresholds, Severinghaus blood gas
temperature correction, pediatric perfusion parameters, and anatomical heart references.

The app is bilingual (English / German), works fully offline as a Progressive Web App,
runs in any modern browser including privacy-focused browsers without WebGL, and exports
calculation snapshots as PDF for sharing during training sessions.

---

## ✨ Features – 12 Tabs

Tab order: core calculations first, then myocardial
protection, then downstream/derived quantities, and finally the pure reference tabs.

| Tab | Calculations |
|-----|-------------|
| 🫀 **BSA / CO / Hb / Hct** | Body surface area (DuBois), cardiac output, blood volume ♂/♀ (Nadler), a second estimate from a BMI of 30 (Lemmens), expected Hb & Hct after priming |
| 💨 **O₂ Delivery** | CaO₂, CvO₂, Ca-vDO₂, DO₂, DO₂i, VO₂, VO₂i, O₂-ER, min. cardiac output, min. Hb · CO/CI toggle · **DO₂i marked below the goal-directed-perfusion threshold of 272 ml/min/m²** |
| ❄️ **Hypothermia** | Level table (Light/Moderate/Deep/Profound) · **BGA temperature correction (Severinghaus)** |
| 💉 **Cardioplegia** | **Calafiore** – pressure-controlled warm blood cardioplegia: Perfusor rate for an entered pump flow, per-dose K⁺ schedule (dose 1–6), configurable K⁺/Mg²⁺ syringe with mmol/ml ⇄ % entry · **Bretschneider (HTK/Custodiol)** – delivered volume from flow × time · **del Nido** – configurable crystalloid:blood ratio (persisted), mixture, delivery time and dose per kg with the 20 ml/kg recommendation · published re-dose intervals as reference text for all protocols |
| ⚗️ **Electrolytes / Buffer** | Sodium and potassium needs · NaBic 8.4% · TRIS 36.34% |
| 💧 **Ultrafiltration** | Volume to remove to reach a target haematocrit **or** haemoglobin, resulting circulating volume (mass-conservation principle) |
| 🔁 **Resistances** | SVR and PVR in dyn·s/cm⁵ or Wood units from one shared cardiac output |
| 👶 **Pediatric** | Tube sizes (Oldeen) · Perfusion rates (Ramakrishnan) · VA/VV cannula sizes (Finck) · Suggested full ECMO flow for the entered weight (Finck) · Blood volume (Linderkamp) · Transfusion volume (Davies) with a **configurable haematocrit of the red cell concentrate** (persisted, printed in the PDF — the calculated volume scales directly with it) |
| 📏 **Tube Volume & Flow Rate** | Fill volume (ml) for 3/16", 1/4", 3/8", 1/2" per entered length · max. flow and drainage reference table by tube size |
| 📐 **Zoll / Charrière** | Diameter reference table · Ch ↔ mm converter |
| 📊 **Reference Values Pressure** | Haemodynamic pressure reference values with normal ranges |
| ❤️ **Heart Anatomy** | Coronary circulation anterior/posterior · Heart cross-section · Coronary arteries schematic — tap to zoom |

---

## 🌟 Cross-Cutting Features

### 🧭 Getting Started

- **Short guide** on the first start: language selection, then four short pages,
  then the disclaimer. Can be opened again from the menu.
- **Help per tab** via the **?** in the app bar: what the tab is for, what to
  enter, how to read the results.
- **Example patient**, started from the same help: fills the current tab with
  fictitious values. A banner marks the tab and any PDF made from it is labelled
  as an example. Removing it brings back the user's own inputs.
- **Abbreviations** in both languages, with a filter field, in the menu.
- **Favourites:** the star in the menu moves a tab to the front; the first
  favourite opens on start.

### 🧮 Worked Calculations

Every calculated result in the app shows how it comes about: the formula in
words, the same formula with the entered numbers, step by step where there is
more than one, and the source where a formula or constant is taken from a
paper. The formulas are visible before anything is entered, so a result can be
worked out by hand first and compared afterwards. The working starts with the
numbers as they were typed and ends in the unit on the card; where a formula
holds a constant tied to another unit, the conversion is a line of its own. A
unit test evaluates every
printed line like a pocket calculator and compares it with the number on the
card.

### 🌐 Internationalization

The entire app — labels, hints, dialogs, source citations, PDF exports — is available
in **English** and **German**. The language is selected via the burger menu and
persists across sessions. All texts switch live without app restart.

Scientific source references (e.g. "DuBois 1916", "Severinghaus 1979") remain in
the original English to follow international convention.

### 📄 PDF Export

Each calculation tab has an **Export as PDF / Als PDF exportieren** button that
generates a professional, branded PDF snapshot:

- **Header:** PerfusionCalc logo (gold), tab title, export timestamp, and the mark
  "TRAINING – not for real patients"
- **Inputs section:** all entered values
- **Results section:** all computed values
- **Footer:** disclaimer, version, page numbers

PDF language follows the app language. On the **web**, the PDF is downloaded
directly. On **Android/iOS**, a system save dialog opens (Storage Access Framework
on Android, Files app on iOS) — the user picks the destination. No storage
permissions required.

### ✅ Plausibility Ranges

All input fields validate values against medically reasonable ranges. Out-of-range
values are highlighted with a soft orange border and warning icon, but the
calculation continues — useful for teaching scenarios (e.g. discussing extreme
cases in trauma or congenital defects).

Every numeric input is range-checked, including the CO/CI field on the O₂ tab.
The warning tooltip is fully translated (EN/DE).

### 🔀 Selectable Units

| Quantity | Units |
|---|---|
| PO₂, PCO₂ | mmHg · kPa |
| Haemoglobin | g/dl · g/l · mmol/l (monomer, factor 0.6206 [40]) |
| SVR, PVR | dyn·s/cm⁵ · Wood units |

The switch sits on the card itself. The choice applies to that quantity on every
tab and in the PDF, and it persists across sessions. Only the display is
converted: stored values and formulas keep the first unit listed, so switching
never changes a result. The plausibility limits are converted, too, and rounded
outward to what one would write down in that unit: 4–22 g/dl, 40–220 g/l,
2.4–13.7 mmol/l. Blood pressures stay in mmHg.

### 🌓 Light / Dark / System Theme

A theme switcher in the burger menu offers **Light**, **Dark** and **System**
(follows the OS setting, including automatic switching at sunset). The choice
persists across sessions. The gold accent colour stays identical in both themes
for brand recognition.

**Dark is the default on first start, on every platform** — a light
screen is glaring in dimmed rooms.
Only the absence of a stored choice falls back to dark; anyone who picks
*System* or *Light* keeps it across restarts.

### ♿ Accessibility

Icon-only controls (± steppers, AppBar actions, image viewers, unit and protocol
switchers) carry explicit `Semantics` labels, and selectable items report their
selected state — so TalkBack/VoiceOver announce e.g. *"Increase: body weight"* or
*"Light, selected"* instead of an unlabelled button.

### 📑 Combined Report

Beyond the per-tab export, the burger menu offers **Export combined report /
Gesamtbericht exportieren**: a single PDF containing every tab with case values as
its own chapter. Only tabs that actually contain entered values are included —
untouched tabs and fields left at their defaults are skipped, keeping the report
compact.

### 📱 Progressive Web App

The web version is a fully-featured PWA:
- **Offline capable:** a custom service worker precaches the complete build during
  installation — not only what has been visited. The cache name carries the commit
  SHA, so every deployment invalidates it and nobody keeps running an outdated build.
- **No external requests:** Roboto is bundled with the app rather than fetched from
  a font CDN, so the app also renders in networks that block third-party hosts. The
  Content Security Policy allows no other origin, and a check in CI makes sure that
  every character the app shows exists in the bundled fonts.
- **Installable:** add to home screen on iOS, install button in Chrome/Edge on desktop
- **App-like:** runs in standalone window, no browser chrome

### 🔄 Updates

The app points out new versions in a strip above the tabs. It never installs or
reloads anything by itself, because entered values live in memory only.

| Build | How it finds out |
|---|---|
| Web, home screen included | asks perfusioncalc.de at start-up, and weekly while it stays open |
| Android APK | asks GitHub once a week, if the user said yes on the first start; neither answer is preselected |
| Offline package for Windows | asks nobody, points out its age after six months |
| Google Play | asks nobody, Play delivers the updates |

Without a connection the check stays due until it succeeds. The menu has a switch for
the automatic check and **Check for updates** for a check by hand. What is transmitted
and on which legal basis: [docs/UPDATE_CHECK_PRIVACY.md](docs/UPDATE_CHECK_PRIVACY.md).

The way a build is published is set at build time with
`--dart-define=UPDATE_CHANNEL=apk|play|windows` (plus `BUILD_DATE=YYYY-MM-DD` for the
offline package). An APK built without it behaves like the published one. An app bundle
is refused without `UPDATE_CHANNEL=play`, because Google Play allows no update check of
its own.

### 🔒 Release Build Notes

The APK requests one Android permission, `INTERNET`, for the update check.
The bundle for Google Play requests **none at all**. The release workflow verifies both
on the finished files. Both are excluded from
Google cloud backup and device-to-device transfer. Release signing is mandatory
in CI: if the keystore secret is missing, the workflow aborts rather than
producing debug-signed artifacts under a release name.

### 🔬 Browser Compatibility

Tested in privacy-focused browsers (Ungoogled Chromium, Brave on Aggressive Shields,
LibreWolf) with WebGL disabled. On the web, images use `Image.network` with
`webHtmlElementStrategy: prefer` to render via native `<img>` tags in the DOM,
working in any browser regardless of CanvasKit availability; on Android and iOS the
same widget loads from the asset bundle directly and needs no network.

With WebGL unavailable, Flutter falls back to CPU rendering and logs a warning.
Drawing is slower, the calculations are unaffected.

### 🧪 Tests and Verification

**497 tests** across 22 files. Most verify the formulas against published
reference values:
- BSA (DuBois), CO, blood volume (Nadler, Lemmens in obesity)
- CaO₂/CvO₂/DO₂i/VO₂/O₂-ER (Hüfner/Ranucci) with goal-directed perfusion threshold,
  including the guard that keeps an incomplete venous data set from reporting O₂-ER 100 %
- Electrolyte and buffer corrections (Mellemgaard/Astrup · Nahas · Adrogué/Madias)
- Severinghaus 1979 temperature correction (incl. published P50 of 26.86 mmHg),
  Rosenthal 1948 pH coefficient, Henderson-Hasselbalch
- Ultrafiltration mass conservation in both Hct and Hb mode (Klineberg 1984)
- Cardioplegia: Calafiore Perfusor rate against a worked example based on
  Calafiore's publications, per-dose K⁺ schedule, optional magnesium, del Nido
  mixture, Bretschneider volume
- Pediatric transfusion volume (Davies 2007), reproducing the paper's own worked example
- Persisted settings: clamping, restoration after restart, listener behaviour
- PDF generation: real documents are built and checked, including the empty case
  and a forced page break
- Selectable units: every result in every unit against a calculation done in that
  unit from the start, and the limits in all of them
- Line breaks: the whole app at several widths and text sizes, no split words, units
  or ranges
- NaN/Infinity input safety, plausibility ranges, full i18n key coverage

```bash
flutter test
```

Beyond what Dart can check, the repository ships checks for the invariants that
span languages — Dart against YAML, Dart against JavaScript, code against
documentation:

```bash
python3 tool/verify/consistency_check.py     # 21 cross-cutting checks
python3 tool/verify/coverage_report.py       # untested files first
```

On Windows, one command runs everything including the path-traversal test for
the offline server:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\verify\verify-all.ps1
```

Details in [tool/verify/README.md](tool/verify/README.md). The same checks run on
every push and pull request via `.github/workflows/checks.yml`.

---

## 🧮 Formulas

### Body Surface Area & Hemodynamics

| Parameter | Formula | Source |
|-----------|---------|--------|
| BSA | `0.007184 × H^0.725 × W^0.425` | Du Bois & Du Bois, 1916 |
| Cardiac output | `BSA × CI` (CI default 2.4 l/min/m²) | EACTS/EACTAIC/EBCP Guidelines 2024 |
| Blood volume ♂ | `0.3669 × h[m]³ + 0.03219 × kg + 0.6041 L` | Nadler 1962 |
| Blood volume ♀ | `0.3561 × h[m]³ + 0.03308 × kg + 0.1833 L` | Nadler 1962 |
| Blood volume, BMI ≥ 30 | `70 × kg ÷ √(BMI ÷ 22) mL` | Lemmens 2006 |
| Expected Hb ♂/♀ | `Hb × BV / (BV + priming)` | dilution, BV from the rows above |
| Expected Hct ♂/♀ | `Hct × BV / (BV + priming)` | the same |

### Oxygen Delivery & Consumption

| Parameter | Formula | Source |
|-----------|---------|--------|
| CaO₂ | `(Hb × 1.34 × SaO₂/100) + (PaO₂ × 0.0031)` | Hüfner, 1894 |
| CvO₂ | `(Hb × 1.34 × SvO₂/100) + (PvO₂ × 0.0031)` | Hüfner, 1894 |
| DO₂ | `CaO₂ × CO × 10` | de Somer et al., 2011 |
| DO₂i | `CaO₂ × CI × 10` — threshold **> 272 ml/min/m²** | Ranucci et al., 2005 |
| VO₂ | `Ca-vDO₂ × CO × 10` | Fick principle |
| O₂-ER | `VO₂ / DO₂ × 100` | |
| Min. cardiac output | `272 × BSA / (CaO₂ × 10)` | Ranucci et al., 2005 |

### Resistances

| Parameter | Formula |
|-----------|---------|
| SVR | `(MAP − CVP) × 80 / CO` |
| PVR | `(PAP − LAP) × 80 / CO` |

### Hypothermia / BGA Correction (Severinghaus 1979)

| Parameter | Formula |
|-----------|---------|
| PO₂(T) | `PO₂(37) × e^(f(T) × ΔT)` |
| PCO₂(T) | `PCO₂(37) × 10^(0.0185 × ΔT)` |
| pH(T) | `pH(37) − 0.0147 × ΔT` |
| HCO₃⁻ | `0.0307 × PCO₂ × 10^(pH−6.105)` |
| SaO₂ from PaO₂ | `(23400 × (PO₂³+150 × PO₂)⁻¹ + 1)⁻¹` |

### Ultrafiltration / Haemoconcentration

Red-cell mass is conserved during filtration — only plasma water crosses the
membrane — so haematocrit (or haemoglobin) × volume stays constant:

| Parameter | Formula |
|-----------|---------|
| Volume to remove | `V₁ × (1 − Hct₁ / Hct₂)` — identically with Hb |
| Resulting volume | `V₁ − volume removed` |

### Cardioplegia

**Calafiore** — warm blood cardioplegia, delivered pressure-controlled (90–100 mmHg),
so the blood flow varies with coronary/graft resistance. The syringe-pump rate must
track the *current* flow to keep the delivered K⁺ concentration constant:

| Parameter | Formula |
|-----------|---------|
| Perfusor rate | `(K⁺target − K⁺serum) × flow[ml/min] × 60 / (1000 × [K⁺]syringe[mmol/ml])` |
| Syringe [K⁺] | `V(KCl) × c(KCl) / (V(KCl) + V(MgSO₄))` |
| Continuous Mg²⁺ | `Perfusor rate × [Mg²⁺]syringe` |

Per-dose K⁺ target and end-of-dose Mg²⁺ bolus (intermittent, every 15–20 min):

| Dose | Target K⁺ | Mg²⁺ bolus |
|------|-----------|------------|
| 1 | 20 mmol/l | 1 g |
| 2 | 12 mmol/l | 100 mg (may be raised to 500 mg) |
| 3 | 12 mmol/l | 100 mg |
| 4–6 | 12 mmol/l (alt. 10 / 8) | 500 / 100 / 100 mg |

**Bretschneider (HTK/Custodiol)** — single-shot intracellular crystalloid solution.
Delivered volume = `flow × time`. Solution temperature 5–8 °C; perfusion pressure
initially 100–110 mmHg, after cardiac arrest 40–50 mmHg; perfusion time 6–8 min
(re-perfusion 2–3 min); organ protection up to 180 min from a single administration.

**del Nido** — the crystalloid pump leads, the blood pump follows at a fixed ratio.
`p` is the crystalloid share in percent (setting, default 80 = 4:1):

| Parameter | Formula |
|-----------|---------|
| Blood volume | `crystalloid × (100 − p) / p` |
| Total volume | `crystalloid × 100 / p` |
| Blood pump flow | `crystalloid flow × (100 − p) / p` |
| Delivery time | `crystalloid / crystalloid flow` — independent of the ratio |

> **Delivery pressure limits (all protocols):** antegrade max. 70–100 mmHg,
> retrograde max. 50–70 mmHg.

### Pediatric

| Parameter | Source |
|-----------|--------|
| Tube sizes by weight | Oldeen et al., 2020 (AmSECT) |
| Perfusion rate | Ramakrishnan et al., 2023 / Oldeen et al., 2020 |
| VA/VV cannula sizes | Finck et al., APSA Pediatric Surgery NaT |
| Blood volume (premature, infant, child, adolescent) | Linderkamp et al., 1977 |
| Transfusion volume | `Δ Hb × weight × 3 / Hct(RBC unit)` (Davies 2007) — the unit's hematocrit is a setting, default 55 %, and is printed in the PDF |

---

## 📚 Sources

All formulas are traceable via the in-app **Source / Quelle** buttons. The complete
source list is available in [`lib/widgets/common.dart`](lib/widgets/common.dart) under `AppSources`. Numbering matches the in-app citation badges.

| # | Reference |
|---|-----------|
| [1]  | Du Bois D, Du Bois EF. A formula to estimate the approximate surface area if height and weight be known. *Arch Intern Med.* 1916;17(6):863–871. |
| [2]  | Wahba A, Kunst G, De Somer F, et al; EACTS, EACTAIC, EBCP Guidelines Committees. 2024 EACTS/EACTAIC/EBCP Guidelines on cardiopulmonary bypass in adult cardiac surgery. *Br J Anaesth.* 2025;134(4):917–1008. doi:10.1016/j.bja.2025.01.015 |
| [3]  | Silbernagl S, Despopoulos A. *Taschenatlas Physiologie.* 9. Auflage. Stuttgart: Thieme; 2019. |
| [4]  | Nadler SB, Hidalgo JH, Bloch T. Prediction of blood volume in normal human adults. *Surgery.* 1962;51(2):224–232. PMID: 21936146 |
| [5]  | Ranucci M, Romitti F, Isgrò G, et al. Oxygen delivery during cardiopulmonary bypass and acute renal failure after coronary operations. *Ann Thorac Surg.* 2005;80(6):2213–2220. |
| [6]  | de Somer F, Mulholland JW, Bryan MR, Aloisio T, Van Nooten GJ, Ranucci M. O₂ delivery and CO₂ production during cardiopulmonary bypass as determinants of acute kidney injury: time for a goal-directed perfusion management? *Crit Care.* 2011;15(4):R192. doi:10.1186/cc10349 |
| [7]  | Newland RF, Baker RA. Low Oxygen Delivery as a Predictor of Acute Kidney Injury during Cardiopulmonary Bypass. *J Extra Corpor Technol.* 2017;49(4):224–230. doi:10.1051/ject/201749224 |
| [8]  | Newland RF, Baker RA, Woodman RJ, Barnes MB, Willcox TW; Australian and New Zealand Collaborative Perfusion Registry. Predictive Capacity of Oxygen Delivery During Cardiopulmonary Bypass on Acute Kidney Injury. *Ann Thorac Surg.* 2019;108(6):1807–1814. |
| [9]  | Ranucci M, Johnson I, Willcox T, et al. Goal-directed perfusion to reduce acute kidney injury: a randomized trial. *J Thorac Cardiovasc Surg.* 2018;156(5):1918–1927. |
| [10] | Gao P, Liu J, Zhang P, Bai L, Jin Y, Li Y. Goal-directed perfusion for reducing acute kidney injury in cardiac surgery: a systematic review and meta-analysis. *Perfusion.* 2023;38(3):591–599. |
| [11] | Hüfner G. Neue Versuche zur Bestimmung der Sauerstoffcapacität des Blutfarbstoffs. *Arch Anat Physiol (Physiol Abt).* 1894:130–176. |
| [12] | Dijkhuizen P, Buursma A, Fongers TM, Gerding AM, Oeseburg B, Zijlstra WG. The oxygen binding capacity of human haemoglobin. *Pflügers Arch.* 1977;369(3):223–231. doi:10.1007/BF00582188 |
| [13] | Barratt-Boyes BG, Wood EH. Cardiac output and related measurements and pressure values in the right heart and associated vessels, together with an analysis of the hemodynamic response to the inhalation of high oxygen mixtures in healthy subjects. *J Lab Clin Med.* 1958;51(1):72–90. PMID: 13514210 |
| [14] | Skimming JW, Cassin S, Nichols WW. Calculating Vascular Resistances. *Clin Cardiol.* 1997;20(9):805–808. |
| [15] | Mellemgaard K, Astrup P. The quantitative determination of surplus amounts of acid or base in the human body. *Scand J Clin Lab Invest.* 1960;12(2):187–199. doi:10.3109/00365516009062421 |
| [16] | Nahas GG. Use of an organic carbon dioxide buffer in vivo. *Science.* 1959;129(3351):782–783. doi:10.1126/science.129.3351.782 |
| [17] | Adrogué HJ, Madias NE. Hyponatremia. *N Engl J Med.* 2000;342(21):1581–1589. doi:10.1056/NEJM200005253422107 |
| [18] | Severinghaus JW. Simple, accurate equations for human blood O₂ dissociation computations. *J Appl Physiol.* 1979;46(3):599–602. |
| [19] | Bradley AF, Severinghaus JW, Stupfel M. Effect of temperature on PCO₂ and PO₂ of blood in vitro. *J Appl Physiol.* 1956;9(2):201–204. |
| [20] | Severinghaus JW. Blood gas calculator. *J Appl Physiol.* 1966;21(3):1108–1116. |
| [21] | Ashwood ER, Kost G, Kenny M. Temperature correction of blood-gas and pH measurements. *Clin Chem.* 1983;29(11):1877–1885. |
| [22] | Gocoł R, Hudziak D, Bis J, Mendrala K, Morkisz Ł, Podsiadło P, Kosiński S, Piątek J, Darocha T. The Role of Deep Hypothermia in Cardiac Surgery. *Int J Environ Res Public Health.* 2021;18(13):7061. doi:10.3390/ijerph18137061 |
| [23] | Linderkamp O, Versmold HT, Riegel KP, Betke K. Estimation and prediction of blood volume in infants and children. *Eur J Pediatr.* 1977;125(4):227–234. doi:10.1007/BF00493567 |
| [24] | Howie SR. Blood sample volumes in child health research: review of safe limits. *Bull World Health Organ.* 2011;89(1):46–53. |
| [25] | Davies P, Robertson S, Hegde S, Greenwood R, Massey E, Davis P. Calculating the required transfusion volume in children. *Transfusion.* 2007;47(2):212–216. doi:10.1111/j.1537-2995.2007.01091.x |
| [26] | Ramakrishnan K, Kumar TKS, Boston US, Allen J, Knott-Craig CJ. Cardiopulmonary bypass in neonates and infants: advantages of high flow high hematocrit bypass strategy — clinical practice review. *Transl Pediatr.* 2023;12(7):1431–1438. doi:10.21037/tp-23-94 |
| [27] | Oldeen ME, Angona RE, Hodge A, Klein T. American Society of ExtraCorporeal Technology: Development of Standards and Guidelines for Pediatric and Congenital Perfusion Practice (2019). *J Extra Corpor Technol.* 2020;52(4):319–326. doi:10.1051/ject/202052319 |
| [28] | Finck C, et al. Extracorporeal Life Support. *Pediatric Surgery NaT*, American Pediatric Surgical Association, 2025. Pediatric Surgery Library. www.pedsurglibrary.com/apsa/view/Pediatric-Surgery-NaT/829025/all/Extracorporeal_Life_Support |
| [29] | Blausen.com staff. Medical gallery of Blausen Medical 2014. *WikiJournal of Medicine.* 2014;1(2):10. doi:10.15347/wjm/2014.010 (CC BY 3.0). |
| [30] | Klineberg PL, Kam CA, Johnson DC, Cartmill TB, Brown JJ. Hematocrit and blood volume control during cardiopulmonary bypass with the use of hemofiltration. *Anesthesiology.* 1984;60(5):478–480. doi:10.1097/00000542-198405000-00015 |
| [31] | Hensley NB, Colao JA, Zorrilla-Vaca A, et al. Ultrafiltration in cardiac surgery: Results of a systematic review and meta-analysis. *Perfusion.* 2024;39(4):743–751. doi:10.1177/02676591231157970 |
| [32] | Buckberg GD. Strategies and logic of cardioplegic delivery to prevent, avoid, and reverse ischemic and reperfusion damage. *J Thorac Cardiovasc Surg.* 1987;93(1):127–139. PMID: 3540457 |
| [33] | Matte GS, del Nido PJ. History and use of del Nido cardioplegia solution at Boston Children's Hospital. *J Extra Corpor Technol.* 2012;44(3):98–103. doi:10.1051/ject/201244098 |
| [34] | Calafiore AM, Teodori G, Mezzetti A, Bosco G, Verna AM, Di Giammarco G, Lapenna D. Intermittent antegrade warm blood cardioplegia. *Ann Thorac Surg.* 1995;59(2):398–402. doi:10.1016/0003-4975(94)00843-V |
| [35] | Calafiore AM, Pelini P, Foschi M, Di Mauro M. Intermittent Antegrade Warm Blood Cardioplegia: What Is Next? *Thorac Cardiovasc Surg.* 2020;68(3):232–234. doi:10.1055/s-0039-1679925. PMID: 30836397 |
| [36] | Bretschneider HJ. Myocardial protection. *Thorac Cardiovasc Surg.* 1980;28(5):295–302. doi:10.1055/s-2007-1022099 |
| [37] | Bretschneider HJ, Hübner G, Knoll D, Lohr B, Nordbeck H, Spieckermann PG. Myocardial resistance and tolerance to ischemia: physiological and biochemical basis. *J Cardiovasc Surg (Torino).* 1975;16(3):241–260. PMID: 239002 |
| [38] | Gebhard MM, Preusse CJ, Schnabel PA, Bretschneider HJ. Different effects of cardioplegic solution HTK during single or intermittent administration. *Thorac Cardiovasc Surg.* 1984;32(5):271–276. doi:10.1055/s-2007-1023403 |
| [39] | Rosenthal TB. The effect of temperature on the pH of blood and plasma in vitro. *J Biol Chem.* 1948;173(1):25–30. doi:10.1016/S0021-9258(18)35552-2. PMID: 18902367 |
| [40] | Zwart A, van Assendelft OW, Bull BS, England JM, Lewis SM, Zijlstra WG. Recommendations for reference method for haemoglobinometry in human blood (ICSH standard 1995) and specifications for international haemiglobincyanide standard (4th edition). *J Clin Pathol.* 1996;49(4):271–274. doi:10.1136/jcp.49.4.271. PMID: 8655699 |
| [41] | B. Braun Melsungen AG. Natriumchlorid Braun 10 % Konzentrat zur Herstellung einer Infusionslösung – Fachinformation. *Stand Juli 2021.* Zul.-Nr. 6697716.00.00. |
| [42] | B. Braun Melsungen AG. Kaliumchlorid B. Braun 74,5 mg/ml Konzentrat zur Herstellung einer Infusionslösung – Fachinformation. *Stand Juli 2026.* Z.Nr. 1-18536. |
| [43] | Frenkel A, Hassan L, Segal A, Israeli A, Binyamin Y, Zlotnik A, Novack V, Klein M. Estimation of potassium changes following potassium supplements in hypokalemic critically ill adult patients – a patient personalized practical treatment formula. *J Clin Med.* 2021;10(9):1986. doi:10.3390/jcm10091986. PMID: 34063164 |
| [44] | Lemmens HJM, Bernstein DP, Brodsky JB. Estimating blood volume in obese and morbidly obese patients. *Obes Surg.* 2006;16(6):773–776. doi:10.1381/096089206777346673. PMID: 16756741 |

---

## 🚀 Installation

### 🌐 WebApp (no installation required)

Open directly in any browser — works on iPhone, Android, and desktop:

**[https://perfusioncalc.de/](https://perfusioncalc.de/)**

On iPhone/iPad: tap **Share → Add to Home Screen** to install as an app icon.

The PWA service worker caches all assets on first visit, so subsequent loads
work fully offline.

---

### 🤖 Android – Download/Update from Releases

1. Go to **[Releases](https://github.com/ThePerfusionist/perfusioncalc/releases)**
2. Download the **[latest build](https://github.com/ThePerfusionist/perfusioncalc/releases/latest)**
3. Install the `.apk` on your android device

Direct link, always the latest version:
[PerfusionCalc.apk](https://github.com/ThePerfusionist/perfusioncalc/releases/latest/download/PerfusionCalc.apk)

### 🤖 Android – Build APK from Source

This guide walks you through building your own PerfusionCalc APK from source — no
prior Flutter experience required. The process works on **Windows, macOS, and Linux**.

#### Requirements

| Tool | Version | Purpose |
|------|---------|---------|
| [Flutter SDK](https://docs.flutter.dev/get-started/install) | 3.50.2 (pinned in the workflows; at least 3.47) | Build framework |
| [Java JDK](https://adoptium.net/temurin/releases/?version=17) | 17 (Temurin recommended) | Required by Gradle / Android build |
| [Android SDK](https://developer.android.com/studio) | API 36 to compile and as target (Android 16), CMake 3.22.1, NDK 28.2 | Provided via Android Studio or `cmdline-tools`; Gradle downloads missing parts once the SDK licences are accepted |
| [Git](https://git-scm.com/downloads) | any recent | Clone the repository |
| Free disk space | ~ 15 GB | Flutter + Android SDK + build artifacts |

> 💡 The simplest setup is to install **Android Studio**, which bundles the
> Android SDK, platform-tools, and an emulator. Flutter and JDK 17 are installed
> separately.

#### Step 1 – Verify your toolchain

After installing Flutter, run:

```bash
flutter doctor -v
```

Resolve every red **✗** before proceeding. Typical fixes:

- **Android licenses not accepted:** `flutter doctor --android-licenses` (accept all with `y`)
- **JDK not found:** point Flutter to JDK 17 (see Step 3)
- **cmdline-tools missing:** open Android Studio → *SDK Manager → SDK Tools* → check **Android SDK Command-line Tools (latest)** → Apply

#### Step 2 – Clone the repository

```bash
git clone https://github.com/ThePerfusionist/perfusioncalc.git
cd perfusioncalc
flutter pub get
```

#### Step 3 – Configure JDK 17 (only if `flutter doctor` complains)

PerfusionCalc's Gradle build requires **JDK 17**. If your system uses a different
default JDK, point Flutter to JDK 17 explicitly:

```bash
# Windows (PowerShell / CMD)
flutter config --jdk-dir "C:\Program Files\Eclipse Adoptium\jdk-17.0.x-hotspot"

# macOS (Homebrew Temurin)
flutter config --jdk-dir "/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home"

# Linux (Debian/Ubuntu via apt)
flutter config --jdk-dir "/usr/lib/jvm/temurin-17-jdk-amd64"
```

Verify with `flutter doctor -v` — the *Android toolchain* section should report
**Java version OpenJDK Runtime Environment Temurin-17.x.x**.

#### Step 4 – Choose your build variant

| Variant | Command | Use case |
|---------|---------|----------|
| **Debug APK** | `flutter build apk --debug` | Quick test on your own device, includes debug symbols |
| **Release APK (universal)** | `flutter build apk --release` | One APK for all CPU architectures (~ 60 MB, easiest to share) |
| **Release APK (split per ABI)** | `flutter build apk --release --split-per-abi` | Three smaller APKs (arm64-v8a / armeabi-v7a / x86_64), pick the one matching your device |
| **App Bundle** *(Play Store only)* | `flutter build appbundle --release --dart-define=UPDATE_CHANNEL=play` | `.aab` file for Google Play upload — **do not use for sideloading** |

For most users, the **universal release APK** is the right choice:

```bash
flutter build apk --release
```

The first build downloads Gradle and Android dependencies and may take **5–15 minutes**.
Subsequent builds finish in under a minute.

#### Step 5 – Locate your APK

| Variant | Output path |
|---------|-------------|
| Debug | `build/app/outputs/flutter-apk/app-debug.apk` |
| Release (universal) | `build/app/outputs/flutter-apk/app-release.apk` |
| Release (split) | `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` *(and 2 more)* |
| App Bundle | `build/app/outputs/bundle/release/app-release.aab` |

> ℹ️ Without your own signing key, release APKs are signed with Flutter's **debug
> key**. They install fine for personal use but cannot be published to the Play
> Store. To sign with your own key, see the next section.

#### Step 6 *(optional)* – Sign your release APK with your own key

Required only if you want to publish or distribute the APK officially:

```bash
# Generate a keystore (one-time, keep the .jks file safe!)
keytool -genkey -v -keystore ~/perfusioncalc-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias perfusioncalc
```

Create `android/key.properties` (do **not** commit this file):

```properties
storePassword=<your-password>
keyPassword=<your-password>
keyAlias=perfusioncalc
storeFile=/absolute/path/to/perfusioncalc-release.jks
```

Then rebuild: `flutter build apk --release`. Verify the signature with
`apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk`.

#### Step 7 – Install the APK on your Android device

**Option A — direct transfer:** Copy the `.apk` file via USB, cloud storage, or
messenger to your phone, then tap it. You may need to enable
*Settings → Apps → Special access → Install unknown apps* for your file manager.

**Option B — via ADB (developer mode required):**

```bash
adb install build/app/outputs/flutter-apk/app-release.apk

# Reinstall while keeping app data
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

#### Troubleshooting

| Symptom | Solution |
|---------|----------|
| `Execution failed for task ':app:checkDebugAarMetadata'` | Update Flutter: `flutter upgrade` and run `flutter clean` |
| `Unsupported class file major version 65` | JDK > 17 in use — switch to JDK 17 (Step 3) |
| `SDK location not found` | Set `ANDROID_HOME` env var, or create `android/local.properties` with `sdk.dir=/path/to/Android/sdk` |
| `App not installed` on device | Uninstall any previous PerfusionCalc version first — different signing keys conflict |
| Build hangs at "Running Gradle task" | First build downloads ~ 1 GB; check your internet connection and wait |
| `cmdline-tools component is missing` | Android Studio → SDK Manager → SDK Tools → install **Android SDK Command-line Tools (latest)** |

After a failed build, always try `flutter clean && flutter pub get` before reporting an issue.

---

### 🍎 iOS – App Store / TestFlight

> iOS requires an **Apple Developer Account** ($99/year) and cannot be built without macOS or a CI/CD service.

#### Option A: WebApp (recommended, no account needed)

The WebApp works fully in Safari on iPhone/iPad.
Open [https://perfusioncalc.de/](https://perfusioncalc.de/)
and use **Share → Add to Home Screen** for an app-like experience.

#### Option B: Build via Codemagic CI/CD (no Mac required)

1. **Apple Developer Account:** enroll at [developer.apple.com](https://developer.apple.com/programs/enroll/) ($99/year)
2. **Fork or clone** this repository to your GitHub account
3. **Codemagic:** sign up at [codemagic.io](https://codemagic.io) → connect GitHub → add this repo
4. **Configure workflow:**
   - Platform: iOS
   - Flutter channel: stable
   - Build for: App Store
5. **Code signing:** App Store Connect API Key → upload to Codemagic → enable Automatic signing
6. **Start build** → IPA is built on Apple Silicon VMs in the cloud → uploaded to TestFlight automatically

Codemagic free tier includes **500 build minutes/month** — sufficient for occasional updates.

#### Option C: Build on macOS (if you have access)

```bash
flutter build ipa --release
# Open Xcode → Organizer → Distribute App
```

---

### 💾 Offline Use on a Windows PC (no internet)

A ready-to-run bundle is attached to every **release**, next to the Android
APK: `PerfusionCalc-Offline-Windows-vX.Y.Z.zip`. Copy the folder to the offline
machine and run `start.bat`. It contains the app, a
portable web server and a PowerShell fallback for machines where running an
unknown `.exe` is blocked.

See **[OFFLINE_WINDOWS.md](OFFLINE_WINDOWS.md)** for details and for building
the bundle by hand.

### 🌐 WebApp – Self-Hosted Deployment

```bash
# Same flags as .github/workflows/deploy.yml
flutter build web --wasm --release --no-web-resources-cdn --base-href / --pwa-strategy=none

# Deploy: drag build/web/ folder to netlify.com/drop
# OR push to GitHub → GitHub Actions deploys automatically (see .github/workflows/deploy.yml)
```

The two extra flags matter: without `--no-web-resources-cdn` the app fetches its
graphics library from a CDN, which the Content Security Policy blocks; without
`--pwa-strategy=none` Flutter adds a second service worker for the same scope. The
workflow also stamps the commit SHA and the precache list into `sw.js`. A build made
by hand lacks both, so it is not fully available offline.

---

## 🏗️ Project Structure

```
lib/
├── main.dart                       # App entry, tabs, drawer, theme/language switcher,
│                                   #   combined-report export
├── i18n/
│   ├── app_strings.dart            # All EN/DE translations + LocaleNotifier
│   ├── glossary.dart               # List of abbreviations (EN/DE)
│   └── material_labels.dart        # Copy menu labels (Copy/Kopieren …) in the app language
├── models/
│   ├── patient_data.dart           # All calculation formulas (single source of truth)
│   ├── calafiore_syringe.dart      # Composition of the Calafiore syringe, resulting K⁺/Mg²⁺
│   ├── cardioplegia_settings.dart  # Persisted: del Nido ratio, Calafiore syringe
│   ├── transfusion_settings.dart   # Persisted: haematocrit of the red cell concentrate
│   ├── finck_cannula_tables.dart   # Finck 2025 V-A/V-V cannula tables (transcribed data)
│   ├── bga_model.dart              # Severinghaus BGA temperature correction
│   ├── calculation_steps.dart      # Worked calculations shown below the results
│   ├── example_case.dart           # Example patient: fill, restore, PDF marking
│   ├── favourite_tabs.dart         # Persisted favourites, tab order
│   ├── intro_state.dart            # "Short guide shown" flag
│   ├── ranges.dart                 # Plausibility ranges for input validation
│   ├── update_check.dart           # When to look for a new version, what to show
│   └── unit_settings.dart          # Selectable display units (kPa, g/l, mmol/l, WU), limits
├── theme/
│   └── app_theme.dart              # ThemeNotifier (Light/Dark/System) + ThemeData
├── screens/
│   ├── intro_screen.dart           # Short guide (language + four pages)
│   ├── glossary_screen.dart        # List of abbreviations
│   ├── bsa_screen.dart
│   ├── o2_delivery_screen.dart
│   ├── hypothermia_screen.dart     # Includes Severinghaus BGA correction
│   ├── cardioplegia_screen.dart    # Calafiore, Bretschneider, del Nido
│   ├── electrolytes_screen.dart
│   ├── ultrafiltration_screen.dart
│   ├── resistances_screen.dart
│   ├── pediatric_screen.dart
│   ├── tube_volume_screen.dart     # Tube volume + flow/drainage reference table
│   ├── zoll_chairre_screen.dart
│   ├── reference_pressure_screen.dart
│   └── heart_anatomy_screen.dart
├── utils/
│   ├── decimal_input_formatter.dart # Decimal entry with comma or point
│   ├── external_link.dart          # Opens browser / mail program (info dialog)
│   ├── line_breaks.dart            # Keeps number and unit, ranges etc. on one line
│   ├── step_clamp.dart             # Limits of the ± buttons
│   ├── update_platform*.dart       # Asks the web server or GitHub for the latest version
│   ├── pdf_export.dart             # Central PDF generator (Roboto-based)
│   ├── pdf_download_web.dart       # Browser download via Blob + <a download>
│   └── pdf_download_stub.dart      # Mobile/desktop save dialog (file_picker)
└── widgets/
    ├── common.dart                 # InputCard, ResultCard, SourceButton, PdfExportButton,
    │                               #   BrowserSafeImage, AppSources, theme colour tokens
    ├── tab_help.dart               # "?" help per tab + example patient banner
    ├── update_hint.dart            # Update strip, menu row, dialogs
    ├── unit_cards.dart             # InputCard/ResultCard with unit switch
    ├── reference_table.dart        # Small reference table, columns fitted to their content
    └── frozen_column_table.dart    # Wide reference table with a fixed first column

PROJECT_STATE.md                    # Compact maintainer context: conventions,
                                    #   architecture, formulas, open items

test/
├── patient_data_test.dart          # BSA, CO, BV, Hb, DO₂, electrolytes, etc.
├── bga_model_test.dart             # Severinghaus temperature correction
├── calculation_steps_test.dart     # Recalculates every worked calculation shown
├── ranges_test.dart                # Plausibility range validation
├── reference_tables_test.dart      # Finck tables, wide table with a fixed column
├── cardioplegia_*_test.dart, transfusion_settings_test.dart, unit_settings_test.dart,
│   theme_notifier_test.dart        # Persisted settings, unit switches
├── decimal_input_formatter_test.dart, input_card_stepper_test.dart, step_clamp_test.dart
├── update_check_test.dart          # Who asks which server when, hints, switch, dialogs
├── onboarding_test.dart, info_dialog_test.dart, source_dialog_test.dart,
│   resistances_screen_test.dart, tabs_test.dart   # Screens and dialogs
├── line_breaks_test.dart           # No split words, units or ranges anywhere in the app
├── pdf_export_test.dart            # PDF rows, sections, page breaks
├── i18n_test.dart                  # Translation key coverage
└── shown_text.dart                 # Helper: finds a text as it is displayed

assets/
├── fonts/                          # Roboto Regular/Bold/Italic, for app and PDF
├── intro_icon.png, o2_chart.png
├── finck_va.jpg, finck_vv.jpg      # Finck originals (web/cannulas.html; in-app as tables)
├── branding/                       # App icon sources (SVG), store icon
├── heart_anterior.jpg, heart_posterior.jpg, heart_cross_section.jpg
└── coronary_arteries.jpg
```

---

## 🛠️ Built With

- [Flutter](https://flutter.dev) ≥ 3.47 (built with 3.50.2) — cross-platform framework
- [material_ui](https://pub.dev/packages/material_ui) / [cupertino_ui](https://pub.dev/packages/cupertino_ui) — Flutter's widget libraries, separate packages since Flutter 3.47
- [shared_preferences](https://pub.dev/packages/shared_preferences) — locale & settings persistence
- [pdf](https://pub.dev/packages/pdf) — PDF generation
- [file_picker](https://pub.dev/packages/file_picker) — native save dialog on Android/iOS
- [url_launcher](https://pub.dev/packages/url_launcher) — opens the repository and contact links of the info dialog
- [web](https://pub.dev/packages/web) — DOM access for browser PDF download

---

## 🤝 Contributing

Contributions, suggestions, and bug reports welcome. Please open an issue or pull request on GitHub.

When proposing new formulas, please include the **primary peer-reviewed source**.
PerfusionCalc only accepts calculations with verifiable, citable origins.

---

## ✉️ Contact

Questions, bug reports or feedback on the content: **perfusioncalc@unbox.at**

For reproducible bug reports, please use the bug report form on GitHub or
include the app version (info button at the top right), the platform (website,
Android, offline package for Windows) and the tab concerned. Never send data of a
real patient.

---

## 🔒 Privacy

Through the app the developer receives and stores no personal data: no accounts, no analytics, no
tracking, no advertising identifiers. Values you enter are held in memory only and are
never persisted or transmitted. Loading the web app and the weekly update check of the
Android APK go through GitHub, which processes the IP address. The APK asks for consent
first, and the version for Google Play has no network permission at all.

Full policy: [privacy_policy.md](privacy_policy.md) ·
online at [perfusioncalc.de/privacy.html](https://perfusioncalc.de/privacy.html) ·
[legal notice (Impressum)](https://perfusioncalc.de/impressum.html)

---

## 📄 License

Copyright (C) 2026 ThePerfusionist

This project is licensed under the **GNU General Public License v3.0**.
See the [LICENSE](LICENSE) file for details.

---

<div align="center">

*Created with 🤖 AI assistance · For educational use only · Not for use on patients*

[![GitHub](https://img.shields.io/badge/GitHub-ThePerfusionist%2Fperfusioncalc-181717?style=flat-square&logo=github)](https://github.com/ThePerfusionist/perfusioncalc)

</div>
