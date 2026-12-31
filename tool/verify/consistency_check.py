#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
PerfusionCalc — repository consistency check
============================================

Checks the guarantees that `flutter analyze` and `flutter test` CANNOT cover,
because they hold across file and language boundaries: Dart against YAML,
Dart against JavaScript, code against documentation.

Every check here stands for a defect that has actually occurred in this
codebase. The references point to PROJECT_STATE.md § 7.

Usage:
    python3 tool/verify/consistency_check.py
    python3 tool/verify/consistency_check.py --quiet     # failures only

Exits 0 when everything passes, otherwise 1.
"""

import glob
import hashlib
import os
import re
import struct
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

RED, GREEN, YELLOW, DIM, OFF = "\033[31m", "\033[32m", "\033[33m", "\033[2m", "\033[0m"
if os.environ.get("NO_COLOR") or not sys.stdout.isatty():
    RED = GREEN = YELLOW = DIM = OFF = ""

failures: list[str] = []
warnings: list[str] = []
quiet = "--quiet" in sys.argv


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def dart_files(*subdirs: str) -> list[str]:
    out = []
    for sub in subdirs:
        out += glob.glob(os.path.join(ROOT, sub, "**", "*.dart"), recursive=True)
    return sorted(out)


def ok(msg: str) -> None:
    if not quiet:
        print(f"  {GREEN}ok{OFF}    {msg}")


def fail(check: str, msg: str) -> None:
    failures.append(f"{check}: {msg}")
    print(f"  {RED}FAIL{OFF}  {check}")
    print(f"        {msg}")


def warn(check: str, msg: str) -> None:
    warnings.append(f"{check}: {msg}")
    print(f"  {YELLOW}warn{OFF}  {check}")
    print(f"        {msg}")


def section(title: str) -> None:
    if not quiet:
        print(f"\n{DIM}── {title} {'─' * max(0, 60 - len(title))}{OFF}")


# ═══════════════════════════════════════════════════════════════════════════
# 1. Version number identical in all three places
#    Hintergrund: PROJECT_STATE nennt drei Orte, alles andere leitet ab.
#    A divergence would otherwise surface only in the delivered PDF, which
#    writes kAppVersion into its footer.
# ═══════════════════════════════════════════════════════════════════════════
def check_version() -> None:
    section("Version")
    pub = re.search(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$", read("pubspec.yaml"), re.M)
    if not pub:
        return fail("Version", "no version of the form X.Y.Z+build in pubspec.yaml")
    ver, build = pub.group(1), pub.group(2)

    app = re.search(r"const kAppVersion = '([^']+)'", read("lib/main.dart"))
    if not app:
        return fail("Version", "kAppVersion not found in lib/main.dart")
    if app.group(1) != ver:
        return fail("Version", f"pubspec {ver} != kAppVersion {app.group(1)}")

    badge = re.search(r"badge/version-([0-9.]+)-orange", read("README.md"))
    if not badge:
        return fail("Version", "version badge not found in README.md")
    if badge.group(1) != ver:
        return fail("Version", f"pubspec {ver} != README-Badge {badge.group(1)}")

    # Documents that carry a "State: vX.Y.Z+B" header. They are not derived
    # from anywhere, so they go stale silently — PLAY_DATA_SAFETY.md sat five
    # versions behind before this check existed.
    for rel in ("PROJECT_STATE.md", "docs/PLAY_DATA_SAFETY.md"):
        path = os.path.join(ROOT, rel)
        if not os.path.exists(path):
            continue
        head = re.search(r"^\*\*State:\*\*\s*v([0-9.]+)\+(\d+)", read(rel), re.M)
        if not head:
            warn("Version", f"{rel}: no 'State: vX.Y.Z+B' header found")
        elif head.group(1) != ver or head.group(2) != build:
            fail("Version",
                 f"{rel} says v{head.group(1)}+{head.group(2)}, "
                 f"pubspec says {ver}+{build}")

    ok(f"pubspec, kAppVersion and README badge agree ({ver}+{build})")


# ═══════════════════════════════════════════════════════════════════════════
# 2. The test badge in the README matches the actual count
#    K-2: a number in the documentation that does not grow with the code is
#    the same case as a comment carrying an outdated assumption.
# ═══════════════════════════════════════════════════════════════════════════
def check_test_count() -> None:
    section("Test count")
    actual = 0
    for f in dart_files("test"):
        with open(f, encoding="utf-8") as fh:
            # testWidgets counts too — the widget tests added in v0.4.34
            # were invisible to the previous pattern.
            actual += len(re.findall(r"^\s*(?:test|testWidgets)\(", fh.read(), re.M))
    badge = re.search(r"badge/tests-(\d+)%20passing", read("README.md"))
    if not badge:
        return fail("Test count", "test badge not found in README.md")
    if int(badge.group(1)) != actual:
        return fail("Test count",
                    f"README says {badge.group(1)}, counted {actual}")
    ok(f"README badge and test files agree ({actual})")


# ═══════════════════════════════════════════════════════════════════════════
# 3. i18n: completeness and no orphans
#    NEU-11 / 1.7: the Dart parity test checks EN against DE. What it cannot
#    see: whether a key used in the code exists at all (the app then shows
#    the bug marker) and whether keys have become orphaned.
# ═══════════════════════════════════════════════════════════════════════════
def check_i18n() -> None:
    section("i18n")
    table = set(re.findall(r"^\s*'([a-z0-9_]+)':\s*\{AppLocale",
                           read("lib/i18n/app_strings.dart"), re.M))
    if not table:
        return fail("i18n", "no keys found in app_strings.dart")

    used: set[str] = set()
    for f in dart_files("lib"):
        with open(f, encoding="utf-8") as fh:
            src = fh.read()
        used |= set(re.findall(r"\bt\('([a-z0-9_]+)'\)", src))
        used |= set(re.findall(r"(?:noteKey|titleKey|messageKey):\s*'([a-z0-9_]+)'", src))

    missing = sorted(used - table)
    if missing:
        fail("i18n", f"used in code but not defined: {missing}")
    else:
        ok(f"all {len(used)} keys in use are defined")

    # Orphans are only a warning: a key may legitimately be prepared for a
    # screen that is not wired up yet.
    #
    # app_strings.dart itself is NOT searched (v0.4.47): it names every key
    # in its own table, so with it in the search space no key could ever be
    # an orphan - this warning had never fired. Found when 'ped_hct_ek_reset'
    # turned out to have no user.
    referenced_anywhere: set[str] = set()
    strings_file = os.path.join(ROOT, "lib", "i18n", "app_strings.dart")
    for f in dart_files("lib", "test"):
        if os.path.samefile(f, strings_file):
            continue
        with open(f, encoding="utf-8") as fh:
            referenced_anywhere |= set(re.findall(r"'([a-z0-9_]+)'", fh.read()))
    orphans = sorted(table - referenced_anywhere)
    if orphans:
        warn("i18n", f"{len(orphans)} keys referenced nowhere: {orphans[:8]}")
    else:
        ok(f"no orphaned keys ({len(table)} in total)")


# ═══════════════════════════════════════════════════════════════════════════
# 4. Service worker placeholders and the sed patterns of the workflows
#    4.1 / N-2 / R-1: sw.js has been reworked repeatedly. The two
#    placeholders are the seam to CI — if the sed pattern no longer matches,
#    the job fails (good) or, without verification, silently ships a worker
#    without cache invalidation (bad).
# ═══════════════════════════════════════════════════════════════════════════
def check_sw_placeholders() -> None:
    section("Service worker ↔ CI")
    sw = read("web/sw.js")
    placeholders = {
        "BUILD_ID": "const BUILD_ID = 'DEV';",
        "BUILD_ASSETS": "const BUILD_ASSETS = [];",
    }
    for name, literal in placeholders.items():
        if literal not in sw:
            fail("SW placeholder", f"{literal!r} is no longer in web/sw.js")
        else:
            ok(f"{name} placeholder present")

    workflows = sorted(glob.glob(os.path.join(ROOT, ".github/workflows/*.yml")))
    if not workflows:
        return warn("SW ↔ CI", ".github/ missing from the package - workflows not checkable")

    for wf in workflows:
        with open(wf, encoding="utf-8") as fh:
            content = fh.read()
        if "Stamp service worker" not in content:
            continue
        name = os.path.basename(wf)
        if "const BUILD_ID = 'DEV';" not in content:
            fail("SW ↔ CI", f"{name}: sed pattern for BUILD_ID no longer matches sw.js")
        elif "const BUILD_ASSETS = \\[\\];" not in content and \
             "const BUILD_ASSETS = [];" not in content:
            fail("SW ↔ CI", f"{name}: pattern for BUILD_ASSETS no longer matches sw.js")
        else:
            ok(f"{name}: both patterns match web/sw.js")


# ═══════════════════════════════════════════════════════════════════════════
# 5. JavaScript syntax of sw.js
#    A syntax error here would otherwise surface only in the browser — and
#    the service worker is exactly the component that carries offline use.
# ═══════════════════════════════════════════════════════════════════════════
def check_sw_syntax() -> None:
    section("sw.js syntax")
    try:
        r = subprocess.run(["node", "--check", os.path.join(ROOT, "web/sw.js")],
                           capture_output=True, text=True)
    except FileNotFoundError:
        return warn("sw.js syntax", "node not installed - check skipped")
    if r.returncode != 0:
        fail("sw.js syntax", r.stderr.strip().splitlines()[0] if r.stderr else "node --check failed")
    else:
        ok("node --check passed")


# ═══════════════════════════════════════════════════════════════════════════
# 6. The combined report covers every calculating tab
#    B-1: the candidate list was a hand-maintained copy of the tab order. The
#    Dart test checks count and order; here we additionally check that every
#    screen with PDF sections is actually wired in — which the Dart test
#    cannot see.
# ═══════════════════════════════════════════════════════════════════════════
def check_combined_report() -> None:
    section("Combined report")
    builders = set()
    for f in dart_files("lib/screens"):
        with open(f, encoding="utf-8") as fh:
            builders |= set(re.findall(r"List<PdfSection>\s+(build\w+PdfSections)", fh.read()))
    main = read("lib/main.dart")
    used = set(re.findall(r"(build\w+PdfSections)\(", main))
    forgotten = sorted(builders - used)
    if forgotten:
        fail("Combined report",
             f"screens with PDF sections missing from the combined report: {forgotten}")
    else:
        ok(f"all {len(builders)} PDF builders are wired into the combined report")


# ═══════════════════════════════════════════════════════════════════════════
# 7. Default values must not reach the PDF unfiltered
#    C-1: a value from a setting is ALWAYS present. Written into a PDF row
#    unfiltered, it makes the tab permanently non-empty for the "only filled
#    tabs" filter — the tab is then attached to every report.
# ═══════════════════════════════════════════════════════════════════════════
def check_defaults_not_in_pdf() -> None:
    section("Defaults in the PDF")
    suspicious = []
    for f in dart_files("lib/screens"):
        with open(f, encoding="utf-8") as fh:
            src = fh.read()
        if "PdfSection" not in src:
            continue
        # Names of local variables that originate from a setting
        setting_vars = set(re.findall(r"final\s+(\w+)\s*=\s*\w*Settings\.instance\.\w+", src))
        if not setting_vars:
            continue
        for m in re.finditer(r"PdfRow\.numeric\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*?value:\s*([^,\n]+)", src):
            val = m.group(1).strip()
            if val not in setting_vars:
                continue
            # Documented exception: a row may carry a setting value when it
            # only comes into existence if input is present anyway — for
            # instance inside an `if (delNido) ...[`. The checker cannot
            # parse that reliably, so the exception is justified at the site
            # (within the preceding eight lines) rather than weakening the
            # check.
            preceding = src[:m.start()].splitlines()[-8:]
            if any("verify:ok" in line for line in preceding):
                continue
            line_no = src[:m.start()].count("\n") + 1
            suspicious.append(
                f"{os.path.basename(f)}:{line_no}: value: {val} (from a setting, unfiltered)")
    if suspicious:
        for s in suspicious:
            fail("Default in the PDF",
                 s + "\n        → use resultIf(...), or mark the line with"
                     "\n          `// verify:ok <reason>` as a deliberate exception")
    else:
        ok("no setting values written unfiltered into PDF rows")


# ═══════════════════════════════════════════════════════════════════════════
# 8. Listeners are detached again
#    Every addListener in a State class needs a removeListener in dispose(),
#    otherwise the singleton keeps the destroyed state alive.
# ═══════════════════════════════════════════════════════════════════════════
def check_listeners() -> None:
    section("Listeners")
    problems = []
    for f in dart_files("lib"):
        with open(f, encoding="utf-8") as fh:
            src = fh.read()
        add = len(re.findall(r"\.addListener\(", src))
        rem = len(re.findall(r"\.removeListener\(", src))
        # A listener on an own FocusNode is released by its dispose(), not by
        # removeListener — the node dies with the widget. Only listeners on
        # objects that OUTLIVE the widget (the settings singletons) have to be
        # detached, and those are the ones this check is for.
        own = len(re.findall(r"_focus\.addListener\(", src))
        if own and re.search(r"_focus\.dispose\(\)", src):
            add -= own
        if add != rem:
            problems.append(f"{os.path.relpath(f, ROOT)}: {add}x addListener, {rem}x removeListener")
    if problems:
        for p in problems:
            fail("Listeners", p)
    else:
        ok("addListener and removeListener are paired in every file")


# ═══════════════════════════════════════════════════════════════════════════
# 9. No dynamic casts, no print(), no SelectableText
#    D-1: `as List<List<String>>` on a Map<String, dynamic> only surfaces at
#    runtime. print() instead of debugPrint ends up in the release log.
#    SelectableText (v0.4.41): a read-only text field. In the browser its
#    copy menu is left to the browser, which on a phone never showed it, and
#    inside a SelectionArea it competes with the area. Selectable text is
#    Text inside a SelectionArea.
# ═══════════════════════════════════════════════════════════════════════════
def check_code_hygiene() -> None:
    section("Hygiene")
    casts, prints, selectables = [], [], []
    for f in dart_files("lib"):
        with open(f, encoding="utf-8") as fh:
            for n, line in enumerate(fh, 1):
                code = line.split("//")[0]
                if re.search(r"\bas\s+(List|Map|String|int|double|bool)\b", code):
                    casts.append(f"{os.path.relpath(f, ROOT)}:{n}")
                if re.search(r"(?<![\w.])print\(", code):
                    prints.append(f"{os.path.relpath(f, ROOT)}:{n}")
                if re.search(r"\bSelectableText\b", code):
                    selectables.append(f"{os.path.relpath(f, ROOT)}:{n}")
    if casts:
        warn("Hygiene", f"casts to base types: {casts}")
    else:
        ok("no casts to base types in lib/")
    if prints:
        fail("Hygiene", f"print() instead of debugPrint(): {prints}")
    else:
        ok("no bare print() in lib/")
    if selectables:
        fail("Hygiene", f"SelectableText instead of Text in a SelectionArea: {selectables}")
    else:
        ok("no SelectableText in lib/")


# ═══════════════════════════════════════════════════════════════════════════
# 10. Privacy policy: both versions in step
#     Block A: privacy_policy.md and web/privacy.html have to be changed
#     together. The date and the section count are checked.
# ═══════════════════════════════════════════════════════════════════════════
def check_privacy_pair() -> None:
    section("Privacy policy")
    md = read("privacy_policy.md")
    html = read("web/privacy.html")
    d_md = re.search(r"Stand / Last updated:\*\*\s*([0-9.]+)", md)
    d_html = re.search(r"Stand:\s*([0-9.]+)", html)
    if not d_md or not d_html:
        return warn("Privacy policy", "date not found in one of the two versions")
    if d_md.group(1) != d_html.group(1):
        fail("Privacy policy",
             f"privacy_policy.md ({d_md.group(1)}) and web/privacy.html "
             f"({d_html.group(1)}) carry different dates")
    else:
        ok(f"both versions carry the same date ({d_md.group(1)})")

    # The HTML page carries the date four times: static, and in the script per
    # language. The English one was forgotten in v0.4.51 and stayed a day old
    # until v0.4.56.
    day, month, year = d_md.group(1).split(".")
    names = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()
    english = f"Last updated: {int(day)} {names[int(month) - 1]} {year}"
    stale = [d for d in re.findall(r"Stand: ([0-9.]+)", html) if d != d_md.group(1)]
    if english not in html or stale:
        fail("Privacy policy", f"web/privacy.html: expected {english!r} and no other "
                               f"German date, found {stale or 'another English one'}")
    else:
        ok("the English date of the page agrees")

    n_md = len(re.findall(r"^## \d+\.", md, re.M)) // 2   # DE + EN
    n_html = len(re.findall(r"<h2>\d+\.", html)) // 2
    if n_md != n_html:
        fail("Privacy policy",
             f"{n_md} sections in the Markdown version, {n_html} in the HTML version")
    else:
        ok(f"both versions have {n_md} sections per language")

    # Up to v0.5.0 the page did not list the choice about the update check,
    # although the Markdown version did. Sections alone do not show that.
    rows_md = len(re.findall(r"^\| (?!Gespeichert|Stored)", md, re.M))
    rows_html = html.count("<tr><td>")
    if rows_md != rows_html:
        fail("Privacy policy", f"stored settings: {rows_md} rows in the Markdown version, "
                               f"{rows_html} in the HTML version (both languages)")
    else:
        ok(f"both versions list the same number of stored settings ({rows_md // 2})")

    imprint = read("web/impressum.html")
    if "data-address" in imprint:
        warn("Imprint", "web/impressum.html has no postal address yet (section 18(1) MStV)")
    else:
        ok("the imprint has an address")


# ═══════════════════════════════════════════════════════════════════════════
# 11. Standalone HTML pages carry a CSP
#     K-3: they sit in the hard precache and are served offline.
# ═══════════════════════════════════════════════════════════════════════════
def check_html_csp() -> None:
    section("CSP")
    missing = []
    for f in sorted(glob.glob(os.path.join(ROOT, "web/*.html"))):
        with open(f, encoding="utf-8") as fh:
            if "Content-Security-Policy" not in fh.read():
                missing.append(os.path.basename(f))
    if missing:
        fail("CSP", f"HTML pages without a Content-Security-Policy: {missing}")
    else:
        ok("every page in web/ carries a CSP")


# ═══════════════════════════════════════════════════════════════════════════
# 12. Unreferenced files in web/
#     Everything in web/ goes into the build and, since v0.4.6, into the
#     HARD precache — every visitor downloads it again on every deployment.
#     A file nobody requests is therefore not just dead weight but repeated
#     dead weight.
# ═══════════════════════════════════════════════════════════════════════════
def check_unreferenced_web_files() -> None:
    section("Files in web/")
    web = os.path.join(ROOT, "web")
    if not os.path.isdir(web):
        return warn("web/", "directory not found")

    # Always needed, even without a reference in the source.
    always = {"index.html", "manifest.json", "sw.js", "CNAME", "favicon.ico"}

    # Search space: everything that could name a file.
    haystack = ""
    for pattern in ("web/*.html", "web/*.js", "web/*.json", "lib/**/*.dart",
                    ".github/workflows/*.yml"):
        for f in glob.glob(os.path.join(ROOT, pattern), recursive=True):
            with open(f, encoding="utf-8", errors="replace") as fh:
                haystack += fh.read()

    # Report identical files too. That was the case with the three
    # pcalc-icon-v8 files: not source images but byte-identical copies of
    # favicon.png, favicon.ico and icons/Icon-192.png — leftovers from an
    # icon regeneration. The hint "identical to X" turns a vague warning
    # into a basis for a decision: a copy can go, an original has to move.
    by_hash: dict[str, list[str]] = {}
    for f in glob.glob(os.path.join(web, "**", "*"), recursive=True):
        if os.path.isdir(f):
            continue
        try:
            with open(f, "rb") as fh:
                digest = hashlib.md5(fh.read()).hexdigest()
        except OSError:
            continue
        by_hash.setdefault(digest, []).append(os.path.relpath(f, web).replace(os.sep, "/"))

    orphans = []
    for f in sorted(glob.glob(os.path.join(web, "*"))):
        if os.path.isdir(f):
            continue                      # assets/ and icons/ come from Flutter
        name = os.path.basename(f)
        if name in always:
            continue
        # Query strings (?v=10) are stripped by searching for the name only.
        if name in haystack:
            continue
        kb = os.path.getsize(f) / 1024
        with open(os.path.join(web, name), "rb") as fh:
            digest = hashlib.md5(fh.read()).hexdigest()
        twins = [t for t in by_hash.get(digest, []) if t != name]
        note = f" — identical to {', '.join(twins)}" if twins else ""
        orphans.append(f"{name} ({kb:.0f} KB){note}")

    if orphans:
        warn("web/", "referenced nowhere, yet end up in the precache:\n        "
                     + "\n        ".join(orphans))
    else:
        ok("every file in web/ is referenced somewhere")


# ═══════════════════════════════════════════════════════════════════════════
# 13. Every runtime dependency appears in the Data safety SDK table
#     Google attributes data transmitted by an embedded SDK to the app. The
#     "no data collected" declaration in the Play form therefore only holds
#     for the current dependency list. If a package that sends something is
#     added, the declaration becomes false — without anybody having done
#     anything wrong. This check forces one deliberate line per package
#     instead of relying on memory.
# ═══════════════════════════════════════════════════════════════════════════
def check_sdk_table() -> None:
    section("Data safety SDK table")
    doc_rel = "docs/PLAY_DATA_SAFETY.md"
    doc_path = os.path.join(ROOT, doc_rel)
    if not os.path.exists(doc_path):
        return warn("SDK table", f"{doc_rel} not found")
    try:
        import yaml
    except ImportError:
        return warn("SDK table", "PyYAML not installed - check skipped")

    pub = yaml.safe_load(read("pubspec.yaml"))
    deps = [d for d in (pub.get("dependencies") or {}) if d != "flutter"]
    doc = read(doc_rel)

    missing = [d for d in deps if f"`{d}`" not in doc]
    if missing:
        fail("SDK table",
             f"not listed in {doc_rel}: {missing}\n"
             f"        → check the package documentation for whether it sends\n"
             f"          data off the device and add a row to the SDK table.\n"
             f"          If it does, the Play form has to change as well.")
    else:
        ok(f"all {len(deps)} runtime dependencies are assessed in {doc_rel}")

    # The reverse: a row for a package that has long been removed is
    # misleading, but not an error.
    listed = set(re.findall(r"^\| `([a-z0-9_]+)` \|", doc, re.M))
    stale = sorted(listed - set(deps))
    if stale:
        warn("SDK table", f"assessed in {doc_rel} but no longer in "
                          f"pubspec.yaml: {stale}")


# ═══════════════════════════════════════════════════════════════════════════
# 14. pubspec.lock satisfies the constraints in pubspec.yaml
#     When file_picker was raised to ^11.0.3 the lock file initially stayed
#     at 8.3.7 — locally that surfaces at once because `flutter pub get`
#     rewrites it, but a package or a commit can carry the old version
#     along. CI would then build against different versions than the
#     development machine, which is precisely what a lock file prevents.
# ═══════════════════════════════════════════════════════════════════════════
def _satisfies(version: str, constraint: str) -> bool | None:
    """True/False, or None when the constraint form is not evaluated."""
    def parse(v: str) -> tuple[int, ...]:
        core = v.split("+")[0].split("-")[0]
        return tuple(int(x) for x in core.split(".") if x.isdigit())

    constraint = constraint.strip()
    if constraint in ("any", ""):
        return True
    if not constraint.startswith("^"):
        return None                      # ranges etc. are not evaluated here
    try:
        low = parse(constraint[1:])
        cur = parse(version)
    except ValueError:
        return None
    if cur < low:
        return False
    # Caret: up to the next major (or minor, when the major is 0)
    if low and low[0] > 0:
        return cur[0] == low[0]
    if len(low) > 1:
        return cur[:2] == low[:2]
    return True


def check_lockfile() -> None:
    section("pubspec.lock")
    try:
        import yaml
    except ImportError:
        return warn("pubspec.lock", "PyYAML not installed - check skipped")

    # A missing lock file is not an error but a `flutter pub get` that has
    # not been run yet — for instance right after unpacking a package that
    # deliberately omits it (see PROJECT_STATE § 7.23).
    if not os.path.exists(os.path.join(ROOT, "pubspec.lock")):
        return warn("pubspec.lock",
                    "not present - run `flutter pub get`; the lock file it\n"
                    "        writes belongs in the commit.")

    pub = yaml.safe_load(read("pubspec.yaml"))
    lock = yaml.safe_load(read("pubspec.lock"))
    packages = lock.get("packages") or {}

    problems, unchecked = [], 0
    for name, constraint in (pub.get("dependencies") or {}).items():
        if name == "flutter" or not isinstance(constraint, str):
            continue
        entry = packages.get(name)
        if not entry:
            problems.append(f"{name}: in pubspec.yaml but not in pubspec.lock")
            continue
        version = str(entry.get("version", ""))
        verdict = _satisfies(version, constraint)
        if verdict is None:
            unchecked += 1
        elif not verdict:
            problems.append(f"{name}: locked at {version}, required is {constraint}")

    if problems:
        fail("pubspec.lock",
             "\n        ".join(problems)
             + "\n        → run `flutter pub get` and commit the rewritten"
               "\n          pubspec.lock.")
    else:
        note = f", {unchecked} not evaluated" if unchecked else ""
        ok(f"all locked versions satisfy their constraints{note}")


# ═══════════════════════════════════════════════════════════════════════════
# 15. The documentation states the right number of checks
#     Same case as check 2. PROJECT_STATE said 15 while README said 20 and
#     19 existed: nobody recounts a number in prose (v0.4.52).
# ═══════════════════════════════════════════════════════════════════════════
def check_check_count() -> None:
    section("Number of checks")
    actual = len(CHECKS)
    stated = {
        "README.md": r"# (\d+) cross-cutting checks",
        "PROJECT_STATE.md (§ 1)": r"# (\d+) cross-language checks",
        "PROJECT_STATE.md (§ 7.7)": r"consistency_check\.py`\*\* — (\d+) checks",
        "tool/verify/README.md": r"documentation\. (\d+) checks",
    }
    wrong = []
    for place, pattern in stated.items():
        m = re.search(pattern, re.sub(r"[ \t]*\n[ \t]*", " ", read(place.split(" ")[0])))
        if not m:
            wrong.append(f"{place}: number not found")
        elif int(m.group(1)) != actual:
            wrong.append(f"{place}: says {m.group(1)}")
    if wrong:
        fail("Number of checks", f"{actual} checks exist, but " + "; ".join(wrong))
    else:
        ok(f"all {len(stated)} places in the documentation agree ({actual})")


# ═══════════════════════════════════════════════════════════════════════════
# 16. SourceRef.doi holds identifiers only, never prose
#     Source 35 (Calafiore 2020) kept its German description inside the `doi`
#     field and never got a noteKey, because the conversion worked from a
#     hand-written list. Three further entries kept a German remnant, because
#     the script treated the LAST segment separated by a middle dot as the
#     description — and their descriptions contained a middle dot themselves
#     (a unit, or several equations).
#
#     Checked here rather than in a Dart test on purpose: AppSources has no
#     list of all entries, and maintaining one by hand would be the same trap
#     as the hard-wired TabController. Reading the source text catches every
#     entry, including ones added later.
#
#     Also: the source list in the README carries the same numbers. [39]
#     (Rosenthal 1948) stood there for months without an entry in the app,
#     while the card it belongs to named another paper (v0.4.52).
# ═══════════════════════════════════════════════════════════════════════════
def check_source_refs() -> None:
    section("Source references")
    src = read("lib/widgets/common.dart")
    start = src.find("class AppSources {")
    if start < 0:
        return warn("Source refs", "AppSources not found in common.dart")
    body = src[start:]

    entries = re.findall(r"static const (\w+) = SourceRef\((.*?)\n  \);", body, re.S)
    if not entries:
        return fail("Source refs", "no SourceRef entries found")

    prose = []
    for name, entry in entries:
        m = re.search(r"doi: '((?:[^']|\\')*)'", entry)
        if not m:
            continue
        # Dart escapes the middle dot as \u00b7 in some entries, so the
        # literal escape has to be normalised before splitting — otherwise
        # those entries look like a single identifier and slip through. That
        # gap hid two further German descriptions on the first run.
        doi = m.group(1).replace("\\u00b7", "·")
        parts = [p.strip() for p in doi.split("·") if p.strip()]
        # Several identifiers separated by a middle dot are legitimate
        # (doi + PMID). Only a segment that is not an identifier is prose —
        # checking the count instead produced false positives.
        for part in parts:
            if not re.match(r"^(doi:|PMID:|PMCID:|ISBN|https?://|www\.)", part):
                prose.append(f"{name}: {part[:60]}")

    if prose:
        fail("Source refs",
             "doi field contains prose instead of identifiers:\n        "
             + "\n        ".join(prose)
             + "\n        → move it into a noteKey and add an EN/DE pair")
    else:
        ok(f"all {len(entries)} doi fields contain identifiers only")

    in_app = sorted(int(n) for n in re.findall(r"^\s+num: (\d+),", body, re.M))
    in_readme = sorted(int(n) for n in re.findall(r"^\| \[(\d+)\]", read("README.md"), re.M))
    if in_app != in_readme:
        fail("Source refs", "numbers differ between AppSources and the README: "
             f"{sorted(set(in_app) ^ set(in_readme)) or 'a number is used twice'}")
    else:
        ok(f"README lists the same {len(in_app)} sources")



# ═══════════════════════════════════════════════════════════════════════════
# 17. No German left in anything the CI or a release publishes
#     The v0.4.24–v0.4.32 conversion covered comments. It missed the strings
#     that get PUBLISHED: the release notes in release.yml (visible on every
#     GitHub release page) and roughly thirty ::error / echo messages that end
#     up in the public Actions log. Comments are read by contributors, but
#     these are read by everyone — so they matter more, not less.
#
#     Deliberately limited to workflows. The console output of start.bat and
#     serve.ps1 stays German on purpose (PROJECT_STATE § 7.8): it is read by
#     the people who use the offline package.
# ═══════════════════════════════════════════════════════════════════════════
def check_published_strings() -> None:
    section("Published strings")
    try:
        import yaml
    except ImportError:
        return warn("Published strings", "PyYAML not installed — check skipped")

    files = sorted(glob.glob(os.path.join(ROOT, ".github/workflows/*.yml")))
    if not files:
        return warn("Published strings", ".github/ missing from the package")

    # Umlauts, plus function words, plus the German participle pattern
    # ge…t / ge…en. The word list alone was not enough: "key.properties
    # geschrieben." and "Keystore dekodiert" passed it, so a reintroduced
    # message would have slipped through — the counter-check caught that.
    #
    # Still deliberately narrow, because a false positive would train people
    # to ignore the check. English words that would match the participle
    # pattern (get, gen, …) are excluded by requiring at least six letters.
    german = re.compile(
        r"[äöüßÄÖÜ]"
        r"|\b(nicht|fehlt|wird|wurde|gefunden|waere|geaendert|Dateien|ohne"
        r"|fuer|Abbruch|leer|kein|keine|eine|einen|und|oder|aber|dass|damit"
        r"|wenn|dann|sonst|muss|kann|soll|hier|diese|dieser|dieses)\b"
        r"|\bge[a-z]{4,}(?:t|en)\b"
        # Loanword participles without the ge- prefix: dekodiert, konfiguriert,
        # installiert. English has no -iert ending, so this is unambiguous.
        r"|\b[a-zäöü]{4,}iert\b")

    hits = []
    for wf in files:
        name = os.path.basename(wf)
        doc = yaml.safe_load(open(wf, encoding="utf-8"))
        for job in (doc.get("jobs") or {}).values():
            for step in job.get("steps", []):
                # Messages printed into the Actions log
                for line in (step.get("run") or "").splitlines():
                    if re.search(r"echo|::error|::warning|print\(", line) \
                            and german.search(line):
                        hits.append(f"{name}: {line.strip()[:70]}")
                # Anything handed to an action — release notes above all
                for key, value in (step.get("with") or {}).items():
                    if isinstance(value, str) and german.search(value):
                        hits.append(f"{name}: with.{key}")

    if hits:
        fail("Published strings",
             "German in text that CI or a release publishes:\n        "
             + "\n        ".join(hits))
    else:
        ok("no German in CI messages or release notes")


# ═══════════════════════════════════════════════════════════════════════════
# 18. Workflows: valid YAML, syntactically correct shell blocks
# ═══════════════════════════════════════════════════════════════════════════
def check_workflows() -> None:
    section("Workflows")
    files = sorted(glob.glob(os.path.join(ROOT, ".github/workflows/*.yml")))
    if not files:
        return warn("Workflows", ".github/ missing from the package")
    try:
        import yaml  # noqa
    except ImportError:
        return warn("Workflows", "PyYAML not installed - check skipped")
    import yaml
    for wf in files:
        name = os.path.basename(wf)
        try:
            doc = yaml.safe_load(open(wf, encoding="utf-8"))
        except Exception as e:
            fail("Workflows", f"{name}: invalid YAML - {e}")
            continue
        bad = []
        for job in (doc.get("jobs") or {}).values():
            for step in job.get("steps", []):
                if "run" in step:
                    r = subprocess.run(["bash", "-n"], input=step["run"],
                                       text=True, capture_output=True)
                    if r.returncode != 0:
                        bad.append(step.get("name", "?"))
        if bad:
            fail("Workflows", f"{name}: shell syntax errors in {bad}")
        else:
            ok(f"{name}: valid YAML, all run blocks syntactically correct")


# ═══════════════════════════════════════════════════════════════════════════
# 19. Intended purpose: published texts must not contradict it
#     The app is intended for education only (PROJECT_STATE § 7.5p). What the
#     manufacturer writes in instructions and descriptions defines that
#     purpose, so one sentence about use in theatre undoes the disclaimer.
#     Up to v0.4.50 README, SECURITY and OFFLINE_WINDOWS each had one.
# ═══════════════════════════════════════════════════════════════════════════
def check_intended_purpose() -> None:
    section("Intended purpose")
    files = ("README.md", "SECURITY.md", "OFFLINE_WINDOWS.md", "pubspec.yaml",
             "privacy_policy.md", "web/privacy.html", "web/manifest.json",
             "web/index.html", "lib/i18n/app_strings.dart",
             "lib/utils/pdf_export.dart", ".github/workflows/release.yml")
    contradicting = re.compile(
        r"operating (?:theatre|room)|\bOR (?:documentation|tablet|table)\b"
        r"|medical calculator|clinical tool|clinical workstation"
        r"|inform clinical work|personal use(?! but cannot be published)"
        r"|persönliche[nr]? Nutzung|Perfusionsbericht|Perfusion report"
        r"|\bim OP\b|OP-Dokumentation"
        # v0.4.53: wording that reads as an instruction for a running case,
        # or that names a patient as the source of an entered value. Each of
        # these stood in the app until this release; the MDR review asked
        # for them because a reader takes them as use on a patient, not as
        # an explanation.
        r"|recalculate the \w+ rate|bei Flussänderung neu berechnen"
        r"|when the flow changes, enter it again|Ändert er sich, neu eingeben"
        r"|[Pp]atient'?s? serum|Patienten-Serum|Serum-Kaliumwert des Patienten"
        r"|Cross-check against|Gegenprobe zur"
        r"|live Perfusor rate|Patienten- und Messwerte"
        r"|Patientenbezug aufweist|identifiable patient", re.I)
    # The other direction, and just as damaging (v0.4.53). Declaring the
    # intended purpose is the manufacturer's own (Art. 2(12) MDR); declaring
    # the classification that follows from it is not. Up to v0.4.52 the
    # privacy policy, SECURITY.md and docs/PLAY_DATA_SAFETY.md stated
    # outright that the app "is not a medical device within the meaning of
    # Regulation (EU) 2017/745" - a public assertion about a question an
    # authority or a court decides, and the sentence that would be quoted
    # back if the classification ever went the other way.
    overclaiming = re.compile(
        r"(?:is|are) not a medical device"
        r"|kein Medizinprodukt"
        r"|nicht als Medizinprodukt (?:einzustufen|anzusehen)"
        r"|no medical device", re.I)
    claim_files = files + ("docs/PLAY_DATA_SAFETY.md", "AI-NOTICE.md",
                           "CONTRIBUTING.rst")

    def plain(rel: str) -> str:
        """The text without the emphasis that sits between the words.

        The first version of this check missed `is **not a medical device**`
        in SECURITY.md, because the two asterisks stand between "is" and
        "not" and `\\s+` does not match them. Markdown bold, underscores and
        HTML tags are stripped and runs of whitespace collapsed, so the same
        sentence is found whichever file it is written in.
        """
        t = re.sub(r"<[^>]+>", " ", read(rel))
        t = t.replace("*", " ").replace("_", " ")
        return re.sub(r"\s+", " ", t)

    hits = [f"{f}: {m.group(0)}" for f in files
            for m in contradicting.finditer(read(f))]
    over = [f"{f}: {m.group(0)}" for f in claim_files
            for m in overclaiming.finditer(plain(f))]
    if hits:
        fail("Intended purpose",
             "wording that contradicts 'education only':\n        "
             + "\n        ".join(hits))
    elif over:
        fail("Intended purpose",
             "states the MDR classification instead of the intended purpose "
             "- that is not the manufacturer's to declare:\n        "
             + "\n        ".join(over))
    else:
        ok(f"{len(files)} published files state the purpose, none the classification")


# ═══════════════════════════════════════════════════════════════════════════
# 20. No font is fetched from elsewhere
#     Flutter's web engine downloads a Noto font from fonts.gstatic.com for
#     every character the bundled fonts lack. Up to v0.4.51 that happened for
#     the flags on the language page, the robot in the info dialog and a
#     superscript T, although the privacy policy says otherwise (§ 7.5s).
# ═══════════════════════════════════════════════════════════════════════════
def font_characters(rel: str) -> set[int]:
    """Code points of a TrueType font (cmap formats 4 and 12), standard library only."""
    with open(os.path.join(ROOT, rel), "rb") as fh:
        d = fh.read()

    def u16(o: int) -> int:
        return struct.unpack_from(">H", d, o)[0]

    def u32(o: int) -> int:
        return struct.unpack_from(">I", d, o)[0]

    cmap = next(u32(12 + 16 * i + 8) for i in range(u16(4))
                if d[12 + 16 * i:16 + 16 * i] == b"cmap")
    chars: set[int] = set()
    for i in range(u16(cmap + 2)):
        t = cmap + u32(cmap + 4 + 8 * i + 4)
        if u16(t) == 12:
            for g in range(u32(t + 12)):
                start, end, _ = struct.unpack_from(">III", d, t + 16 + 12 * g)
                chars.update(range(start, end + 1))
        elif u16(t) == 4:
            n = u16(t + 6) // 2
            for s in range(n):
                end, start = u16(t + 14 + 2 * s), u16(t + 16 + 2 * n + 2 * s)
                delta = u16(t + 16 + 4 * n + 2 * s)
                at = t + 16 + 6 * n + 2 * s
                offset = u16(at)
                for c in range(start, min(end, 0xFFFE) + 1):
                    glyph = c if offset == 0 else u16(at + offset + 2 * (c - start))
                    if (glyph and (glyph + delta) & 0xFFFF) or (offset == 0 and (c + delta) & 0xFFFF):
                        chars.add(c)
    return chars


def dart_strings(source: str) -> list[tuple[int, str]]:
    """(line, text) of every string literal, escapes resolved, comments skipped."""
    out, i, line = [], 0, 1
    while i < len(source):
        c = source[i]
        if source.startswith("//", i):
            i = source.find("\n", i)
            if i < 0:
                break
        elif source.startswith("/*", i):
            j = source.index("*/", i) + 2
            line += source.count("\n", i, j)
            i = j
        elif c in "'\"":
            raw = i > 0 and source[i - 1] == "r"
            quote = source[i:i + 3] if source[i:i + 3] in ("'''", '"""') else c
            j, text = i + len(quote), ""
            while j < len(source) and not source.startswith(quote, j):
                m = None if raw else re.match(
                    r"\\u\{([0-9a-fA-F]+)\}|\\u([0-9a-fA-F]{4})", source[j:j + 12])
                if m:
                    text += chr(int(m.group(1) or m.group(2), 16))
                    j += len(m.group(0))
                elif source[j] == "\\" and not raw:
                    text += "" if source[j + 1] in "nrt" else source[j + 1]
                    j += 2
                else:
                    text += source[j]
                    j += 1
            out.append((line, text))
            line += source.count("\n", i, j)
            i = j + len(quote)
        else:
            line += c == "\n"
            i += 1
    return out


def check_bundled_fonts() -> None:
    section("Bundled fonts")
    fonts = re.findall(r"asset: (assets/fonts/\S+\.ttf)", read("pubspec.yaml"))
    if not re.search(r"^\s*- family: Roboto\s*$", read("pubspec.yaml"), re.M) or not fonts:
        fail("Bundled fonts", "pubspec.yaml does not bundle the family 'Roboto' — "
             "the web version would show no text at all")
        return
    available = set.intersection(*(font_characters(f) for f in fonts))
    missing = [f"{os.path.relpath(f, ROOT)}:{line}: U+{ord(c):04X} in {text[:50]!r}"
               for f in dart_files("lib")
               for line, text in dart_strings(open(f, encoding="utf-8").read())
               for c in sorted(set(text))
               if ord(c) >= 32 and ord(c) not in available]
    if missing:
        fail("Bundled fonts", "not in every bundled Roboto file, the web version would "
             "fetch a font for it (write it differently, e.g. 'f(T)'):\n        "
             + "\n        ".join(missing))
    else:
        ok(f"every character in lib/ exists in all {len(fonts)} bundled fonts")

    policy = re.search(r'Content-Security-Policy" content="([^"]*)"', read("web/index.html"))
    foreign = [d.strip() for d in policy.group(1).split(";")
               if re.search(r"https?:|\*", d)] if policy else ["no policy found"]
    if foreign:
        fail("Bundled fonts", f"web/index.html allows another origin: {foreign}")
    else:
        ok("the CSP of the app allows no other origin")


# ═══════════════════════════════════════════════════════════════════════════
# 21. Update check: permission, build marks and service worker belong together
#     v0.4.56 gave the APK the INTERNET permission, but not the bundle for
#     Google Play. The privacy policy, the notice in the app and the Play data safety
#     form all rest on this split, but it is spread over Gradle, two
#     manifests and three workflows. And if sw.js answered version.json from
#     its cache, the web app would never notice a new version.
# ═══════════════════════════════════════════════════════════════════════════
def check_update_channels() -> None:
    section("Update check")

    def permissions(rel: str) -> list[str]:
        source = re.sub(r"<!--.*?-->", "", read(rel), flags=re.S)
        return re.findall(r"<uses-permission[^>]*android:name=\"([^\"]+)\"", source)

    problems = []
    main_manifest = permissions("android/app/src/main/AndroidManifest.xml")
    if main_manifest:
        problems.append(f"the main manifest requests {main_manifest}, Google Play would get it")
    apk_manifest = permissions("android/app/src/apk/AndroidManifest.xml")
    if apk_manifest != ["android.permission.INTERNET"]:
        problems.append(f"src/apk/AndroidManifest.xml requests {apk_manifest}")
    gradle = read("android/app/build.gradle.kts")
    if not re.search(r'if \(updateChannel != "play"\) \{\s*sourceSets\.getByName\("release"\)'
                     r'\.manifest\.srcFile\("src/apk/AndroidManifest\.xml"\)', gradle):
        problems.append("build.gradle.kts no longer keeps src/apk out of UPDATE_CHANNEL=play")
    if not re.search(r'if \(updateChannel != "play" &&.*?startsWith\("bundle"\).*?'
                     r'throw GradleException', gradle, re.S):
        problems.append("build.gradle.kts no longer refuses a bundle without UPDATE_CHANNEL=play")

    def build_commands(rel: str) -> dict[str, str]:
        """target -> complete command, continuation lines joined, comments dropped"""
        source = "\n".join(l for l in read(rel).splitlines()
                           if not l.lstrip().startswith("#"))
        source = re.sub(r"\\\n\s*", " ", source)
        return {m.group(1): m.group(0)
                for m in re.finditer(r"flutter build (\w+)[^\n]*", source)}

    release = build_commands(".github/workflows/release.yml")
    offline = build_commands(".github/workflows/offline-bundle.yml")
    deploy = build_commands(".github/workflows/deploy.yml")
    for where, command, channel in (
            ("release.yml, APK", release.get("apk", ""), "apk"),
            ("release.yml, bundle", release.get("appbundle", ""), "play"),
            ("release.yml, offline package", release.get("web", ""), "windows"),
            ("offline-bundle.yml", offline.get("web", ""), "windows")):
        if not re.search(rf"--dart-define=UPDATE_CHANNEL={channel}\b", command):
            problems.append(f"{where}: UPDATE_CHANNEL={channel} is missing")
        if channel == "windows" and "--dart-define=BUILD_DATE=" not in command:
            problems.append(f"{where}: BUILD_DATE is missing, the package would never "
                            f"point out its age")
    if "UPDATE_CHANNEL" in deploy.get("web", ""):
        problems.append("deploy.yml: the web site needs no UPDATE_CHANNEL")

    if "if (url.pathname.endsWith('/version.json')) return;" not in read("web/sw.js"):
        problems.append("web/sw.js no longer lets version.json through to the server")
    for wf in ("deploy.yml", "release.yml", "offline-bundle.yml"):
        if "'version.json'" in read(f".github/workflows/{wf}"):
            problems.append(f"{wf} takes version.json out of the precache, the app reads "
                            f"from there which build is stored")

    if problems:
        fail("Update check", "\n        ".join(problems))
    else:
        ok("INTERNET for the APK, not for Google Play, every build is marked, "
           "sw.js lets version.json through")


CHECKS = (check_version, check_test_count, check_i18n,
          check_sw_placeholders, check_sw_syntax, check_combined_report,
          check_defaults_not_in_pdf, check_listeners, check_code_hygiene,
          check_privacy_pair, check_html_csp,
          check_unreferenced_web_files, check_sdk_table,
          check_lockfile, check_check_count, check_source_refs,
          check_published_strings, check_workflows,
          check_intended_purpose, check_bundled_fonts,
          check_update_channels)


def main() -> int:
    print(f"\n{DIM}PerfusionCalc — repository consistency check{OFF}")
    print(f"{DIM}Repository: {ROOT}{OFF}")
    for check in CHECKS:
        try:
            check()
        except Exception as e:  # a broken check must not abort the run
            fail(check.__name__, f"check itself failed: {e}")

    print()
    if failures:
        print(f"{RED}{len(failures)} failure(s){OFF}"
              + (f", {len(warnings)} warning(s)" if warnings else ""))
        return 1
    print(f"{GREEN}All checks passed{OFF}"
          + (f", {len(warnings)} warning(s)" if warnings else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
