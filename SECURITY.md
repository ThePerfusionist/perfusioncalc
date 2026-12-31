# Security Policy

PerfusionCalc is a learning app for cardiac perfusion. It has **no medical
purpose**, carries no CE marking, has not been through a conformity assessment
under Regulation (EU) 2017/745 (MDR), and must not be used on patients. Reports are taken seriously all the same: people learn from
the numbers it shows.

## Supported versions

Only the latest release receives fixes. Older versions are not patched;
please update before reporting.

| Version | Supported |
|---|---|
| latest release | yes |
| everything older | no |

Current release: see the [releases page](https://github.com/ThePerfusionist/perfusioncalc/releases).

## Reporting a vulnerability

**Preferred:** [GitHub Private Vulnerability Reporting](https://github.com/ThePerfusionist/perfusioncalc/security/advisories/new)
— keeps the report out of the public issue tracker until a fix exists.

**Alternative:** perfusioncalc@unbox.at

Please do not open a public issue for anything exploitable.

### What helps

- Affected version (info button at the top right) and platform (Web / Android / iOS / offline Windows bundle)
- Steps to reproduce, ideally minimal
- The file and line, if you already found them
- What an attacker gains — impact matters more than severity labels

### What to expect

This is a single-maintainer project run in spare time, so response
times are honest rather than aspirational:

| | |
|---|---|
| Acknowledgement | within 7 days |
| Initial assessment | within 14 days |
| Fix for a confirmed high-impact issue | next release, and a note in the release text |

If you have not heard back after 14 days, send a reminder — the report was
probably missed, not ignored.

## In scope

- The Flutter app (Android, iOS, web at [perfusioncalc.de](https://perfusioncalc.de))
- The offline Windows bundle, including its bundled Caddy configuration
- The build and release pipeline (`.github/workflows/`), including signing and supply-chain concerns
- The service worker and its caching behaviour
- **Incorrect calculations.** These are not classic security bugs but
  are treated with the same urgency: a wrong number that looks plausible is
  the most dangerous failure this project has. Please cite the primary
  literature you checked against.

## Out of scope

- GitHub Pages / GitHub infrastructure itself — report those to GitHub
- Missing HTTP security headers that GitHub Pages cannot set
  (`X-Frame-Options`, `Permissions-Policy`; the reasoning is documented in `web/index.html`)
- Findings from automated scanners without a demonstrated impact
- Social engineering, physical access, or attacks requiring a compromised device

## Data handling

Through the app the developer receives no personal data, and there is no account system. The APK from
GitHub declares `INTERNET` for one purpose, a weekly question to GitHub for the latest
version number, asked only with the consent of the user; the bundle for Google Play declares no permission. Details:
[privacy policy](https://perfusioncalc.de/privacy.html) and
[docs/UPDATE_CHECK_PRIVACY.md](docs/UPDATE_CHECK_PRIVACY.md).

The answer to that question is a number and never an address: every link the update
hint opens is fixed in the code, and Android accepts an update only if it carries the
same signature.

Values entered are held in memory only. **If you report a bug, do not attach
real patient data** — construct an equivalent example instead.

## Credit

Reporters are credited in the release notes unless they prefer otherwise.
There is no bug bounty; this is an unfunded open-source project.
