# PerfusionCalc – working context

> Compact project state, meant as working memory. **Read this first** before
> searching the tree — it saves re-deriving structure, conventions and
> decisions. Keep it up to date with every change.

**State:** v0.5.1+80 · 12 tabs · **497 tests** (22 files, incl. widget tests) · i18n complete
EN+DE (guarded by a parity test) · contact: perfusioncalc@unbox.at

---

## 1. Working agreement

| Rule | Reason |
|---|---|
| Always deliver a **complete cumulative ZIP** of every file ever changed | partial diffs caused `flutter analyze` errors in the past |
| **No Dart is delivered that has not been through `flutter analyze` and `flutter test`** — a cloud session can install the pinned SDK (archive and SHA-256 from `storage.googleapis.com`, done since v0.4.42) | without a toolchain: describe the change, deliver no Dart as ready-to-paste |
| The maintainer runs `flutter analyze` / `flutter test` before he pushes | his run and CI on the pinned SDK stay the reference, even when the assistant compiled too |
| **The assistant has read access only** — the maintainer commits, pushes and tags | fetch before starting: another session may have published a version meanwhile |
| A delivery that replaces an earlier one of the same version gets a **new file name** (`-v2`, `-v3`) | otherwise the older download is the one that gets committed |
| Verify formulas numerically **before** implementing them | people learn from these numbers — a plausible wrong one does damage |
| **Peer-reviewed primary sources only**, no textbooks | explicit maintainer requirement |
| A ZIP cannot delete files → list deletions explicitly in the accompanying text | packaging can only add and overwrite |
| **Every delivery comes with a commit description**: title plus one short line per file, deleted files included | the maintainer matches changes to versions by it (request of 23 December 2026) |
| **Never ship a generated file that cannot be correct here** (`pubspec.lock`) | see § 5, rule 15 |

### Standard verification after every change

```bash
python3 tool/verify/consistency_check.py     # 21 cross-language checks
flutter analyze && flutter test              # assistant before delivery, maintainer before the push
```

On Windows, one command runs everything including the offline server's
path-traversal test:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\verify\verify-all.ps1
```

### Traps learned the hard way

- **Never create a field just to prevent tree shaking.** A write-only field
  triggers `unused_field`. Give the object a real use instead (e.g.
  `Notification.onclick`) — that satisfies both goals.
- **CI is stricter than local analysis.** `flutter analyze --no-fatal-warnings`
  lets warnings through but exits 1 on **info** lints, and CI may run a newer
  Flutter than the local install. "No issues found" locally is not a
  guarantee.
- **Count tests across all files**, not just `patient_data_test.dart`.
- **Every scripted patch needs `assert <anchor> in s`.** A replacement
  without an assertion fails silently.
- **Never delete code by index slice.** Removing `_phaseBtn` that way also
  removed two neighbouring methods; bracket balance stayed intact and the
  error only surfaced in the maintainer's `flutter analyze`. Use targeted
  `str_replace` on the complete method body.
- **Check the ZIP contents, not the source folder:** `unzip -l <zip> | grep -i workflow`.
  Excluding `.*` once dropped `.github/` from every package unnoticed.

---

## 2. Architecture

```
lib/
  main.dart              MainScreen, kTabs, TabController, drawer,
                         theme/language switch, _exportCombinedReport()
  models/
    patient_data.dart    central case data + ALL calculation formulas (getters)
    bga_model.dart       Severinghaus temperature correction (own model)
    ranges.dart          plausibility ranges (UI warning only, never blocking)
    cardioplegia_settings.dart      persisted del Nido mixing ratio + Calafiore syringe
    calafiore_syringe.dart          pure value object: syringe composition + derived [K+]/[Mg2+]
    calculation_steps.dart           worked calculations below the results (§ 7.5w)
    transfusion_settings.dart        persisted RBC unit haematocrit
    unit_settings.dart               persisted display units (§ 7.5q)
    example_case.dart                example patient: fill, restore, PDF marking
    favourite_tabs.dart              persisted favourites + tab order
    intro_state.dart                 "short guide shown" flag
    update_check.dart                when to look for a new version, what to show (§ 7.5ac)
    finck_cannula_tables.dart        Finck 2025 V-A/V-V cannula tables (transcribed)
  i18n/app_strings.dart  EN/DE maps + t() helper + LocaleNotifier
  i18n/glossary.dart     list of abbreviations, EN/DE
  i18n/material_labels.dart  copy-menu labels (Copy/Kopieren …) via t()
  theme/app_theme.dart   ThemeNotifier (system/light/dark) + buildAppTheme()
  widgets/frozen_column_table.dart  wide reference table, fixed first column
  widgets/reference_table.dart  small reference table, columns fitted to content
  widgets/common.dart    InputCard, ResultCard, SectionHeader,
                         PdfExportButton, SourceButton, AppSources, colour tokens
  widgets/tab_help.dart  "?" help per tab + example patient banner
  widgets/unit_cards.dart  UnitInputCard, UnitResultCard, RebuildOnUnitChange
  widgets/update_hint.dart  update strip, menu row with switch, dialogs
  utils/                 pdf_export, step_clamp, decimal_input_formatter,
                         external_link, line_breaks,
                         update_platform (interface, _io: GitHub, _web: version.json)
  screens/*.dart         one screen per tab, plus intro_screen (short guide)
                         and glossary_screen
test/                    22 files, 497 tests
tool/verify/             consistency_check.py, coverage_report.py, verify-all.ps1
tool/offline/            start.bat, serve.ps1, test-serve.ps1, LIESMICH.txt
```

### State handling

- `PatientData` and `BgaModel` live in `MainScreen` and are passed down, which
  is why `_exportCombinedReport()` can reach them directly.
- Screens call `setState` locally and report nothing to `MainScreen`. A
  global rebuild was the cause of stuttering while typing.

### Critical pitfalls

- **`TabController(length:)` == `MainScreen.kTabs.length` == number of
  `TabBarView` children.** The controller now derives its length; the report
  candidate list is bound to `kTabs` by a test.
- **No `const`** on widgets that call `t()`, otherwise the language switch
  does not rebuild them.
- Colour tokens in `common.dart` are **getters** (theme dependent), not
  `const` — so `Color?` plus `?? kText` in default parameters.
- `debugPrint`, never `print` (lint `avoid_print`).
- **Values in models and formulas are always in the base unit.** A field for
  PO₂, PCO₂, Hb or a resistance is a `UnitInputCard` /
  `UnitResultCard`, its PDF row a `PdfRow.quantity`, never a hard-coded unit.
  Its working starts and ends in the **selected** unit, its limits come from
  `DisplayUnit.limits()` (§ 7.5ab).

---

## 3. Tabs (order in `MainScreen.kTabs`)

1. BSA/CO/Hb/Hct · 2. O₂ delivery · 3. Hypothermia/BGA · 4. **Cardioplegia**
5. Electrolytes/buffers · 6. Ultrafiltration · 7. Resistances · 8. Pediatrics
9. Tube volume & flow · 10. Zoll/Charrière · 11. Reference pressures ·
12. Cardiac anatomy

**Combined report** (`buildCombinedReportCandidates`): the patient-related
tabs, filtered by "at least one row ≠ `—`". Tabs 11 and 12 are pure reference
material and deliberately excluded (`kNonComputingTabKeys`); a test asserts
exactly that difference.

⚠️ PDF rows must therefore **never be rendered unconditionally from
defaults** — otherwise the tab counts as filled forever. See the
`_hasCalafioreInput()` pattern and `resultIf()`.

---

## 4. Cardioplegia tab

Protocol selection via `_kVisibleProtocols`. **Visible: Calafiore,
Bretschneider, del Nido.** Buckberg is hidden; code, tests and formulas remain
so re-enabling is a one-line change.

### Calafiore (pressure controlled, warm blood cardioplegia)

Whole blood as carrier, K⁺ (+Mg²⁺) titrated continuously by syringe pump.
Because it is pressure controlled (90–100 mmHg) rather than flow controlled,
the flow varies — so the pump rate has to follow the **current** flow to keep
the concentration constant.

```
pump rate [ml/h] = (target K⁺ − serum K⁺) × flow[ml/min] × 60 / (1000 × [K⁺]syringe[mmol/ml])
```

Verified against the worked example of the spreadsheet the calculation started
from, which is based on Calafiore's published studies (serum 5.0 → target 10,
200 ml/min, 2 mmol/ml ⇒ **30.0 ml/h**, exact).

Dose-dependent targets (intermittent, every 15–20 min):

| Dose | Target K⁺ | Mg²⁺ bolus (separately, at the end) |
|---|---|---|
| 1 | 20 mmol/l | 1 g |
| 2 | 12 | 100 mg (500 mg if needed) |
| 3 | 12 | 100 mg |
| 4–6 | 12 (alt. 10 / 8) | 500 / 100 / 100 mg |

Syringe: total KCl volume + concentration (14.9 % = 2 mmol/ml), **Mg
optional** (500 mg/ml MgSO₄·7H₂O = 20 mmol per 10 ml ≈ 2.0 mmol/ml ≈ 50 %
w/v). Example: 40 ml KCl + 10 ml Mg ⇒ 1.6 mmol/ml K⁺, 0.4 mmol/ml Mg²⁺.
Concentration fields have a built-in mmol/ml ⇄ % switch (molar masses KCl
74.55 / MgSO₄·7H₂O 246.47).

**The syringe is a persisted setting (v0.4.38)**, like the del
Nido share: composition and entry unit live in `CardioplegiaSettings`, the
value object is `CalafioreSyringe`, and `calafiorePerfusorRate(syringe)` /
`calafioreMgDeliveryRate(syringe)` take it as a parameter. No shipped default:
a fresh install starts blank. See § 7.5d for the two rules that come with it.

Screen order: dose („Gabe") → target K⁺ / Mg bolus → flow +
serum K⁺ → results („Kardioplegievolumen") → syringe. On every protocol the
grey info box (`_protocolInfoLines()`) sits directly above the PDF export.

`calafioreDeltaK` is clamped at 0: when the serum potassium already meets the
target, the correct answer is "0 ml/h, no supplementation needed" — and that
statement now reaches the PDF as a row note, not as "—".

### Bretschneider (HTK/Custodiol)

Single dose, intracellular crystalloid. One calculation only:
`volume = flow × time`. Notes: 5–8 °C · perfusion pressure initially
100–110 mmHg, 40–50 mmHg after arrest · perfusion 6–8 min (re-perfusion
2–3 min) · organ protection up to 180 min.

### del Nido (mixture + delivery time)

Follower principle: crystalloid pump 100 %, blood pump 25 % ⇒ mechanically
4:1. `blood = crystalloid/4` · `total = crystalloid × 1.25` ·
`blood flow = flow × 0.25` · `total flow = flow × 1.25` ·
`time = crystalloid/flow`.

The **mixing ratio is a persisted setting**
(`models/cardioplegia_settings.dart`), not case data. Entered as the
crystalloid share in % (50–95, default 80 = 4:1); blood share, ratio and
follower % are derived and shown read-only. The del Nido formulas in
`PatientData` are therefore **methods taking the share as a parameter**, not
getters — which keeps `PatientData` free of singleton dependencies and
testable. At 80 % the numbers match the old 4:1 values exactly (backward
compatibility covered by a test).

### No timer, no alarm

Removed in v0.4.51 (§ 7.5p). The published re-dose intervals are reference text
in the grey info box. **Do not reintroduce a stopwatch, reminder or
notification**: it is the part that spoke most clearly for use during surgery.

**Windows build:** plugins need symlink support → enable developer mode
(`start ms-settings:developers`).

### Application pressure (protocol independent, key `cardio_pressure_limits`)

Antegrade max. 70–100 mmHg, retrograde max. 50–70 mmHg. Bretschneider shows
its protocol-specific pressure instead.

---

## 5. Formulas and sources (quick reference)

| Area | Formula/value | Primary source |
|---|---|---|
| BSA | DuBois 1916 | DuBois & DuBois, Arch Intern Med 1916 |
| CI default 2.4 | – | Wahba et al., EACTS/EACTAIC/EBCP, Br J Anaesth 2025 |
| DO₂i threshold **272** ml/min/m² | warning via `ResultCard.warnBelow` | Ranucci et al., Ann Thorac Surg 2005;80:2213 |
| Blood volume | 0.3669×h³+0.03219×kg+0.6041 (♂) / 0.3561×h³+0.03308×kg+0.1833 (♀), h in m | Nadler 1962 |
| Blood volume, BMI ≥ 30 | 70×kg ÷ √(BMI ÷ 22), in ml | Lemmens 2006 |
| Expected Hb/Hct after priming | X × BV / (BV + priming) | same dilution law for both |
| BGA temperature correction | PaO₂ f(T), PCO₂ 0.0185, **pH 0.0147** | Severinghaus 1958/1979; pH constant = **Rosenthal 1948** (not Bradley) |
| O₂ dissociation | S = ((PO₂³+150·PO₂)⁻¹×23400+1)⁻¹, P50 Eq.1 = 26.86 | Severinghaus, J Appl Physiol 1979 |
| Ultrafiltration | Hct₁×V₁ = Hct₂×V₂ (also with Hb) | Klineberg et al., Anesthesiology 1984;60:478 · Hensley et al., Perfusion 2024 |
| Na⁺, K⁺, Ca²⁺ need | (target − current) × kg × 0.2 l/kg ÷ mmol/ml of the solution | Na⁺: Adrogué/Madias 2000 as listed in the app; factor and K⁺/Ca²⁺ see § 6 |
| NaBic, TRIS | −BE × kg × 0.3 l/kg ÷ 1 or 3 mmol/ml | Mellemgaard & Astrup, Scand J Clin Lab Invest 1960 · Nahas, Science 1959 |
| Pediatric transfusion | weight × ΔHb × 3 / Hct(RBC unit, a **fraction**) | Davies et al., Transfusion 2007;47:212 |
| Cardioplegia Buckberg | 4:1 blood:crystalloid, 15–20 min | Buckberg, J Thorac Cardiovasc Surg 1987;93:127 |
| Cardioplegia del Nido | 4:1 crystalloid:blood, max. 1000 ml | Matte & del Nido, J Extra Corpor Technol 2012;44:98 |
| Cardioplegia Calafiore | see above | Calafiore et al., Ann Thorac Surg 1995;59:398 · Thorac Cardiovasc Surg 2020;68:232 |
| Bretschneider | see above | Bretschneider, Thorac Cardiovasc Surg 1980;28:295 · J Cardiovasc Surg 1975;16:241 · Gebhard et al. 1984;32:271 |

---

## 6. Open points

| Item | Status |
|---|---|
| **Nadler instead of the weight-only blood volume approximation** | done in v0.4.54, see § 7.5y. Height is now a mandatory input for the blood volume and the expected Hb/Hct. Open within it: the BMI threshold of 30 for the second card is set, not derived, and the approach over the lean body mass (Boer 1984) was not pursued because the conversion factor could not be verified against the primary text. |
| **Play Store closed testing** (20 testers / 14 days) | paused by the maintainer until the legal questions are settled (December 2026). Package `com.perfusioncalc`, `versionCode` must increase strictly. |
| **Play Store listing icon** | open since v0.4.44: upload `assets/branding/play-store-icon-512.png` under *Store listing → App icon*. The launcher icon inside the app bundle does not update the listing. |
| **Play Data safety form** | fill in using `docs/PLAY_DATA_SAFETY.md`. Category **Education**, not Medical. Upload the `.aab`, never the `.apk`: only the APK has `INTERNET`. |
| **Legal review** | done with Claude on 31 December 2026, see § 7.5ae and `docs/UPDATE_CHECK_PRIVACY.md`, section 6. For a real lawyer: hosting on GitHub Pages without a processing agreement, and the medical device question. |
| **Update check on real devices** | done for the APK on 31 December 2026: update to v0.5.0 on a Samsung phone and on an emulator with Android 17, through the request to github.com. The home screen version on an iPhone or iPad is still untested, Chromium passed. |
| **Android developer verification** | from 2027 Google wants every app registered by a verified developer, APKs outside Play included, before it can be installed or updated. To check in the Play Console whether `com.perfusioncalc` is registered with the key of the APK. |
| **RBC unit haematocrit 0.55** | deliberately left as is. Configurable in the pediatric tab since v0.4.4 and printed in the PDF. |
| **Postal address in the legal notice** | **open, a legal obligation** (section 18(1) MStV). The maintainer does not want to publish his home address. `web/impressum.html` stands ready, the address goes in there and nowhere else. The consistency check warns until then. |
| **Finck transcription (v0.4.40)** | to confirm by the maintainer: „VAD 12210" at 15–16 kg (V-V) kept verbatim, probably VAK; reading of the merged Avalon cells (23 Fr 17–30 kg, 27 Fr 31–50 kg, 31 Fr from 51 kg). See § 7.5e. |
| **Source for 0.2 l/kg (Na⁺, K⁺)** | settled in v0.4.54, see § 7.5x: the product information of NaCl 10 % and of KCl states both the factor and the formula. Adrogué/Madias 2000 stays in the tab as background on hyponatraemia, with its note corrected. Calcium no longer has a formula. |
| **Dose that a potassium formula should aim at** | open, a clinical question for the maintainer. Over the extracellular volume, 16 mmol raise a serum potassium of 3.8 to 4.8 mmol/l in an 80 kg adult; the product information doubles that; Frenkel 2021 measured about 0.25 mmol/l from 20 mmol in critically ill adults. The card keeps the formula of the product information without the factor 2 and says what it does not cover. |
| **Source for the Calafiore targets per dose** (20 / 12 mmol/l, alternatives 10 / 8, Mg²⁺ boluses) | to confirm by the maintainer: which of these figures the two Calafiore papers state. Until then the Perfusor rate shows its working without a source line. |
| Safari PDF export | the only fix from block E without confirmation — needs a Mac or iPhone. |
| **Dosing calculators in a learning app** | cardioplegia, electrolytes and transfusion stay as they are for now (maintainer decision, 23 December 2026). To be discussed with a specialist lawyer. See § 7.5p. |
| **Finck full-flow band boundaries (v0.4.45)** | to confirm by the maintainer: 10 kg → 7 – 10, 20 kg → 10 – 20, 25 kg → ≥ 25. See § 7.5j. |
| **Start page with tiles** (all tabs with icon and one-line description) · **search across tabs** ("SVR" → Resistances) | on the list since v0.4.49, deliberately not built yet (maintainer decision, Dec 2026). |
| St. Thomas' and Eppendorf protocols · perfusion log with timestamps · heparin/protamine + ACT calculator · native share sheet | ideas |

**Version numbers** are raised on request in three places: `pubspec.yaml`,
`kAppVersion` in `main.dart`, README badge — plus the `State:` header of this
document and of `docs/PLAY_DATA_SAFETY.md`, which derive from nothing and
therefore go stale silently (PLAY_DATA_SAFETY sat five versions behind before
check 1 was extended to cover them). Everything else derives: Android
via `flutter.versionName/versionCode`, iOS/macOS via `$(FLUTTER_BUILD_NAME)`,
Windows/Linux via CMake, the PDF footer via `kAppVersion`, the bundle file
name via `grep '^version:' pubspec.yaml`. `sw.js` deliberately carries the
commit SHA instead of the app version.

---

## 7. Audit history — decisions and lessons

Two audits (v0.3.3, v0.4.0) produced 47 deduplicated findings, worked through
in five blocks between v0.4.1 and v0.4.2. Twelve further review rounds
followed, up to v0.4.29; from then on § 7.5 has one entry per release. Entries are
left as they were written, a later one overrides an earlier one: notifications,
alarm and timer are gone since v0.4.51 (§ 7.5p), the font entry in the CSP since
v0.4.52 (§ 7.5s). This section is written as a **starting point for the
next audit**: what was changed, why it was decided that way, what deliberately
stayed open, and which mistakes the remediation itself produced.

### 7.1 How the work was cut up

The blocks followed **verifiability**, not the severity of the findings:
blocks A–C touch no file that gets compiled (YAML, manifest, Gradle, `sw.js`,
HTML, Markdown), D and E are almost entirely Dart. That mattered because the
work happened without a Dart toolchain.

| Block | Content |
|---|---|
| **A** | release blockers: `USE_EXACT_ALARM`, privacy policy, `allowBackup`, `minSdk` |
| **B** | supply chain / CI: action SHA pins, Flutter pin, Gradle SHA, Caddy pin, expression injection, `flutter test \|\| echo` |
| **C** | web / service worker: `notificationclick`, cache tied to build SHA, CSP |
| **D** | clinical calculation paths |
| **E** | Dart defects, dead code, hygiene, tests |

### 7.2 Verification protocol (v0.4.2)

| Stage | Result |
|---|---|
| 1 `pub get`, `analyze`, `test` | green |
| 2 tightened analyzer | `No issues found!` — `strict-casts` and `use_build_context_synchronously` produced no hits |
| 3 clinical calculation paths on the device | verified |
| 4 RBC unit haematocrit | turned from a decision into a persisted input field |
| 5 notifications, Android release build | verified — a scheduled notification fires and does not crash |
| 6 web / service worker | verified: 22 requests, **0 B transferred**, 10.7 MB from the cache |
| 7 CI | verified across `checks.yml`, `deploy.yml`, `release.yml` and `offline-bundle.yml` |

Stage 5 also answered two things in passing: the ProGuard `-keep` rules still
work, and dropping `USE_EXACT_ALARM` did not break the feature —
`SCHEDULE_EXACT_ALARM` alone carries it. (Both obsolete since v0.4.51: no
notifications, no permissions, no keep rules.)

### 7.3 Decisions that were not findings

Places where the obvious solution was not the one chosen. Anyone changing
them should know why.

**Android and release**
- `USE_EXACT_ALARM` removed: a Play restricted permission, granted only to
  apps whose core function is alarms, timers or calendars.
  `SCHEDULE_EXACT_ALARM` covers the same behaviour. (Since v0.4.51 the app
  requests no permission at all.)
- `allowBackup="false"` **plus** `data_extraction_rules.xml`: device-to-device
  transfer is *not* covered by `allowBackup`.
- `minSdk = maxOf(24, flutter.minSdkVersion)` rather than a fixed 24 — stays
  correct wherever Flutter's default moves.
- No silent debug signing: if `KEYSTORE_BASE64` is missing, the release job
  aborts before building. A debug-signed APK under a release name looks
  genuine, can be sideloaded, and can never be replaced by a correctly signed
  update.

**Supply chain**
- Actions pinned to full commit SHAs, **within the existing major**. Pinning
  and a major jump do not belong in the same commit.
- `FLUTTER_VERSION` as a workflow-wide variable in all four workflows. **Must
  match `flutter --version` on the development machines.**
- Caddy pinned with **SHA-512**, because that is what the vendor publishes in
  `caddy_<version>_checksums.txt`. Version, SHA-256 and SHA-512 are documented
  in `OFFLINE_WINDOWS.md` so hospital IT can verify the shipped bundle.
- `commit_message` in the gh-pages deploy is the SHA only —
  `head_commit.message` was untrusted input in an action input.

**Clinical**
- **Finding 1.4 was not a defect.** Davies 2007 reads
  `weight × ΔHb × 3 / Hct(RBC unit)` with the haematocrit as a **fraction** in
  the denominator; the factor 3 does not already contain it. Davies' own
  worked example (20 kg × 2 g/dl × 3 / 0.6 = 200 ml = 10 ml/kg) reproduces the
  formula exactly. The audit's reasoning ("double correction") was wrong.
- `expectedHb` split into `expectedHbMale`/`expectedHbFemale` with exact
  dilution against the model's own blood volume. The old value was
  systematically +0.71 g/dl too optimistic.
- `cavDO2` guarded on both sides, so VO₂, VO₂i and O₂-ER fall back to "not
  calculated" as soon as the venous set is incomplete — **screen and PDF
  alike.** That was the path by which "O₂-ER 100 %" reached the delivered
  document.
- `PdfRow.numeric` gained `zeroIsValid` instead of dropping the zero rule
  globally: a real zero is printed only where 0 is a measurement (base excess,
  CVP, LAP). The combined report's "only filled tabs" filter keeps working.

**Code**
- `Range.note` → `Range.noteKey`, all 40 hints through i18n.
- `MainScreen.kTabs` as a record list, `@visibleForTesting`; the
  `TabController` derives its length from it. The reference pressure table
  moved to records as well — **there is no `as` cast left in `lib/`.**
- `analysis_options.yaml` tightened (`strict-casts`, `avoid_dynamic_calls`,
  `unawaited_futures`, `use_build_context_synchronously`,
  `always_declare_return_types`, `prefer_final_locals`). `strict-raw-types`
  deliberately not — it fires on third-party signatures.
- Close button only on Android: `SystemNavigator.pop()` is a no-op on web and
  a documented App Store rejection reason on iOS.

### 7.4 Defects introduced by the remediation itself

Documented in full, because together they form a pattern.

| Version | Defect | Cause |
|---|---|---|
| **v0.4.3** | web version rendered **without any text** | the CSP finding declared `gstatic.com` unused. `--no-web-resources-cdn` fetches only `canvaskit.js`/`.wasm` locally, **not the font**. Material icons stayed visible (bundled asset), which made it look like a layout problem. *Fixed twice over: the CSP allows `fonts.gstatic.com` again, and Roboto is bundled — which also fixes the offline distribution and hospital networks that block third-party hosts.* The CSP entry is gone for good since v0.4.52 (§ 7.5s). |
| **v0.4.5** | offline broken: two service workers competing for one scope | all builds ran with `--pwa-strategy offline-first`, so Flutter generated its own worker in the same scope `/` as `web/sw.js`. **A service worker is registered per scope, not per file name.** Invisible online, fatal offline. The comment in `index.html` claimed the opposite — a wrong assumption, written down, and therefore never questioned again. |
| **v0.4.6** | offline broken: incomplete precache | consequence of the SHA-tied cache name: a new cache per deployment, `activate()` deletes the old one, and runtime caching only fills a fresh cache with what is requested *after* the takeover. `main.dart.js` was lost. *Fixed by generating the precache list in CI from the actual `build/web`.* |
| **v0.4.7** | precache too large (45.5 MB) | the generator excluded `.map` but not `.symbols`, nor the experimental renderer variant. Measured after the fix: **33.2 MB**. |
| **v0.4.8** | a mistyped character cleared the whole input field | `FilteringTextInputFormatter.allow` filters segment by segment; an anchored `^…$` regex that matches nowhere yields an empty field. *Replaced by `DecimalTextInputFormatter`, which keeps the old value.* |
| **v0.4.9** | stepper buttons clamped away the training intent | the fix for "-0.1 kg from an empty field" overrode a documented design intent: `ranges.dart` states that extreme values are allowed for training. *Now only the physically impossible is stopped.* |

### 7.5 Findings from later self-audits

- **Screen and PDF disagreed in both directions.** Finding 1.1 had the PDF
  printing a number where the screen showed "—"; A-1 was the reverse. The
  `ResultCard` follows `missingInputs`, not the value, so with complete inputs
  it shows `0.0` — for a base excess of 0, the normal finding, the correct
  answer is "0 ml NaBic, no correction needed". Resolved with
  `resultIf(requiredInputs, value)` plus `zeroIsValid`.
- **`ufFinalVolume` was wrong on screen too.** It returned 0 whenever nothing
  was removed, so the card read "no blood is left in the circuit at the end".
- **The same clamping asymmetry appeared three times.**
  `TransfusionSettings.load()` clamped from the start,
  `CardioplegiaSettings.load()` got it in v0.4.11,
  `CardioplegiaAlarmSettings.load()` in v0.4.15. The last was the quietest: a
  stored 0 makes `expectedFireCount()` return 0 permanently — the alarm shows
  as enabled and never fires.
- **Negative zero reached the display.** `(0 × 80 × 3) / −10` is −0.0 in
  IEEE-754 and Dart formats it as `"-0.0"`. `_safe()` now normalises it.
- **The pediatric tab was attached to every combined report**, because the RBC
  haematocrit from a setting was written into a PDF row unfiltered — a default
  is always present, so the "only filled tabs" filter never excluded the tab.
- **A path traversal in `serve.ps1`.** `Join-Path` does not normalise, so a
  string starting with the root path passed `StartsWith` while `ReadAllBytes`
  resolved the `..` afterwards. Aggravated by `UnescapeDataString` running
  after canonicalisation and by a prefix comparison without a separator.
  Fixed with `GetFullPath` before the comparison; covered by
  `tool/offline/test-serve.ps1` with 17 checks including raw TCP requests that
  bypass client-side normalisation.

### 7.5b The stepper buttons stopped updating the field (v0.4.34)

Reported from use: + and - changed the value — every result on the screen
followed — but the number **inside the text field** kept showing the old one.
It only caught up once the field was tapped, as if for manual entry.

`_editing` was set on the field's `onTap` and cleared only by
`onEditingComplete` or `onTapOutside`. Tapping a stepper triggers neither:
both buttons sit inside the same `InputCard`, so the tap is not "outside" the
field, and no editing was completed. `_editing` stayed true, and
`didUpdateWidget` skipped the sync it guards. That the field corrected itself
on the next tap was the same cause seen from the other side.

The guard itself was right — while typing, writing the reformatted text back
would move the cursor and swallow a partial entry such as "1." or "-". It was
simply too broad. Two changes:

- each card now owns a `FocusNode`, and the guard applies only while the
  field **actually holds focus**. That is the state in which a cursor exists
  that could be moved.
- a stepper writes the new text **immediately** instead of waiting for the
  parent rebuild. Waiting works in the common case, but only as long as every
  screen calls `setState` in its `onChanged` — an assumption this widget
  should not depend on.

All three cards with this pattern were affected: `InputCard`,
`_CIInputCard` (BSA) and `_CoCiCard` (O₂ delivery). Fixing one and leaving the
others would have been the sample-based approach rule 12 warns about.

**The first widget tests in the project (7 of them).** The defect was
invisible to a unit test: the value was always correct, only its rendering was
not. The decisive case is the reported sequence — tap into the field, then
step — plus the counter-test that typing still survives a rebuild.

**The first version of the fix was still half wrong, and the new tests said
so (v0.4.35).** Keeping `_editing` as a second signal alongside focus failed
in the opposite direction: `enterText` focuses a field WITHOUT firing
`onTap`, so the flag stayed false while the user was genuinely typing, and a
rebuild overwrote the partial entry `82.` with `82`. The same state arises
from Tab navigation on web and desktop — a real case, not a test artefact.

The flag is gone. **Focus alone decides**, and the steppers write their text
themselves, so they work whether or not the field holds focus. That is
simpler than what it replaced: three `setState` calls and a flag disappeared
from each of the three cards.

Two follow-ups the consistency check caught immediately: its test counter did
not know `testWidgets`, and the listener rule flagged the new `FocusNode`
listeners. The latter is a real distinction rather than a false positive: a
listener on an **own** node is released by its `dispose()`, whereas one on a
settings singleton — which outlives the widget — has to be detached
explicitly. The check now separates the two.

### 7.5c Dark as the default theme (v0.4.36)

The app started in whatever the OS was set to. In an operating theatre or a
dimmed room a light screen is glaring, so the first impression depended on a
preference that has nothing to do with this context.
`ThemeNotifier.kDefaultMode` is now `ThemeMode.dark`.

Two details that make the difference between a change and a regression:

- **Only the ABSENCE of a stored value falls back to dark.** `load()` now
  matches `'system'` explicitly instead of letting it fall into the default
  branch — otherwise a deliberate "System" would have been silently
  overridden on the next start, and it would have looked like the switch had
  no effect.
- **The default is a named constant**, because it appears in three places:
  the field initialiser, the fallback in `load()` and its catch branch. Had
  they drifted apart, the effective default would have depended on whether
  SharedPreferences was reachable.

No flash on the web: `index.html` and `manifest.json` already carry the dark
`#2C2C2C` as the splash and background colour, and `load()` runs before
`runApp()`.

Ten tests, `test/theme_notifier_test.dart` — the class had none until now,
the same gradient that exposed the alarm settings defect in 7.5.

### 7.5d Calafiore syringe persisted, tab layout (v0.4.38)

Maintainer request: the syringe had to be re-entered after every start
although it is drawn up the same way for every case. It moved out of
`PatientData` into `CardioplegiaSettings` (keys `cpl_calafiore_*`), with the
pure `CalafioreSyringe` value object in between so `PatientData` keeps holding
only per-case values — what the privacy policy promises.

Two rules that are easy to get wrong and are now covered by tests:

- **The syringe does not count as Calafiore input for the PDF.**
  `_hasCalafioreInput()` looks at flow, serum K⁺ and dose number only. A
  setting is present in every session; counting it would attach the tab to
  every combined report (the C-1 pattern from § 3). The syringe rows sit
  inside `if (calafiore)` with a `verify:ok` marker, like the del Nido share.
- **Sanitised, not clamped, on load.** The syringe fields are free entries
  whose ranges only warn, so a stored 120 ml must come back as 120 ml, not as
  the 100 ml plausibility limit. `load()` drops only what no entry can
  produce (NaN, ±∞, negative) and reads each key separately, so one entry of
  the wrong type costs only that entry.

Also in this version: German dose label „Wievielte Gabe" → „Gabe"; the grey
protocol info box moved from the top of each protocol to directly above the
PDF export; privacy policy (both files) lists the syringe and the del Nido
row's purpose was corrected (it said "last protocol used").

Tests: `test/cardioplegia_screen_test.dart` (new: layout order, PDF gating,
UI → setting), syringe group in `test/cardioplegia_settings_test.dart`, and
the Calafiore unit tests ported to the parameter API with unchanged expected
values plus the spreadsheet anchor (30.0 ml/h) as an explicit test.

**v0.4.39 — syringe runtime readout removed again.** v0.4.38 also shipped a
"Volle Spritze reicht für … min" card (syringe volume ÷ Perfusor rate) with a
PDF row and eight tests. The maintainer decided against it after seeing it in
use; method, card, PDF row, strings and tests are gone. **Do not re-propose it
without a new reason.**

### 7.5e Finck tables as data, flow table header (v0.4.40)

Maintainer request, from a phone screenshot: in the flow/drainage table on the
tube tab „Schlauch" was split into „Schlauc" + „h", and the two Finck 2025
cannula tables on the pediatric tab were screenshots of a spreadsheet.

- **Flow/drainage table** is a `Table` now: the first column is
  `IntrinsicColumnWidth`, so it is as wide as its widest word; the value
  columns share the rest. The unit moved out of every cell into the header,
  on a line of its own — in a cell or appended to the header it wrapped as
  „l/" + „min".
- **Finck tables** are transcribed into `models/finck_cannula_tables.dart`
  (V-A, V-V and the recommended full flow) and shown with the new
  `FrozenColumnTable`: weight column fixed, the rest scrolls sideways, rows
  in a fixed two-line height so both halves line up. Transcription notes sit
  in the file header. Three judgement calls the maintainer should confirm:
  „VAD 12210" (15–16 kg, V-V) kept verbatim although every other row says
  VAK; the merged Avalon cells read as 23 Fr 17–30 kg, 27 Fr 31–50 kg,
  31 Fr from 51 kg; the colour coding and the „additional cannula" box (stock
  locations of the source institution) not transcribed.
- **The two JPGs stay.** `web/cannulas.html`, the fallback page for browsers
  without WebGL, shows them and the service worker precaches them for it.
  Deleting them would have failed the strict precache.
- `ImageSectionCard` had no user left and was removed, together with its
  string `a11y_view_fullscreen`.
- `PdfExportButton`: label wrapped in `Flexible`. At text size ×2 the Row
  overflowed on a phone; the new widget tests at that size found it.

Tests: `test/reference_tables_test.dart` (16) — the data's structure
(rows per weight band, cell kinds per column, sizes never decreasing with
weight, which a mistyped number would violate), row alignment and width cap
of `FrozenColumnTable`, the pediatric tab without overflow in EN/DE at
text ×1 and ×2, and „Schlauch" on one line at ×1.3 (fails on the old layout
with three lines).

### 7.5f Copying from the source dialog (v0.4.41)

Maintainer report: in the Android app and the phone browser, text in the
source dialog could be marked, but a long press brought up no menu with
„Kopieren".

Cause: every line was a `SelectableText` inside a `SelectionArea`. A
`SelectableText` is a read-only text field with its own selection; it does
not take part in the area. In the browser Flutter leaves a text field's
context menu to the browser, which on a phone does not show one for text
drawn on the canvas. Reproduced in Chrome with Pixel 7 emulation: word
marked, no menu. On a desktop browser a mouse drag over two references
copied „Silbernagl S, De" — the selection stopped at the end of the line.

Fix:
- Plain `Text` under the one `SelectionArea`. A long press now opens
  Flutter's own menu (Copy, Select all) on Android, iOS and the phone
  browser; a drag runs across lines and references. „Cut" is not offered —
  the text is not editable.
- `_JoinedSelection`: a `SelectionContainer` with a delegate that puts a
  separator between its children. Without it a `SelectionArea` glues
  neighbouring Texts together („Despopoulos A.Taschenatlas"). Lines are
  joined with `\n`, references with a blank line. The outer container must
  sit **inside** the `SingleChildScrollView`: a `Scrollable` brings its own
  selection container, which otherwise becomes the only child of ours.
- Menu labels in the app language: `i18n/material_labels.dart` extends
  `DefaultMaterialLocalizations` / `DefaultCupertinoLocalizations` and takes
  the copy-menu labels from `t()`. Deliberately not `flutter_localizations`:
  it would translate every Material string into some eighty languages and
  grow the web build; the app needs a handful in two.
- The error line of the notification service in the cardioplegia tab was the
  only other `SelectableText`; it is now `Text` in a `SelectionArea` too.
- Check 9 (hygiene) of `consistency_check.py` fails on any `SelectableText`
  in `lib/`.

Verified: `test/source_dialog_test.dart` (8) — menu on Android and iOS,
copied word, drag across references with line breaks and without the [n]
labels, Select all, German labels, delegates registered in the app. Two of
them fail on v0.4.40. Plus the release web build in Chrome: phone emulation
(long press → „Kopieren / Alles auswählen", handle drag, clipboard) and
desktop (mouse selection, Ctrl+C), each against a v0.4.40 build.

### 7.5g Maintenance: local server binding, pins, dependencies (v0.4.42)

Prompted by the maintainer's monthly dependency check. No clinical value,
formula or text changed.

- **Offline bundle, `start.bat`:** Caddy ran with `--listen :PORT` and
  Python's `http.server` without `--bind`. Both listen on every interface —
  at odds with the "on this machine only" of the script header and with
  `serve.ps1`, which binds to localhost on purpose. One click on "Allow" in
  the firewall prompt would have published the app to the hospital network.
  All three now bind to `127.0.0.1`. The browser keeps opening
  `http://localhost:PORT`: the origin holds the saved settings and an
  installed app. Checked with Caddy 2.11.9 and Python 3 on Linux: `:PORT`
  listens on `0.0.0.0`, `127.0.0.1:PORT` on loopback only, and
  `http://localhost:PORT` answers. Still to confirm on a Windows workstation.
- **Pins:** Caddy 2.11.9 (SHA-512 from the vendor list, the zip downloaded
  and checked), Gradle 8.14.9 (SHA-256 from services.gradle.org, the
  distribution downloaded and checked), `upload-artifact` 7.0.2,
  `action-gh-release` 3.0.5. GHSA-8qx7-j2v2-x6q5 (Caddy, fixed in 2.11.5)
  concerns `reverse_proxy` only, which the bundle does not use.
- **`file_picker` 11 → 13:** `saveFile()` returns `Uri?` (ignored), `type`
  is deprecated (it never had an effect) and `allowedExtensions` moved to
  `saveExtensions` in `DarwinOptions` / `WindowsOptions` / `LinuxOptions`.
  The deprecated parameters show up as `flutter analyze` infos, which are
  fatal by default, so the call site had to change. It passes
  `mimeType: 'application/pdf'`; on Android the document type still follows
  the `.pdf` extension of the file name. The Windows part now lives in
  `windows_file_picker`, which pulls `win32` 6 — that closes the
  long-deferred win32 jump. New transitive packages: `jni`, `jni_util` (via
  `shared_preferences_android` 2.5.x), `ffi_leak_tracker`; regenerated
  plugin lists for Linux, macOS and Windows.
- **Other packages:** `flutter_local_notifications` 22.3.3, `pdf` 3.13.1,
  `shared_preferences` 2.5.6, `timezone` 0.11.2, plus `flutter pub upgrade`
  within the constraints. `web` stays on 1.1.1: 1.1.2 needs Dart 3.13
  (Flutter ≥ 3.47).
- **`web/CNAME`** in plain UTF-8 instead of UTF-16 with BOM.

Verified with Flutter 3.44.8 in a Claude Code cloud session: `flutter
analyze` without findings, 340 tests green, consistency check green, and
`flutter build apk --release` (debug-signed, no `key.properties`). Gradle
fetched Build-Tools 35, Platform 35 and CMake 3.22.1 on its own; CMake is
new, because `jni` builds a native library. Not verified there: the save dialog on a device, `start.bat` on Windows.
`pubspec.lock` and the regenerated plugin lists come from the maintainer's
own `flutter pub upgrade`.

Deferred: Flutter 3.50.x (§ 6), `flutter_local_notifications` 23 (major;
the re-dose reminder needs a device test), `web` 1.1.2.

### 7.5h Flutter 3.50.2, Material packages, AGP 9, built-in Kotlin (v0.4.43)

Closes the Flutter pin point of § 6. No clinical value, formula or text
changed.

- **Flutter 3.44.8 → 3.50.2** in all four workflows. Since 3.47
  `package:flutter/material.dart` and `cupertino.dart` are deprecated in
  favour of the pub packages `material_ui` 1.13.0 and `cupertino_ui` 1.1.8
  (flutter/packages). The 23 files in `lib/` and `test/` import those now;
  the old imports raised 24 analyzer infos, which fail CI. `pubspec.yaml`
  requires Dart ≥ 3.13 and Flutter ≥ 3.47. `web` 1.1.2 (Dart 3.13) comes
  along, and its Dependabot ignore entry is gone. The SDK table in
  `docs/PLAY_DATA_SAFETY.md` lists both packages: no network code, `dart:io`
  only for `Platform`.
- **Android:** Flutter 3.50's Gradle plugin refuses AGP < 9.1.1 and
  Gradle < 9.3.1. Now AGP 9.3.1 and Kotlin 2.4.20 (Flutter's template
  versions) and Gradle 9.5.1 (latest patch of the template's 9.5 line,
  SHA-256 from services.gradle.org). Built-in Kotlin: the app no longer
  applies the Kotlin Gradle Plugin, `kotlinOptions` became a top-level
  `kotlin { compilerOptions }` block, `android.builtInKotlin=true`. With
  the plugin still applied, Flutter 3.50 warns that the build will fail in
  a future version. `android.newDsl=false` stays: Flutter's template still
  sets it.
- **`analysis_options.yaml`:** analyzer excludes for `build/` and the
  platform folders, written by Flutter 3.50's migrator on the first run.
- **Web build:** Flutter 3.50 renamed `canvaskit/experimental_webparagraph/`
  to `canvaskit/webparagraph/`. The variant still loads only when the loader
  config sets `preferWebParagraph`, so the precache exclusion in
  `deploy.yml`, `offline-bundle.yml` and `release.yml` names both folders;
  without it the precache grew by 3.6 MB. Measured with the deploy flags and
  the stamping step: 3.44.8 → 40 files, 37.1 MB; 3.50.2 → 41 files,
  36.4 MB. The extra file is a second copy of `ink_sparkle.frag` under
  `assets/packages/material_ui/`. `--pwa-strategy` prints its deprecation
  notice as it did under 3.44.8.

Verified with Flutter 3.50.2 in a Claude Code cloud session: `flutter
analyze` without findings, 340 tests green, consistency check green,
`flutter build web` with the deploy flags plus the service-worker stamping
step, `flutter build apk --release` and `flutter build appbundle --release`
(debug-signed), `MainActivity` present in the APK. Not verified there: the
app on a device, the offline bundle on Windows.

Deferred: `flutter_local_notifications` 23 (§ 6).

### 7.5i New app icon on every platform (v0.4.44)

No clinical value, formula or text changed.

- **Design:** the heart with its great vessels stays; the many small gears
  are replaced by the letters P and C as two meshing gears (coarse teeth,
  P above-left, C towards the apex). Darker aubergine background without the
  light centre — the shaded parts of the old heart reached only about 2.4 : 1
  against it, the new heart at least 7.8 : 1. Chosen by the maintainer from
  four rounds of variants.
- **Sources:** vector, in `assets/branding/pcalc-icon*.svg` (full icon plus
  the three Android adaptive layers). Every PNG and ICO was rendered from
  them at its target size; `assets/branding/README.md` maps each platform
  file to its source. `flutter_launcher_icons` is not configured, the
  platform files are the delivered state.
- **iOS, macOS and the Windows runner still carried Flutter's default
  icon.** Now replaced; the iOS PNGs are opaque RGB (the App Store rejects
  an alpha channel in the 1024 marketing icon).
- **Android:** the old adaptive foreground was the whole square picture
  including its purple background, on a `#1C1C1C` background layer — the
  launcher mask cut the vessels off at the top. Now a real split: gradient
  background layer, heart on transparent inside the 66 dp safe zone, plus a
  `<monochrome>` layer for Android 13+ themed icons (`ic_launcher_monochrome`,
  ignored by older versions). Legacy `ic_launcher` / `ic_launcher_round` for
  API 24–25 as rounded square and circle.
- **Web:** `purpose: any` icons as rounded squares on transparent, maskable
  icons opaque with the heart inside the 80 % safe circle, apple-touch-icon
  opaque, favicon PNG/ICO (16/32/48). Cache buster raised to `?v=10`
  everywhere it appears, including `anatomy.html`, `cannulas.html` and
  `privacy.html` (still at `?v=8`) and the web notification icon in
  `web_notifications_web.dart` (otherwise it would request a URL the
  precache no longer holds).
- **Removed:** `assets/branding/pcalc-icon-v8*` — byte-identical copies of
  the old favicons. (v0.4.44 went in from the ZIP, which deletes nothing;
  the three files actually left with v0.4.46, § 7.5k.)
- **Unchanged on purpose:** the notification small icon
  (`drawable/ic_notification.xml`, a monochrome vector heart — the launcher
  icon must not be used there, see its comment) and the iOS launch image.

Verified with Flutter 3.50.2: `flutter analyze` without findings, 340 tests
green, consistency check green, `flutter build web` with the deploy flags,
`flutter build apk --release` (debug-signed) with the adaptive icon and its
monochrome layer in the APK. Not verified: the icon on an iPhone (no Mac
here), the Play Store listing icon (uploaded by hand, see § 6).

Deferred: iOS 18 dark and tinted icon variants (optional appearances in
`AppIcon.appiconset`).

### 7.5j Resistances: one cardiac output · Pediatrics: suggested ECMO flow (v0.4.45)

Maintainer request. No reference value, formula constant or source changed.

- **Resistances tab:** SVR and PVR each had their own cardiac output field
  (`hzvRes`, `hzvPvr`). Now one field, `hzvRes`, at the top, feeding both;
  `hzvPvr` is gone. Order: CO, a 20 dp gap, MAP → CVP → SVR, another 20 dp
  gap, PAP → LAP → PVR. The PDF lists its inputs in the same order with one CO row. Strings
  `res_co_for_svr` / `res_co_for_pvr` replaced by `res_co`. The shared value
  assumes Qp = Qs (no relevant shunt) — noted on the field in
  `patient_data.dart`.
- **Pediatric tab:** the weight under the Finck full-flow table now also
  yields a suggested full ECMO flow in l/min (weight × ml/kg/min / 1000),
  shown first, with the blood volumes below it under their own sub-header.
  Section renamed from "Pediatric blood volume" to "ECMO flow & blood
  volume" (`ped_title_bv` → `ped_title_by_weight`). The hint names the
  ml/kg/min range and the weight band used.
- **One source for table and suggestion:** `kFinckFullFlowBands` holds the
  full-flow rows as numbers; `kFinckFullFlowRows` is generated from it (no
  longer `const`), and a test pins the generated rows to the transcription.
- **Boundary reading — to confirm by the maintainer:** the bands touch at 7,
  10, 20 and 25 kg. The original closes "≤ 7" and "≥ 25"; the open
  boundaries are read the same way, so 10 kg → 7 – 10 and 20 kg → 10 – 20,
  while 25 kg → "≥ 25". Defined in `finckFullFlowBand()`.
- **`ResultCard.valueText`:** optional preformatted value for a range. Such
  a value gets a `Flexible` share of the row and may wrap; a no-break space
  before the dash makes it wrap after the dash. At text size ×2 on 360 dp
  "0.60 – 1.00" overflowed by 246 px before that. Plain numbers keep their
  layout exactly as before. Not in the PDF: the pediatric export carries no
  blood volume either; adding both is a separate decision.

Version 0.4.45+67. The prepared `flutter_local_notifications` 23 patch
(§ 6) was built on 0.4.44 and claimed 0.4.45 as well; it moves to 0.4.46 and
has to be rebuilt on top of this release.

Verified with Flutter 3.50.2: `flutter analyze` without findings, 352 tests
green (12 new: shared CO, band boundaries, l/min arithmetic, generated
rows, tab order, PDF order, rendering at ×2 in DE), consistency check green,
`flutter build web` with the deploy flags, screenshots of both tabs at ×1
and ×2 checked.

### 7.5k `flutter_local_notifications` 23, compile SDK 37 (v0.4.46)

Closes the § 6 point deferred since v0.4.42. No clinical value, formula or
text changed, and no Dart code: `notification_service.dart` compiles
unchanged against 23.2.0.

- **Package:** `flutter_local_notifications` ^22.3.3 → ^23.2.0. Resolved with
  `flutter pub upgrade flutter_local_notifications`, so the lock moves only
  the plugin family: `_platform_interface` 12.2.0 → 13.0.0, `_linux` 8.0.2 →
  9.0.0, `_web` 1.0.0 → 2.1.1, `_windows` 3.1.1 → 4.1.0. The prepared 23.0.4
  patch from 10 Dec (built on v0.4.43) was not reused; it no longer applied.
- **Android:** `compileSdk = maxOf(37, flutter.compileSdkVersion)`, because
  23.0.0 compiles against API 37 and Flutter 3.50 still defaults to 36.
  `targetSdk` stays on Flutter's 36, so runtime behaviour on devices is
  governed by the same target as before. AGP 9.3.1 already meets 23.0.0's
  ≥ 9.1.1. README prerequisites updated.
- **Android 14+:** 23.0.0 now denies background activity launches
  explicitly. The reminder sets no full-screen intent (see the note in
  `notification_service.dart`); a tap opens the app through the
  notification's content intent. That path is what the device test checks.
- **Web — not affected:** 23.1/23.2 changed only the plugin's web service
  worker handling. PerfusionCalc never calls the plugin on web: it uses the
  browser Notification API (`web_notifications_web.dart`), and
  `initialise()` returns before `_plugin.initialize()`. The web package's
  `registerWith` only sets the platform instance; its worker is registered
  inside `initialize()`. The hand-managed `sw.js` stays the only worker.
- **Desktop — not affected:** 23.1.0 wants a `groupName` for Windows apps
  without package identity. Desktop exits before initialisation (NEU-2).
- **Removed for real:** `assets/branding/pcalc-icon-v8*` (§ 7.5i).
- Version 0.4.46+68.

Device test before the tag — what no test here can show: install over a
running 0.4.45 with a reminder pending (it must still fire), reminder on a
locked screen (sound, vibration, heads-up), reminder across a reboot, tap
opens the app.

Verified with Flutter 3.50.2 in a Claude Code cloud session: `flutter
analyze` without findings, 352 tests green, consistency check green,
`flutter build apk --release` and `appbundle --release` (debug-signed).
`aapt2` against the published v0.4.45 APK: permissions and manifest
components identical, minSdk 24 and targetSdk 36 unchanged, compileSdk
36 → 37. `flutter build web` with the deploy flags yields the same file list
as the deployed 0.4.45 (the plugin's `notifications_service_worker.js` was
already in it, unused). `pubspec.lock` comes from the maintainer's own
`flutter pub upgrade flutter_local_notifications`.

### 7.5l Re-dose alarm: own tone, rings until stopped, max. 5 min (v0.4.47)

Maintainer request: the notification sound was unsuitable as a re-dose
alarm — it is whatever each user picked for all notifications, it follows
the (often muted) notification volume, and it plays once. Wanted instead: a
tone built into the app that keeps ringing like an alarm clock until stopped
by hand. Decided with him: it stops by itself after **5 minutes** („nach
5 Minuten sollte der Nutzer spätestens agiert haben"), but the notice on
screen **stays** so it is still clear afterwards that something happened. No
clinical value, formula or reference changed.

- **Tone:** `tool/sounds/make_alarm_tone.py` (stdlib only, deterministic)
  writes the same 1.8 s loop to `android/app/src/main/res/raw/` and
  `assets/sounds/`. Glockenspiel timbre, rising G5–B5–D6–G6, -1 dBFS peak.
  Deliberately not IEC 60601-1-8-like (pulsed tones 150–1000 Hz, melodies
  such as C4-E4-G4), so it is not taken for the HLM or a monitor. No
  third-party licence.
- **Android:** four alarm channels (sound × vibration), tone on the alarm
  stream (`AudioAttributesUsage.alarm`), `FLAG_INSISTENT`, `timeoutAfter`.
  The per-notification `playSound`/`enableVibration` flags never had an
  effect on Android 8+ — the old single channel always rang and vibrated,
  whatever the switches said. A silent follow-up (`cardioplegia_unacknowledged`,
  ids 4221–4232) is scheduled for the moment the tone stops; with "repeat"
  it removes itself when the next alarm is due, and it is left out when the
  next alarm starts the moment this one stops (interval ≤ 5 min). The old
  channel `cardioplegia_redose` is deleted in `cancelAll()` — only there,
  because a reminder still pending from 0.4.46 (ids 4201–4212) would recreate
  it on firing. `res/raw/keep.xml`: Flutter release builds shrink resources,
  and a resource referenced only by name is dropped silently (the channel
  then plays the default sound).
- **Web:** `utils/alarm_sound_web.dart` / `_stub.dart` (new conditional pair).
  `AudioBufferSourceNode` with `loop`, `start(t)` and `stop(t + ring time)` on
  the AudioContext clock, set up when the delivery is recorded. The audio
  clock is not throttled in hidden tabs; the Dart ticker is (once a minute).
- **One state machine** (`utils/cardioplegia_alarm.dart`) instead of ticker
  logic in the screen. That fixed two defects of the old design in passing:
  on web the reminder did **not fire at all** while another tab was shown
  (the screen's State, and with it the ticker, is disposed on a tab switch),
  and leaving the tab dismissed the banner. Changing the interval after an
  occurrence was counted could skip the next trigger point (10 → 15 min at
  minute 12 skipped the 15-min alarm); occurrences no longer in the past now
  count as not raised.
- **Banner:** `CardioplegiaAlarmHost` in `MaterialApp.builder`, above every
  route and dialog, still not modal. Red while ringing, amber when quiet,
  „Fällig seit HH:MM", buttons **Gabe jetzt** / **Alarm beenden**. No auto-hide,
  no tap-anywhere or swipe dismissal any more — those were what let an alert
  vanish unseen.
- **Test button** rings the real alarm (tone, banner, Android notification)
  until „Alarm beenden" or the ring limit.
- **Texts:** „Benachrichtigung" → „Alarm" in the settings row; the scope hints
  name the ring limit through `{min}`, filled from `kRingLimit`.
- **Offline bundle:** `serve.ps1` serves `.wav` as `audio/wav` (Caddy does by
  itself).
- **Not covered:** iOS plays its notification sound once (a custom iOS tone
  would need the file in the Xcode project). A change of the alarm settings
  *while* an Android alarm rings stops that tone (the schedule is rebuilt);
  the banner stays.

Tests: `test/cardioplegia_alarm_test.dart` (30) — ring-time and trigger
arithmetic shared with the OS schedule, the web tone's ringing periods,
ringing → quiet at exactly 5:00 with the episode still up an hour later,
acknowledge / delivery / repeat / background return / alarm off / interval
change / sound off, the test alarm, and the banner as a widget (appears,
stays after the tone, both buttons, above a dialog, German labels).
Consistency check 13b: both tone copies identical, the raw resource named in
the code exists and is kept, the web copy is a declared asset.

Verified with Flutter 3.50.2 in a Claude Code cloud session: `flutter
analyze` without findings, 382 tests green (378 after the cleanup below), consistency check green,
`flutter build web` with the deploy flags, `flutter build apk --release`
(debug-signed): `raw/cardioplegia_alarm` survives resource shrinking,
permissions unchanged, versionCode 69. The web build end to end in headless
Chromium (alarm at 1 min): tone decoded (1.8 s), placed 60 s ahead on the
audio clock with its stop 300 s later the moment „Delivery now" was tapped,
banner at the trigger point and still there after switching to another tab,
„Stop alarm" stops the source and closes the banner; in a second run the
banner was amber and still up after 6 min.

**Cleanup in the same release** (maintainer request after his device test —
alarm confirmed on the PC, an emulated Android and his Samsung). Dead code
from earlier versions, found with `dart_code_linter check-unused-code` plus a
scan of class members; nothing that is displayed, calculated for the screen
or printed changed:

- `PatientData`: the del Nido dose-by-weight chain (`cardioplegiaDoseDelNido`,
  `delNidoDoseVolume`, `delNidoDoseCapped`, `delNidoBloodVolume`,
  `delNidoCrystalloidVolume`) and `Ranges.cardioplegiaDoseDelNido` with its
  note string. Left over from before the mixture design (§ 4); no screen and
  no PDF row read them, only their own tests. Buckberg stays — hidden on
  purpose, one line from coming back.
- `widgets/common.dart`: `DataTable2` and `GoldListCard` (no caller since the
  reference tables moved to `FrozenColumnTable`), the colour token `kBg`.
- `TransfusionSettings.reset()` and `rbcUnitHematocritFraction`, and the
  string `ped_hct_ek_reset` — a reset button that was never built.
- `CalafioreSyringe.hasAnyInput` (only a test used it; the test now compares
  with `CalafioreSyringe.empty`).
- Comments: the notification service header listed `USE_EXACT_ALARM` in the
  manifest (removed in block A) and told the history of an in-app alert that
  no longer exists; the hypothermia screen described a migration.
- **Consistency check 3 could never report an orphaned i18n key**: it searched
  `app_strings.dart` too, where every key appears in its own table. Fixed; it
  found `ped_hct_ek_reset` at once.
- Kept on purpose although test-only: `kNonComputingTabKeys` and
  `kFinckWeightBands` (anchors for data invariants the tests check).

Removed tests (4): the three del Nido dose-by-weight cases and the fraction
getter; two Buckberg tests rewritten without the del Nido part. 378 green.

Device test (maintainer, 21 Dec 2026): the alarm works on the PC, an
emulated Android and his Samsung phone. Worth watching in use, because no
test here shows it: silent mode and do-not-disturb, the update from 0.4.46
with a reminder pending (the old channel disappears with the next „Gabe
jetzt"), the channel list under *App info → Notifications*.

### 7.5m Info dialog: copyable, links open (v0.4.48)

Maintainer request: the contents of the info dialog should be copyable like
the source dialog; GitHub should open the browser, the contact address the
mail program.

- Copying as in § 7.5f: one `SelectionArea`, plain `Text`, menu in the app
  language. `_JoinedSelection` became public (`JoinedSelection`) for it.
  Copied as "Version: v0.4.48", one entry per line. The content scrolls now,
  which it did not before (landscape phone, large system font).
- The whole GitHub and contact rows are links: a tap opens, a long press or a
  mouse drag selects. Link colour plus underline, announced as a link.
- New dependency `url_launcher`, wrapped in `utils/external_link.dart`:
  `externalApplication` (real browser, no embedded tab), `_self` for
  `mailto:` on the web (a new window would leave an empty tab), and no
  `canLaunchUrl` (it needs `<queries>` entries on Android 11+ and says "no"
  without them). No new permission; the release build stays without
  `INTERNET`.
- If nothing can open the address, it is copied and a message says so. On the
  web a missing mail program cannot be detected.

Tests: `test/info_dialog_test.dart` (8).

### 7.5n Onboarding: short guide, help per tab, example patient, favourites (v0.4.49)

Maintainer request: make the start easier for new users. No formula or range
changed; in the reference table only the CVP unit, see below.

- **Short guide** (`screens/intro_screen.dart`): language selection first, then
  four pages, on the first start **before** the disclaimer — his decision, so
  that the guide and the disclaimer are already in the chosen language. The
  disclaimer still appears on every start, whichever way the guide is left
  (finished, skipped, system back). Existing installations see the guide once
  after the update, because the flag `intro_seen` does not exist yet.
- **"?" in the app bar** (`widgets/tab_help.dart`): purpose, inputs, reading
  the results, for all 12 tabs. The example patient is started from there —
  also his decision, instead of a separate button on the tab.
- **Example patient** (`models/example_case.dart`): fills the current tab only.
  Previous inputs are kept and restored; a value typed over the example stays,
  a value still equal to the example never does. Banner on the tab, chapter
  title marked in the PDF. Nothing persisted: the Calafiore syringe is overlaid
  (`CardioplegiaSettings.setExampleSyringe`), only if the user has none of his
  own, and dropped by the first edit. Timer, dose number and settings with a
  default stay untouched. The numbers are illustrative, not reference values; a
  widget test asserts that none of them raises a plausibility warning.
- **Abbreviations** (`i18n/glossary.dart`): only what the app itself uses, only
  what the letters stand for. New abbreviations on a screen belong in there.
- **Favourites** (`models/favourite_tabs.dart`): star in the menu, order as
  starred, first favourite opens on start. Keys are stored, not positions.
  `MainScreen.kTabs` stays the canonical order (and that of the PDF report);
  `_tabs` is the display order, and every tab index on that screen refers to it.

**Found on the way and fixed:**

- O2 tab: after entering a CI and switching tabs, the toggle was back on CO with
  an empty field while the CI was still used for the results. The toggle now
  follows the data.
- `FocusScope.unfocus()` (the fields' `onTapOutside`) only unfocuses the scope;
  the field gets the cursor back when a sheet or dialog closes, and a field with
  the cursor does not take over new values. See `_releaseField()`.
- Overflows on small phones: hint line on the hypothermia tab (already at normal
  text size), cardiac index card and drawer footer at large text sizes. The
  footer now takes at most 60 % of the drawer and scrolls beyond that.

**Reference pressures in mmHg only** (maintainer request, same version): the CVP
section listed 2 – 8 cmH₂O and, below it, 1 – 6 mmHg for spontaneous breathing.
Converted (1 mmHg = 1.36 cmH₂O) both are the same range, so the cmH₂O row was
removed instead of relabelled; "2 – 8 mmHg" would have been a different value.

Not built, on the list in § 6: start page with tiles, search across tabs.

Verified with Flutter 3.50.2 in a Claude cloud session: `flutter analyze`
without findings, 415 tests green (29 new in `test/onboarding_test.dart`),
consistency check green, `flutter build web` with the deploy flags, and the
start-up sequence, help, example and favourites looked at in headless Chromium.
No Android build in that session: nothing under `android/` changed.

### 7.5o Compact menu (v0.4.50)

Maintainer feedback from his phone: everything below "Export combined report"
took half of the menu, and "Kurzanleitung" / "Abkürzungen" wrapped their last
letter. Reproduced at a system font size of 130 %.

- Below the tab list there are now two rows: actions (combined report, short
  guide, abbreviations; icon above label) and settings (three theme icons,
  EN / DE). The version moved next to the title, the caption "Navigation" is
  gone. All 12 tabs fit an 800 dp screen at normal font size.
- Labels in these rows shrink instead of wrapping (`FittedBox`), so the height
  is the same at every font size; the 60 % cap of v0.4.49 is no longer needed.
- Full wording ("Export combined report", "Appearance: Dark") stays in the
  semantics label. A test keeps the tab list above 70 % of the menu height at
  100, 130 and 200 % text size.

New entries belong in the tab list or in the info dialog, not in a third row.

### 7.5p Intended purpose: education only (v0.4.51)

Maintainer decision of 23 December 2026, after a review of the medical device
question (Regulation (EU) 2017/745): PerfusionCalc is and stays a **learning
app**. It is not to be used on patients, and that includes cross-checking.

The intended purpose follows from what the manufacturer states in the app, the
instructions and the descriptions (Art. 2(12)), and a disclaimer does not help
if other statements contradict it. Up to v0.4.50 some did: README (dark theme
"used in the operating theatre", report "for OR documentation"), SECURITY.md
("used to check numbers that inform clinical work"), OFFLINE_WINDOWS.md. These
and the matching code comments were changed. Older entries in this file are
left as they were written.

- Disclaimer: "Only for personal use!" replaced by "Not for calculating,
  cross-checking or documenting on real patients!".
- Tab help and saved settings speak of practising.
- PDF: every page is marked "TRAINING – not for real patients"; the combined
  report is called "Training report".
- `manifest.json`: category *education* only.
- Consistency check 19 fails on wording that contradicts the purpose.

**Re-dose alarm and stopwatch removed** (same version, maintainer decision).
Both existed to time a real case and had little to teach; the intervals are
still there as text. Gone with them:

- `flutter_local_notifications` and `timezone`, the alarm tone and its
  generator, the banner host, the notification handler in `web/sw.js`,
  consistency check 13b.
- **Every Android permission.** The release manifest requests none.
- Core library desugaring, `compileSdk` 37 (back to Flutter's default) and the
  Gson keep rules in `proguard-rules.pro` — all three were there for the
  notification plugin only.
- The stored alarm settings (`cpl_alarm_*`): `CardioplegiaSettings.load()`
  deletes them once.

§§ 7.5k and 7.5l describe the removed state and stay as history.

**No formula or range changed.** Whether the remaining dosing calculators fit a
learning app in their present form is open, see § 6.

### 7.5q Selectable units, cleanup (v0.4.51)

**Units** (maintainer request, 23 December 2026). Switch on the card, choice
shared by all tabs and the PDF, persisted (`unit_*` keys):

| Quantity | Base unit | Alternatives | Factor |
|---|---|---|---|
| PO₂, PCO₂ | mmHg | kPa | 0.133322 |
| Hb | g/dl | g/l, mmol/l | 10 · 0.6206 (monomer, ICSH 1995, [40]) |
| SVR, PVR | dyn·s/cm⁵ | WU | 1/80 |

- Conversion happens in `unit_cards.dart` and `PdfRow.quantity` only. No
  formula, range or stored value changed.
- `InputCard` rewrites its text when the unit changes **even with the cursor in
  the field**: otherwise the old number would stand next to the new unit. The
  KCl/MgSO₄ switch uses the same card and gets this, too.
- Blood pressures stay in mmHg. Lactate was considered and left out: the app has
  no lactate field.
- Corrected along the way: sodium, potassium and calcium were labelled "mmol"
  instead of "mmol/l"; "mmol/L", "L/min" and "dyns/cm⁵" unified; the PaCO₂
  tooltip carried the note for mixed venous PO₂.

**Sign error in the rule-of-thumb table** (hypothermia tab), found while looking
at the kPa display: the total column multiplied the per-degree rule by
`temp - 37`, although the rules are stated per degree *below* 37 °C. At 28 °C it
read +45 mmHg, +18 mmHg and −0.135 instead of −45, −18 and +0.135. Only that
column was affected; the corrected values above it come from `BgaModel` and were
right. The rules themselves are unchanged. Now covered by a test.

**Cleanup.** Removed: the `onChanged` callback every screen took and
`MainScreen` answered with an empty function, five unused icon files. The DOI
and PMID of Skimming 1997 [14] were wrong and are corrected. Kept on purpose:
the hidden Buckberg protocol with its tests.

### 7.5r Line breaks (v0.4.52)

Maintainer feedback: in the hypothermia table the "d" of "Kreisl.-Stillstand"
had slipped onto a line of its own. Reproduced at 360 dp with 115 % text. Every
tab, the help, the abbreviations, the menu and the dialogs were then searched
for the same kind of break, in both languages, at 320 to 412 dp and 100 to
130 % text. 320 dp is also what a normal phone reports with display zoom.

**Cause in the tables:** `Row`s of `Expanded` cells with fixed flex factors.
Flutter splits a word as soon as its column is a pixel too narrow, while the
column next to it has room to spare. Same cause as on the tube tab in v0.4.40.

- `widgets/reference_table.dart`: columns are measured. Each is at least as
  wide as its longest word; the rest goes to the entries, then to the headers.
  A value that still does not fit wraps at its space, and then every row of
  that column does. If not even the words fit side by side, the font shrinks.
  Used by both hypothermia tables, tube diameters, flow/drainage and the three
  small pediatric tables. The pressure tab uses `fitColumns` directly, one set
  of widths for all cards.
- `utils/line_breaks.dart`: `tidyBreaks` keeps number and unit, ranges, "≤ 7",
  "ml/kg", "z. B." and "Finck 2025" together. Visible characters stay the
  same. **Display only:** translations and PDF keep plain text, and copying
  from the source dialog gives it back (`withoutTidyBreaks`).
- The zero-width joiner is U+FEFF, not U+2060: Roboto has no glyph for the
  latter, and the web version would look for a fallback font.
- Formula hints on the hypothermia tab: formula on the first line, source on
  the second.
- Abbreviations: the first column is as wide as the longest abbreviation; on a
  small phone with large text the explanation goes below it.
- Dialogs: 20 instead of 40 dp from the edge, titles shrink instead of
  wrapping. Result ranges ("0.60 – 1.00") stay on one line.
- PDF, combined report: a chapter title is no longer left behind at the bottom
  of a page. Title and first section are one block.

- Source dialog: page ranges stay together, a DOI wraps after its prefix
  ("10.1177/") instead of anywhere.

**Left as they are:** breaks after a hyphen ("KCl-" / "Konzentration").

`test/line_breaks_test.dart` walks through the whole app at six combinations of
language, width and text size and fails on any break inside a word, a unit or a
range, or between a number and its unit. Run against v0.4.51 it reports the maintainer's finding.
Tests that look for a text that went through `tidyBreaks` use `findShown` from
`test/shown_text.dart`.

New reference tables: use `ReferenceTable`. New texts with numbers and units in
a widget of their own: `Text(tidyBreaks(...))`; the shared cards do it already.

**No formula, range or reference value changed.**

### 7.5s No fonts from elsewhere (v0.4.52)

Maintainer decision of 24 December 2026: the app never fetches a font. A
character that Roboto does not have is written differently, usually with
brackets.

Flutter's web engine downloads a Noto font from `fonts.gstatic.com` for every
character the bundled fonts lack. Measured in Chromium, v0.4.51 did so in three
places, although the privacy policy (both versions) rules it out:

| Where | Character | Now |
|---|---|---|
| language page of the short guide (since v0.4.49), i.e. every first visit | flags 🇩🇪 🇬🇧 | "Deutsch", "English" |
| info dialog | 🤖 | "mit KI-Unterstützung von …" / "with AI assistance by …" |
| hypothermia tab, once there are results | superscript T (U+1D40) | `f(T)`, in the source note as well |

The marker for a missing translation is `[key]` instead of angle brackets.

**`fonts.gstatic.com` is gone from the CSP** (`font-src`, `connect-src`). This
replaces the earlier rule that the entry has to stay. The reason for that rule
was v0.4.2, when no Roboto was bundled and the app had no text without the
request. Roboto is bundled since v0.4.3, and the engine asks for its default
font only if the family "Roboto" is missing from the font manifest. Tested with
a release build in skwasm, in CanvasKit, and without WebGL: all text present, no
request to another host. A character typed into the abbreviation filter that
Roboto lacks shows as a box; the browser blocks the request.

Consistency check 20 fails if a string in `lib/` contains a character that one
of the bundled fonts lacks, if Roboto is no longer bundled, or if the policy
allows another origin.

### 7.5t Documentation review (v0.4.52)

Maintainer request of 24 December 2026: bring everything written about the
project up to date. Documentation and comments only, plus one new check.

- **README:** the formula for the expected Hb was the approximation replaced in
  v0.4.2 (`Hb − Hb × priming / (BW × 100)`); the app has used exact dilution since.
  The command for a self-hosted web build lacked the flags of `deploy.yml`: built
  that way the app would ask a CDN for CanvasKit, and the CSP blocks it. del Nido
  formulas, current file list and minimum Flutter version added.
- **The Calafiore spreadsheet is not an internal document.** It is based on
  Calafiore's published studies. README, § 4 and the comments that called it
  institutional are corrected.
- **Source of the pH correction:** the card named "Severinghaus & Bradley 1956"
  below the result. That paper covers PCO₂ and PO₂; the coefficient 0.0147 is
  Rosenthal's (§ 5, and the unit test has said so all along). The card now names
  Rosenthal 1948, and [39] is in `AppSources` and in the source dialog of the
  hypothermia tab. The value itself is unchanged. Check 16 now also compares the
  source numbers in the README with `AppSources`.
- **`web/cannulas.html`** named the source "Finck 2020"; app and README cite the
  2025 edition. Now the same.
- **Bug report form** (`.github/ISSUE_TEMPLATE/bug-report.md`): it came from another
  project with only the name replaced and asked for "PerfusionCalc-docker". Rewritten:
  tab, values with units, version, device, no real patient data.
- **Comments** in the workflows spoke of clinical users, tablets and workstations,
  which contradicts § 7.5p. The remaining German comments in the workflows and in
  `web/*.html` are translated (§ 7.8).
- **Check 15 (new, the number was vacant):** the number of checks stated in the
  documentation has to match. This file said 15, the README 20; there were 19.

### 7.5u Purpose wording, source identifiers, screen vs PDF (v0.4.53)

Two maintainer requests of 24 December 2026 (points 2 and 3 of the MDR
review) plus a file-by-file audit of the whole app.

- **Wording that reads as use on a patient** (the MDR review's point 3). Five
  strings and three documents were imperative instructions for a running case
  rather than explanations, or named a patient as the source of an entered
  value: `cardio_interval_calafiore` ("recalculate the Perfusor rate whenever
  flow changes"), `help_cardioplegia_reading` ("when the flow changes, enter it
  again"), `cardio_serum_k` ("Patient serum [K⁺]"), `cardio_no_dose_needed`
  ("Patient's serum K⁺ ... no supplementation needed at this flow"),
  `cardio_dn_per_kg_hint` ("Cross-check against the protocol dose"), the README
  ("live Perfusor rate that tracks the current pump flow", "DO₂i
  goal-directed-perfusion warning") and section 3 of both privacy policies
  ("Patient and measurement values you enter", "particularly if it relates to
  an identifiable patient"). Nothing calculated changed. The `disclaimer_*`
  strings keep "cross-checking" — that is the prohibition itself, and
  `i18n_test.dart` pins it.
  **Check 19 now carries all of them**, so they cannot come back unnoticed.
  It caught `privacy_policy.md` on the first run: only `web/privacy.html` had
  been edited.
- **Ten of the 40 source identifiers were wrong** — resolved against Crossref
  and Europe PMC on 24 December 2026, which is how they were found. Titles,
  journals and years were right throughout; only the identifier pointed
  elsewhere, which is the failure mode § 7.6.5 warns about (Skimming 1997).
  Five PMIDs led to an entirely different paper ([4] Nadler → "The N400 effect
  in children"; [13] Barratt-Boyes → a 1957 Khirurgiia paper; [24] Howie → an
  AMIA paper on citation classification; [7] Newland 2017 → "Colloid Oncotic
  Pressure" in the same volume; [5] Ranucci 2005 → the invited commentary on
  p. 2220). Five DOIs likewise ([2] EACTS 2024 → Joshi et al. on NSAIDs; [15]
  Mellemgaard → Andersen & Engel, the preceding article in the issue; [38]
  Gebhard → Robicsek et al. on sternal-wound thermography), did not resolve at
  all ([16] Nahas, issue 3346 instead of 3351; [26] Ramakrishnan,
  `tp-23-141`), or came with the wrong author list ([2] mixed in the authors of
  the 2019 guideline and a "Gerber V" who is in neither; [26] carried another
  paper's six authors and its page range). Corrected in `AppSources` and the
  README, and the Nadler author list — which the repository spelled three
  different ways — follows PubMed everywhere: Nadler SB, Hidalgo JH, Bloch T.
  **Check 16 still cannot see this**: it verifies that the `doi` field holds
  identifiers and nothing else, and the checker makes no network requests by
  design. Resolving the identifiers stays a manual step, to be repeated when
  a source is added.
- **Screen and PDF disagreed on the two magnesium readouts** (§ 7.6, the first
  entry under "areas that have hidden bugs"). With an empty Calafiore tab the
  PDF printed "—" for the continuous Mg²⁺ delivery and the resulting
  [Mg²⁺] in the syringe, while the cards read "0.00 mmol/h" and
  "0.000 mmol/ml" — a delivery rate and a concentration asserted for a syringe
  that does not exist, directly beneath a Perfusor rate that correctly said
  "—". The cards now carry the same guard the PDF's `resultIf()` uses.
  Magnesium stays optional: with the KCl side entered and no Mg, 0 remains the
  answer on both. Two PDF tests and one widget test; the widget test fails
  against the previous code.
- **The PDF did not name the cardiac index** the cardiac output was computed
  from. It is a setting with a default, so the input row stays empty until the
  user touches it (`bsaCardiacIndexTouched`, § 3) — and without it the number
  cannot be reproduced. It now sits as a note on the result row, the same
  remedy the pediatric tab uses for the RBC haematocrit.
- **Hygiene:** the last German comment in `lib/` (`heart_anatomy_screen.dart`,
  § 7.8) is translated.

A second pass over every file, asked for on 25 December, found three more.
All of them are in this same release, which had not been published yet.

- **Two numeric fields had none of the guards the other fields have.** The
  cardiac output / index card on the O₂ tab and the cardiac index card on the
  BSA tab are hand-built rather than an `InputCard`, and they parsed with a
  bare `double.tryParse`, without `DecimalTextInputFormatter` and without a
  length limit. `double.tryParse` accepts the literal "Infinity" — and, with
  no length limit, so does a 400-digit number, which overflows to it and
  consists of digits only, so the formatter would pass it anyway. An infinite
  cardiac output survives every guard in `PatientData` that only tests for
  null, and `_safe` does not cover `do2`: **DO₂ read "Infinity" and O₂-ER
  "NaN"**. On the BSA tab `cardiacOutput` is caught by `_safe`, but the card
  label carries the index, so it read "(CI Infinity)". The parse rule is now
  one top-level function, `safeParseFieldNumber` in `common.dart`, together
  with `kNumericFieldFormatters` and `kNumericFieldMaxLength`; all three cards
  use them. It had been a private method on `InputCard`'s State, which is
  precisely why the other two could not use it. Two widget tests, both failing
  against the previous code, and six unit tests on the parse rule.
- **A vascular resistance that comes out zero or negative said so to nobody.**
  PAP 10 and LAP 20 are each inside their plausibility range, so neither field
  warns — but the PVR is then −160 dyn·s/cm⁵, which the tab printed as a
  result without comment. Same for MAP ≤ CVP and the SVR. Almost always the
  two values are in the wrong fields. The tab now says so, in the same shape
  the ultrafiltration tab has used for its own impossible case since v0.4.44 —
  that asymmetry between two sibling screens was the smell. Three widget
  tests.
- **`cardio_serum_k` read "Serum-[K⁺] (eingegebener Wert)"** after the first
  pass of this release, which the PDF turned into "Serum-[K⁺] (eingegebener
  Wert) (Calafiore)". Dropping "Patienten-" was the point; the parenthesis
  added nothing. Now plain "Serum-[K⁺]".

Left alone deliberately: `minHb` can go negative when the dissolved oxygen
alone covers the DO₂i target. Reaching it needs a combination no patient has
(BSA 0.1 m² with a cardiac output of 12 l/min), even though each value is
inside its own range. The same holds for a target sodium of 130 mmol/l as the
preset — below the normal range, but a plausible figure on bypass and the
maintainer's to decide, not a defect.

Checked without a finding, so the next pass need not repeat it: every formula
and guard in `patient_data.dart`, `bga_model.dart`, `calafiore_syringe.dart`
and `finck_cannula_tables.dart` against its cited source; every `load()` of the
persisted settings against invalid stored values; the `missingInputs` guard of
every result card against the matching `resultIf()` in the PDF (the two
magnesium rows were the only mismatch); `main.dart`, `common.dart`,
`pdf_export.dart`, all twelve screens, the Android manifest and Gradle signing,
the four workflows and their pinned action SHAs, the CSP, the service worker
and the offline bundle.

Version 0.4.53+75. Verified with Flutter 3.50.2: `flutter analyze` without
findings, 391 tests green, consistency check 20/20.

### 7.5ac Update check (v0.4.56)

Request of 30 December 2026: every version should look for updates by itself and
tell the user, the web app on the home screen included; once a week, and without a
connection at the next opportunity. Planned first, then decided by the maintainer:
the APK gets the `INTERNET` permission, the offline package goes by its age, there is
a switch in the menu, switching it off warns of the consequences, and the menu offers
a check by hand. At first the check was to be on by default. After trying the first
delivery he asked for a choice next to the language selection, with a privacy notice
and links for a yes; that replaces the default for the APK.

**This ends the rule "the release build requests no permission"** (§ 7.5p), for the
APK alone. The bundle for Google Play still requests none: Play updates
by itself, and its policy (Device and Network Abuse) forbids any other way. One
define, `UPDATE_CHANNEL`, decides both in Dart and in Gradle, so code and permission
cannot drift apart. Check 21 guards the split, the release workflow verifies the
finished files.

In the first delivery an unmarked build stayed silent, without a row in the menu. The
maintainer builds the APK himself to try it out, and found nothing there. Now an
unmarked APK behaves like the published one, and Gradle refuses an app bundle that is
not marked `play`: the mistake that matters is caught, the harmless one is none.

**Who is asked.** Only the APK contacts somebody new, so only the APK asks: on the first
page of the short guide, under the language, or in a strip above the tabs for everybody
who has seen the guide in an older version. Nothing is preselected, a preselected yes
would be no consent. The web app asks nothing: its browser fetches new versions at
start-up anyway, a "No" would be a promise it cannot keep.

**How each build finds out**

- *Web:* `version.json`, which `flutter build web` writes anyway, from its own
  server. `sw.js` lets that one file through; from the cache it would always name
  the stored version. The copy in the precache is put to use: it tells which build
  a reload would start.
- *APK:* a HEAD request to `releases/latest`. GitHub answers with a redirect to
  `releases/tag/vX.Y.Z`, and that address already is the answer. No API (limited per
  IP address, a problem behind a hospital network), no extra file in the release.
  Not the web site: it has a new version as soon as `main` is pushed, the APK exists
  only after the tag.
- *Offline package:* `BUILD_DATE`, the date of the commit.

**What the measurement showed.** The switch from 0.4.54 to 0.4.55 was replayed in
Chromium with the published builds. The web app did update by itself, but the first
start after a deployment still ran the old version (`main.dart.wasm` comes
cache-first), and an app left open never looked at all. The hint closes both gaps.
Reloading everything network-first instead was not considered: it would mix two
versions while the new one is still being stored.

**A bug only the browser showed.** All unit tests were green, but the hint never
appeared: the code waited for `controllerchange` and then looked into the cache.
The event comes when the new worker becomes active, *before* its `activate` handler
has deleted the old cache, so `caches.match()` still found the old version, and no
second event followed. It now looks once a second. Same lesson as rule 4 in § 7.6:
service worker behaviour needs a browser.

**Data protection.** The request transmits the IP address to GitHub, so the sentence
"technically incapable of transmitting anything" now holds for the bundle only.
Privacy policy, README, SECURITY.md and the Play notes say so. The German
supervisory authorities name automatic update functions as a case that can need
consent, so the automatic check of the APK rests on one. Record of processing, how the
requirements for consent are met, and open questions: `docs/UPDATE_CHECK_PRIVACY.md`. The info dialog now links the privacy
policy.

**Rules for changes here**

- Never reload or install without a tap. Entered values live in memory only.
- The answer is a number. Links are fixed in the code, so that a tampered answer
  can lead nobody elsewhere.
- No request before a yes, no preselected answer, and "No" stays one tap.
- No background job, no system notification: those went in v0.4.51 (§ 7.5p).
- The hint informs about a version. No wording about safety of use or patients.

Corrected in passing: the English date in `web/privacy.html` was a day behind the
German one (check 10 now looks at it), and both policies still listed calcium among
the switchable units.

Tests 450 → 492. Version 0.4.56+78. Verified with Flutter 3.50.2: `flutter analyze`
without findings, all tests green, consistency check 21/21; web builds of 0.4.56 and
a pretended 0.4.57 in Chromium (open app, first start after a deployment, offline,
without WasmGC, coming from the published 0.4.55). A package with an old build
date showed its age and contacted `localhost` only. APK and bundle were built and the
workflow step *Verify permissions* run on them: APK `INTERNET`, bundle nothing, and
a bundle built without the mark is refused by Gradle. The first draft of that step
searched the bundle for permission names as plain text and would have stopped every
release: it found `android.permission.DUMP`, which protects a component of AndroidX
and is not requested. Hence the detour over `aapt2`.

### 7.5ad Version 0.5.0

Requested by the maintainer on 30 December 2026, right after v0.4.56 was published. No
change in function: the step to 0.5 marks the state reached with the learning app, the
worked calculations, switchable units and the update check. At the same time it is the
first release an installed version can find by itself, and so the first real test of
§ 7.5ac, with github.com instead of a stand-in.

Two things matter for that test, and for every later one:

- **An update only installs over an APK with the same signature.** A local build
  without `key.properties` carries the debug key, and Android refuses the release on top
  of it. Start from the APK of the GitHub release.
- **The automatic check is due once a week.** To see it at once, switch it off and on
  in the menu; "Check for updates" asks at any time.

**Any jump is found.** Versions are compared number by number, so 0.5.1 → 1.0.3 works
like 0.5.0 → 0.5.1, skipped versions included. Tried in Chromium and through the real
request code of the APK. What can break it lies outside the app: the APK learns the new
version from the TAG, but installs the one in `pubspec.yaml`. *Verify version*, the first
step of `release.yml`, stops a release when

- the tag is not exactly `v` + version (`v1.0` for 1.0.0, or the version was not raised):
  the app would not understand it, or offer the same update for ever;
- the build number is not higher than every one released before: Android would refuse
  the update. It only ever counts up, **also at 1.0.0, never start again at 1**.

A test compares `kAppVersion` with `pubspec.yaml`. Tests also run before the website is
deployed, so a mismatch cannot get there either.

Version 0.5.0+79. Tests 492 → 494. Verified with Flutter 3.50.2: `flutter
analyze` without findings, all tests green, consistency check 21/21.

### 7.5ae Legal notice, privacy policy, record of consent (v0.5.1)

Outcome of a review of 31 December 2026: is what the app and the website say about data
protection sufficient? The consent of § 7.5ac is. Three things around it were not.

**Legal notice (Impressum).** There was none. `web/impressum.html` is linked from the info
dialog (two taps from every tab), the privacy policy and the README, in the precache and
hidden from search engines. In v0.5.1 it still lacked the postal address that section
18(1) MStV asks for, see § 7.5af. The address belongs on this page only; the privacy policy
links to it and no longer promises one on request.

**Privacy policy.** "The developer receives and stores no personal data" was wrong as soon
as somebody wrote an e-mail. It now speaks of the app, and section 1 describes e-mails,
with both services involved, and contributions on GitHub. The right to object stands on
its own, as Art. 21(4) GDPR demands. The page on the web lacked a row that the Markdown
version had, the choice about the update check; the consistency check now compares the
number of rows.

**Record of the consent.** With a yes the APK stores its day and the number of the wording
(`update_consent`), on the device only. The notice names the person responsible, which
makes it wording 2. Nobody is asked again: the consent covers the same as before.

"Security holes stay open" in the dialog for switching off claimed that there are some. It
now says "found later".

The supervisory authority is not named on purpose. It would give away the federal state,
and Art. 13 GDPR asks only for the right to complain.

**Release:** v0.5.0 was first published with the contents of v0.4.56. The tag had been set
eight seconds before the commit. *Verify version* could not stop it, GitHub takes the
workflow from the tagged commit, and that one did not have the step yet. From v0.5.0 on it
does. Order: commit, push, green checks, then the tag.

Version 0.5.1+80. Tests 494 → 497. Verified with Flutter 3.50.2: `flutter analyze` without
findings, all tests green, consistency check 21/21 with one warning, the missing address.

### 7.5af Postal address in the legal notice (after v0.5.1, no new version)

The maintainer does not publish his home address. `web/impressum.html` gives the c/o address
of impressum-ohne-adresse.de (Antavi IT Solutions GmbH), tariff Basic: no fee, in return for
a link that can be clicked in the legal notice of every project. The wording of the German
link is the provider's own. **Do not remove or reword the link, the c/o line or the full
name**, all three are conditions. When the contract ends, the address has to go at once.
The provider activated the account on 2 January 2027.

The service opens and scans letters. Section 1 of the privacy policy says so and names the
company; sections 8, 9 and 10 now mention letters next to e-mails. Another service means a
change there, too.

Only the website changes. A push to `main` is enough, no tag and no new version: the APK
opens both pages on perfusioncalc.de. The Windows package of v0.5.1 carries its own copies,
still without the address. The next release replaces them.

### 7.6 Rules for future audits

1. **Do not implement a finding that declares a resource "unused" without a
   build.** `gstatic` is the model case: the reasoning sounded coherent and
   was wrong. (Removed for good in v0.4.52, with a build. See § 7.5s.)
2. **Comments are not evidence.** "does not interfere" in `index.html` covered
   the service worker conflict for two releases; the header of
   `cardioplegia_alarm_settings.dart` described the opposite of the code for
   two versions. Where a comment carries an assumption, a test or a check
   belongs next to it.
3. **Change coupled mechanisms together.** Cache invalidation and precache
   scope depend on each other; so do the CSP and how fonts are obtained.
4. **Online tests do not reveal service worker defects.** The cache only shows
   itself when it is needed. Offline belongs in every web test plan — and
   therefore so does the Windows distribution, which is the same web app.
5. **Compute expected values in tests, do not estimate them.** The first test
   run failed on a value the author had done in his head.
6. **The analyzer finds what humans overlook.**
   `unnecessary_non_null_assertion` and `unawaited_futures` were both real
   hits in freshly written code.
7. **Every CI substitution verifies itself.** `BUILD_ID` and `BUILD_ASSETS`
   fail the job when their `sed` does not take effect.
8. **A fix that changes behaviour needs the same verification step as the
   finding that prompted it.**
9. **A directory whose contents are shipped belongs in scope** — even when it
   holds no application code. `tool/offline/` went unopened for four audits.
10. **When two output paths represent the same calculation, test that they
    agree** — not just each on its own. Screen and PDF diverged three times.
11. **A default value is not an entry.** Anything feeding a "has the user done
    something here" filter must distinguish set from pre-filled.
12. **What an audit counts by hand belongs in a script afterwards.** The
    findings of the later rounds arose not because the rules were unknown but
    because their application stayed sample-based.
13. **A verification tool is code and needs the same proof as the code it
    checks.** Two tool defects were plausible assumptions about foreign
    behaviour — `Invoke-WebRequest`'s URL normalisation and `Get-Command`'s
    result — that nobody had executed.
14. **A coverage gap is a hint, not a task.** What was informative was not the
    absolute number but the gradient: one class at 10 % while two siblings of
    the same pattern stood at 100 %.
15. **Never ship something known to be wrong and move the warning into prose.**
    `pubspec.lock` sat in packages although it could not be correct there.
    Either it is right, or it does not belong in the package.

### 7.7 Verification tooling

Built in v0.4.13 and extended since, because eleven rounds had checked the
same invariants by hand.

- **`tool/verify/consistency_check.py`** — 21 checks across language borders.
  Each stands for a documented defect above. Exceptions are marked at the site
  with `// verify:ok <reason>` rather than weakening the rule.
- **`tool/verify/coverage_report.py`** — evaluates `coverage/lcov.info`,
  untested files first. `lib/screens/`, `lib/widgets/` and `lib/theme/` are
  hidden; what remains is the part that calculates.
- **`tool/offline/test-serve.ps1`** — 17 requests against a sandboxed
  `serve.ps1`. The criterion is content, not status code: the contents of the
  file outside the root must never appear. 403 (refused) and 404 (request
  arrived normalised) are both fine.
- **`tool/verify/verify-all.ps1`** — one command for everything, on Windows.
- **`.github/workflows/checks.yml`** — `analyze`, `test` and the consistency
  check on every push and pull request, deliberately separate from the
  delivery path.

### 7.8 Language

Code, tests, tooling, workflows and developer documentation are English —
converted in v0.4.24 through v0.4.30, roughly 750 comment lines and 17,500
words of documentation. Nothing about behaviour changed: `consistency_check.py`
produced byte-identical output before and after its own translation, the CI
placeholders in `sw.js` survived, and the test count stayed at 276.

**The conversion covered comments and missed what gets published
(v0.4.37).** Spotted on the release page: the download table in
`release.yml` still described the Windows bundle as "Webapp für Windows-PCs
ohne Internetzugang", and with it about thirty `::error` and `echo` messages
that end up in the public Actions log. Comments are read by contributors;
these are read by anyone who opens a release or a failed run — so they matter
more, not less.

Check 17 covers it now. Its first version was too weak, and the counter-check
said so: a word list alone let "key.properties geschrieben" and "Keystore
dekodiert" through, because neither contains an umlaut or a listed word. The
pattern now also matches the German participle forms `ge…t` / `ge…en` and the
loanword ending `…iert`, which English does not have. Verified in both
directions — every German message is caught, and none of the twenty English
ones is.

Four things stay German on purpose:

- the German half of `privacy_policy.md` and `web/privacy.html` — that *is*
  the German version, and for perfusioncalc.de it is the authoritative one;
- the German half of `AI-NOTICE.md`, for the same reason: it is a bilingual
  self-declaration that argues specifically about German copyright law;
- `tool/offline/LIESMICH.txt`, read by the German-speaking people who use the
  offline package;
- the console output of `start.bat` and `serve.ps1`, same audience. Their
  comments are English, their messages are not.

**A localisation gap closed on the way (v0.4.32).** The `AppSources` entries
in `common.dart` carried German explanatory sentences that the source dialog
displayed regardless of the selected language, because they sat inside the
`doi` field and were never part of the i18n table.

The field was doing two jobs at once: identifier and prose, separated by a
middle dot. `SourceRef` now has `doi` (DOI/PMID/URL, language independent) and
`noteKey` (an i18n key). 21 entries were split, 21 key pairs added, and the
dialog renders the note as its own line. Original paper titles — Hüfner 1894,
Silbernagl's *Taschenatlas Physiologie* — stay German, because that is what
they are called.

Two tests guard it: every `src_note_*` key resolves in both languages, and EN
and DE must **differ** — which catches the case where a German string was
pasted into both slots.

**The first pass caught only 21 of 30 entries (v0.4.33).** The conversion
script worked from a hand-written list of translations, so anything absent
from that list stayed German — Calafiore 2020 (source 35) among them. Three
further entries kept a German remnant because the script treated the LAST
segment separated by a middle dot as the description, and their descriptions
contained a middle dot themselves: a unit (`dyn · s · cm⁻⁵`), or several
equations. Six more were only found once the check no longer guessed the
language but examined the structure — is each segment an identifier? — and
once the escaped `\u00b7` was normalised before splitting.

That is check 16 in `consistency_check.py`: `SourceRef.doi` holds identifiers
only. It lives there rather than in a Dart test because `AppSources` has no
list of all entries, and maintaining one by hand would be the same trap as
the hard-wired `TabController`.

**Everything in the source dialog is selectable (v0.4.33, fixed in
v0.4.41).** One `SelectionArea` spans the whole list and every line is a
plain `Text` — only `Text` takes part in a `SelectionArea`. The v0.4.33
version used `SelectableText` inside the area, and the assumption written
here then (the combination allows a drag across lines) was wrong: each
`SelectableText` stayed its own island, and on a phone browser the copy menu
never appeared. Details in § 7.5f. Copied text keeps one line per line and a
blank line between references (`JoinedSelection` in `common.dart`). The
bracketed number is wrapped in `SelectionContainer.disabled`: "[35]" labels
the dialog, it is not part of the citation.

### 7.5v Second and third pass on v0.4.53: wording, input guards, empirical run

**The classification claim is gone (v0.4.53).** Five published files —
`SECURITY.md`, `privacy_policy.md`, `web/privacy.html` and, as an instruction
for the store listing, `docs/PLAY_DATA_SAFETY.md` — stated that the
application "is not a medical device under Regulation (EU) 2017/745".
Under Art. 2(12) MDR the manufacturer sets the intended purpose; whether a
product then falls under the regulation is decided by an authority or a
court, not by the manufacturer. Asserting the conclusion is therefore a claim
the project cannot make for itself, and it contradicted the project's own MDR
assessment of 24 December, which puts the classification risk for the dosing
calculators at somewhere between a third and a half and leaves the legal
review open.

The documents now state the purpose and stop there: education only, **no
medical purpose**, no CE marking, no conformity assessment under the
regulation, not for use on patients. `PLAY_DATA_SAFETY.md` asks for that
sentence verbatim in the store description and explicitly forbids any
statement about the legal classification.

Check 19 gained a second pattern for this. It needed a normaliser: the old
sentence read `is **not a medical device**`, and `\s+` does not match the
asterisks between the words, so the first version of the pattern found
nothing. `plain()` strips tags, `*` and `_` and collapses whitespace before
matching. The check was proven in both directions — it fails with the old
sentence restored in any one of the files, and passes once it is removed.

**Two hand-built number fields parsed unguarded (v0.4.53).** `_CoCiCard` in
`o2_delivery_screen.dart` and `_CIInputCard` in `bsa_screen.dart` do not use
`InputCard` and called `double.tryParse` directly. That function accepts
`Infinity`, and a long enough digit string overflows to the same value: DO₂
then read `Infinity`, O₂-ER `NaN`, and the BSA label `(CI Infinity)`. Both
now go through `safeParseFieldNumber` in `common.dart`, which rejects NaN,
infinities and anything above 1e6, and both carry
`kNumericFieldFormatters` and `kNumericFieldMaxLength`. Any further
hand-built field belongs on the same three helpers rather than on a fresh
copy of the logic.

**A vascular resistance can be negative without the input being out of
range.** PAP 10 with LAP 20 are each plausible on their own and give a PVR of
−160. The screen showed the number without comment. SVR and PVR now carry a
warning when the driving pressure is not above the downstream pressure, with
the range check left as it was: the inputs are not implausible, their
combination is.

**What the empirical pass covered**, so that it need not be re-derived:

- Network of a release build, first start included: only `127.0.0.1` is
  contacted. The `gstatic.com` string in `flutter.js` is a dead code path;
  all three web builds pass `--no-web-resources-cdn` and CanvasKit is local.
- Offline: the service worker stamped exactly as CI stamps it (39 files,
  33.5 MB, 48 cache entries), then the browser set offline **and the HTTP
  server stopped**. The app reloads from the cache and reaches the
  disclaimer.
- PDFs rendered for real and their text extracted; every number read back
  against the screen, including the two Calafiore readouts and the new
  cardiac-index note on the BSA report.
- All 446 DE/EN string pairs compared for identical numbers and units.
- Android merged manifest of the release build: one permission,
  `com.perfusioncalc.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`, which
  AndroidX declares for itself. No new permission in 0.4.53.
- Unit switching persists from an input card and from a result card
  (`UnitResultCard(switchable: true)`, used for SVR and PVR).
- Light theme and 320 dp with text at 130 % in both languages.

**Charrière was spelled three ways in the English interface** — `Chairre` on
the tab, `Charriere` on five labels, `Charrière` in the help text and the
glossary. The German side was correct throughout. All user-visible English
strings now read `Charrière`. The file name `zoll_chairre_screen.dart` and
the class `ZollChairreScreen` keep the old spelling on purpose: renaming them
touches `main.dart` and the tab list for no user-visible gain.

**Two traps for the next browser walk**, both of which nearly produced a
false finding:

- The `flt-semantics` rectangle of a small control can sit a dozen pixels
  away from the painted control. Clicking the centre of the semantics node
  then lands beside the chip, nothing happens, and it looks as though the
  setting does not persist. Click the painted position, or verify against a
  screenshot before concluding anything.
- `web/assets/assets/coronary_arteries.svg` is a second, web-only copy of
  the coronary diagram for the static `anatomy.html`, which runs without
  Flutter. It looks exactly like a stale reference to the `.jpg` in
  `assets/`, and it is not: both files are tracked, both are served, and
  `CORE_SHELL` caches the SVG for the fallback page on purpose.

### 7.5w Worked calculations below the results (v0.4.54)

Learners should be able to follow and check a result, not just read it. The
dosing calculators came first — cardioplegia (Calafiore, Bretschneider, del
Nido), electrolytes, the transfusion volume — each with formula in words, the
same with the entered numbers, and the source. § 7.5z extended it to the whole
app.

- **No result changed.** `models/calculation_steps.dart` writes text; the last
  number in it is the value of the `PatientData` getter. The only edit to the
  model names four constants (0.2 l/kg, 1.71, 1.0 and 0.225 mmol/ml) that were
  literals before.
- **The formula is there before the inputs are.** While something is missing the
  card shows "—", what to enter, and the formula without numbers.
- **`=` or `≈`:** `≈` where the number shown is rounded. Intermediate values have
  up to four decimals, the last one exactly those of the card.
- **Decimal point in both languages,** like the results themselves. Only the
  names of the solutions keep the comma in German ("KCl 7,45 %"), as in the unit
  label on the same card.
- **Units:** calculated in mmol/l and g/dl whatever the field shows. With mg/dl,
  g/l or mmol/l (Hb) selected the card says so. *(No longer: the note went with
  § 7.5z, and since v0.4.55 the working follows the unit, § 7.5ab.)*
- **Source line** via `SourceRef.shortLabel`, put together from the registry
  entry. It is left out for plain arithmetic and for the Calafiore rate: that is
  a mass balance, but it starts from the target per dose, whose source is open
  (§ 6). Sodium and potassium got theirs in the same version, see § 7.5x.
- **Not in the PDF.** It lists inputs and results as before.
- `tidyBreaks()` now also keeps `ml/h`, `mmol/h` and `g/mol` in one piece.

**How the texts are checked:** `test/calculation_steps_test.dart` evaluates each
line like a pocket calculator and compares it with the number behind the equals
sign, and the last line with the card. The constants inside the translated
formulas are compared with the ones the model uses. Five deliberate errors
(a changed constant in the model, in the steps and in a translation, a wrong
divisor, a wrong factor) were each caught.

Version 0.4.54+76, delivered together with § 7.5x and § 7.5y.

### 7.5x Where the electrolyte formulas come from, and calcium (v0.4.54)

Writing the working under each result made the sources of the three ion
formulas the next question. Looking for them changed the tab.

- **Sodium [41] and potassium [42]:** the formula and the 0.2 l/kg are in the
  product information of NaCl 10 % and of KCl 7.45 %. That is where this kind of
  calculation comes from, so that is what the cards now cite.
- **Adrogué/Madias 2000 [17] was cited for the wrong thing.** The paper predicts
  the change in serum sodium caused by one litre of infusate, over the total
  body water (0.45–0.6 × weight), which is a different calculation. It stays in
  the tab as background, its note says what it actually does.
- **Both cards now say what they leave out.** Sodium fills the extracellular
  volume; formulas over the total body water arrive at more. Potassium is mostly
  inside the cells, so the extracellular share is a fraction of the deficit of
  the whole body — the product information doubles the result for that reason,
  and Frenkel 2021 [43] measured about 0.25 mmol/l from 20 mmol in critically
  ill adults. The formula is unchanged; what it covers is now written down, and
  the dose it should aim at is an open question (§ 6).
- **Calcium is gone from the tab.** No product information and no guideline
  gives a deficit formula, and the pattern does not carry over: about half of
  the calcium is bound to protein and the bone buffers large amounts, so the
  extracellular volume says little about what is missing. The old card asked
  for a target and produced 21 ml of calcium gluconate 10 % for 80 kg and +0.3
  mmol/l, twice the usual starting dose. A middle step put a reference table of
  the published doses in its place; trying that in the emulator showed that
  neither the measured value nor the table earned its room on a tab that is
  about calculating, so the whole section went — see § 7.5aa.
- Three sources added, [41] to [43].

Version 0.4.54+76, delivered together with § 7.5w.

### 7.5y Nadler instead of the weight-only blood volume (v0.4.54)

The blood volume cards of the BSA tab ran on a textbook approximation,
`0.041 × kg + 1.53` for men and `0.047 × kg + 0.86` for women. It is gone.

**Why.** Three faults, found while the sources of every formula were being
checked (§ 7.5x). The two lines crossed at about 112 kg, and above that the
female value stood above the male one. They did not know the height, so a
1.90 m, 70 kg adult came out almost a litre low. And they had no primary
source, in a project that otherwise insists on one.

**What replaces it.** Nadler 1962 [4], a regression over height and weight
fitted to ⁵¹Cr-labelled red cell measurements, and the formula validated for
cardiac surgery (Cumpston 2023, *Perfusion* 38(3):455–463). The research
behind the choice is written up in the Claude doc "Blutvolumen: welche Formel
ist die genaueste?" of 26 December 2026; the short version is that no formula
is accurate for the individual, and among those that are not, Nadler has the
best evidence for this population.

**Lemmens beside it from a BMI of 30.** Fat is poorly perfused, so the blood
volume per kilogram falls as weight rises, and Nadler with the entered weight
drifts upwards there. Lemmens 2006 [46] indexes to the BMI and carries no sex
term. For an obese patient both numbers now stand on the tab; below a BMI of
30 the second card is not drawn, because there the formulas agree within a
few hundred millilitres.

**What else moved.**
- Height is a mandatory input for both blood volume cards and for all four
  expected Hb/Hct cards. Without it they show "—" instead of a number.
- Both blood volume cards carry a worked calculation (§ 7.5w) and a note that
  says what the number is: an estimate for a group, not a measurement.
- Silbernagl/Despopoulos [3] stays in the source dialog as background, with a
  note that says what it actually was.
- One source added, [46]. Test count 412 → 422.
- The test evaluator of `calculation_steps_test.dart` now understands `²`,
  `³` and `√`, so the formulas can be written the way they are published.
- `calcNumber` stops at four decimals, Nadler's weight terms carry five, so
  the worked lines print coefficients through `_coef` instead.

**Not done, deliberately.** The plain ml/kg rule was not added as a
calculator — it is the largest outlier of all the formulas compared and
simply wrong in obesity. The haematocrit-corrected Allen formula of Lee 2019
was not adopted either: it is a single-centre fit over 113 patients that
nobody has reproduced.

Version 0.4.54+76. Verified with Flutter 3.50.2: `flutter analyze` without
findings, 431 tests green, consistency check 20/20, web build looked at in
both themes and languages. No Android build.

### 7.5z Working on every result, and no prose under it (v0.4.54)

Two changes from the same review of the finished tabs.

**The explanatory notes under the working are gone.** Sodium, potassium and
the three blood volume cards carried two to four lines explaining what the
calculation does not cover. On a phone that doubled the height of the card and
pushed the next result off the screen, and the content belongs in the cited
sources rather than under every result. `ResultCard.stepNote` and the five
texts behind it were removed. The source line stays — that is where a learner
goes for the reasoning. The one note worth keeping, that the transfusion
volume is calculated in g/dl, moved into the formula text where it is always
visible.

**Every remaining result got a working.** 37 cards across nine tabs:

| Tab | Added |
| --- | --- |
| BSA / CO / Hb / Hct | BSA, cardiac output, expected Hb ♂/♀, expected Hct ♂/♀ |
| Oxygen delivery | CaO₂, CvO₂, Ca-vDO₂, DO₂, DO₂i, VO₂, VO₂i, O₂-ER, minimum cardiac output, minimum Hb |
| Hypothermia | correction factor and corrected PaO₂, corrected PaCO₂, corrected pH, HCO₃⁻, SO₂ |
| Cardioplegia | the three Buckberg mixing volumes |
| Paediatrics | blood volume per age group, full flow (both ends of the band) |
| Resistances | SVR, PVR |
| Tube volume | all four bores |
| Ultrafiltration | volume to filter off, final volume |
| Charrière | Ch to mm and back |

Notes on the implementation:

- The hypothermia tab already printed its formulas in `rangeHint`, without
  numbers and with the source squeezed in behind a middle dot. Those became
  real workings, and the source moved to `stepSources` like everywhere else.
- `UnitResultCard` passes `steps` and `stepSources` through to `ResultCard`,
  so a card with a unit switch can carry a working. The steps always hold the
  base unit, and their formula text names it. *(Superseded by § 7.5ab. The
  second half was not true either: several formulas named no unit.)*
- Six constants were named for it: `kDuBoisFactor`, `kHufnerMlPerG`,
  `kO2SolubilityPerMmHg`, `kCriticalDo2i` and the four tube cross-sections.
  `_coEffective` became the public `cardiacOutputEffective`, because the
  minimum Hb prints the cardiac output it actually used — entered, or implied
  by the cardiac index.
- The test evaluator understands `^` and `e` now, so Severinghaus' correction
  can be written the way it is published. The correction factor is printed
  with five decimals rather than four: it is multiplied by the temperature
  difference and then raised, and a rounded factor drifted off the corrected
  value by more than the last digit.
- One documented exception to the rule that the last line is the card's
  value: the paediatric full flow prints a band, so its two lines are the two
  ends of that band.

Test count 422 → 432. Version 0.4.54+76.

### 7.5aa Calcium removed from the electrolyte tab (v0.4.54)

The maintainer built the APK, ran it in the Android emulator and came back
with one sentence: on that tab neither the calcium input nor the reference
table earns its place. He is right. Every other card on the tab answers "how
much do I give"; calcium could not, and a measured value with a look-up table
beside it is a different kind of content that belongs where someone is reading
rather than calculating.

So the whole section went, and with it everything that only existed for it:

- the input `calziumIst`, `Ranges.calzium`, the example value, the PDF row
- `UnitKind.calcium` and its help text — the electrolyte tab was the only
  place a calcium unit could be switched, so the entry would have been a unit
  switch for a quantity the app no longer holds. The persisted `unit_calcium`
  key of an earlier session is simply ignored
- the product information of calcium gluconate and Melchers 2023, which were
  cited for nothing else. Since v0.4.54 has never been published, Lemmens
  moved up from [46] to [44] rather than leaving a gap in the list
- the three tests of the reference card; the unit tests that used calcium as
  their example now use the resistance and the haemoglobin

What stays is the reasoning, in § 7.5x and in the Claude doc behind it: there
is no deficit formula for calcium, and the app should not invent one.

Test count 432 → 431. Version 0.4.54+76. Verified with Flutter 3.50.2:
`flutter analyze` without findings, 431 tests green, consistency check 20/20,
web build looked at in both themes and languages.

### 7.5ab The working and the limits follow the selected unit (v0.4.55)

The maintainer asked whether the formulas still hold with the new units. They
do: every result was entered in every unit and compared with a calculation
done in that unit from the start. **No formula and no result changed.** Around
the numbers three things were wrong.

**1. The working spoke another unit than the card.** With mmol/l selected the
minimum Hb read "5.02 mmol/l", the working under it ended in "≈ 8.09 g/dl", and
the ultrafiltration showed converted Hb values with no unit at all. Request of
29 December 2026: whoever switches a field to mmol/l works in mmol/l down to
the result. Now:

- Where the unit passes through or cancels out, the whole line is in the
  selected one: dilution, ultrafiltration, corrected PaO₂ and PaCO₂.
- Where the formula holds a constant tied to a unit (1.34 ml/g, 0.0031 per
  mmHg, Davies' factor 3 for g/dl, the constants of HCO₃⁻, SO₂ and f), the
  published formula stays as it is. A line in front converts the entry
  ("Hb in g/dl = Hb in mmol/l ÷ 0.6206"), for the minimum Hb one behind
  converts the result. Converting the constants instead was rejected: nobody
  would find 2.16 ml/mmol in Hüfner's paper.
- SVR and PVR in Wood units are (MAP − CVP) ÷ CO without the factor 80, that
  is what the unit means. The source line, which stands for the 80, is left
  out there.
- With the base units selected nothing changed, except that the formulas with
  such a constant now all name their unit, and the resistances end in the unit
  as the card writes it (dyn·s/cm⁵).

**2. Limits rounded into the range.** They were converted and rounded to the
nearest hundredth. An Hb of 22 g/dl was fine in g/dl and carried a warning in
mmol/l (13.6532 > 13.65), likewise PaO₂ 20 and 600 mmHg, PaCO₂ 100 mmHg and an
Hb rise of 8 g/dl. `DisplayUnit.limits()` rounds outward, to a whole number in
g/l and one decimal in mmol/l and kPa:

| Field | Base unit | Shown as |
|---|---|---|
| Hb | 4–22 g/dl | 40–220 g/l · 2.4–13.7 mmol/l |
| Hb rise | 0.5–8 g/dl | 5–80 g/l · 0.3–5 mmol/l |
| PaO₂ | 20–600 mmHg | 2.6–80 kPa |
| PvO₂ | 10–80 mmHg | 1.3–10.7 kPa |
| PaCO₂ | 10–100 mmHg | 1.3–13.4 kPa |

The ranges in the base unit are untouched. The price: a value in the last
tenth, such as 2.45 mmol/l (3.95 g/dl), warns in g/dl only.

**3. MgSO₄ had two different ranges.** 0.5–3 mmol/ml is 12–74 %, the percent
field said 10–60 %. Looked up which solutions exist: MgSO₄ heptahydrate comes
as 10 % (Mg 5-Sulfat, Mg 10 % Inresa), about 20 and 41 % (Cormagnesin 200 and
400) and 50 % (Mg 5-Sulfat, Inresa; the same in the UK and the US). The BfArM
has new strength labels under way for all of them, in mmol/ml Mg²⁺: 0.4, 0.83,
1.66 and 2.0 (AkdÄ Drug Safety Mail 2026-36 of 26 November 2026,
Arzneiverordnung in der Praxis 53(4)). So **0.4–2.1 mmol/ml and 9–52 %**, the
span of the ampoules plus room for the rounded labels (0.4 mmol/ml reads
9.86 %, 50 % is 2.029 mmol/ml). The tooltip names the ampoules. KCl stays at
0.5–3 mmol/ml and 3.5–22.5 %, both cover 7.45, 14.9 and 22.35 %.

A "%" on a magnesium ampoule needs care: Cormagnesin 200 contains 2.05 g of
the heptahydrate or 1 g of anhydrous MgSO₄ in 10 ml. The field means the
heptahydrate, as before.

Tests 431 → 450, among them every result in every unit against an independent
calculation, and the line break walk in mmol/l, kPa and WU. A deliberately
wrong factor for each of the three quantities was caught. Version 0.4.55+77.
Verified with Flutter 3.50.2: `flutter analyze` without findings, all tests
green, consistency check 20/20, web build looked at in German, dark theme. No
Android build.
