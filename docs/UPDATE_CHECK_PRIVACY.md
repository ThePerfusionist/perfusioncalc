# Update check — data protection record

**Since:** v0.4.56 · **As of:** 2 January 2027 (v0.5.1) · **Controller:** Nils Röder,
perfusioncalc@unbox.at

What the update check transmits, why that is considered permissible, and what is
still uncertain. The privacy policy ([`privacy_policy.md`](../privacy_policy.md),
sections 4 to 10) tells users the same in short form.

> Written with care, but not legal advice. Section 6 lists what a lawyer should
> look at.

---

## 1. What happens, per build

| Build | Asks | When | Stores on the device |
|---|---|---|---|
| APK, local builds included | `github.com/ThePerfusionist/perfusioncalc/releases/latest`, one HEAD request, redirect not followed | once a week while the app is in use, only with consent; or on tap | the answer, with a yes also its day and the wording it was given to, time of last check, version found, "Later" date |
| Web app | `perfusioncalc.de/version.json`, its own server | at start-up, weekly while open, or on tap | "Later" date |
| Offline package for Windows | nobody | compares its build date with the clock of the computer; hint after six months | "Later" date |
| Google Play | nobody, Play delivers the updates | — | nothing |
| iOS, desktop | nobody | — | nothing |

After a no, or once the check is turned off, the only entry left is that answer.

The request of the APK carries the user agent `PerfusionCalc` and nothing about the
device: no installed version, no model, no Android release, no identifier, no
cookie. The answer is a version number, which the app compares itself. Tests hold
this in place (`test/update_check_test.dart`), and the release workflow checks the
permissions of the finished files.

## 2. Record of processing (Art. 30 GDPR)

| | |
|---|---|
| Processing | Update check of the Android APK |
| Purpose | Pointing out new versions, so that nobody learns with faulty or outdated formulas, limits or sources |
| Data subjects | Users of the APK from GitHub |
| Categories of data | IP address, time, requested address, name of the app |
| Recipients | GitHub, Inc. (USA) and GitHub B.V. (Netherlands), as controllers for their own logs |
| Third country | USA. GitHub states that it is certified under the EU-U.S. Data Privacy Framework (Art. 45 GDPR) and uses standard contractual clauses elsewhere |
| Retention | None at the developer, who receives no data. At GitHub according to its privacy statement, which gives no fixed period |
| Security (Art. 32) | HTTPS only, address fixed in the code, only the expected answer is accepted |

The web app adds nothing to the processing that section 6 of the privacy policy
describes for the hosting: `version.json` comes from the same server as the page.

A data protection impact assessment (Art. 35) is not required: no special
categories, no profiling, no large-scale monitoring.

## 3. Legal basis: consent for the automatic check

Art. 6(1)(a) GDPR, and section 25(1) TDDDG for what is stored on the device.

**Why consent and not legitimate interest.** The first draft of v0.4.56 rested on
legitimate interest, with a notice that had to be confirmed. The German supervisory
authorities name automatic update functions as a case that can require consent (DSK,
*Orientierungshilfe digitale Dienste*, version 1.2, no. 22), and the European Data
Protection Board counts software that calls a server on its own as a possible access
to the device (Guidelines 2/2023, no. 33). The maintainer then asked for a real choice
next to the language selection (30 December 2026). With a question already on the
screen, consent is the clearer basis under both laws.

**How the requirements are met** (Art. 4(11) and 7 GDPR, recital 32):

| Requirement | In the app |
|---|---|
| Unambiguous, by a clear act | "Yes" and "No" side by side, equal in size. Neither is preselected. "Next" stays locked until one is chosen, and the answer counts on leaving the page |
| Informed | With "Yes" the app says who receives what and how often, that data also reach the USA, how to stop it, and who is responsible (since v0.5.1). Below that are links to our privacy policy and to GitHub's |
| Freely given | The app works in full without it. "No" is one tap, without a second question |
| Specific | One purpose, one recipient |
| Withdrawal as easy as giving (Art. 7(3)) | Switch in the menu. The dialog in front of it names the consequences in neutral words and gives both answers the same weight |
| Demonstrable (Art. 7(1)) | The answer is stored on the device only, since v0.5.1 with its day and the number of the wording (`UpdateCheck.noticeVersion`). A central record would need the very data the app avoids |

**Who is asked where.** On the first start, on the page with the language. After an
update from an older version, which has shown its guide already, in a strip above the
tabs. Whoever leaves without an answer has not consented: no request is made and the
strip keeps asking. Turning the switch on shows the same text first.

**The check by hand** needs no consent. The user requests the information (section
25(2) no. 2 TDDDG), and Art. 6(1)(f) GDPR covers the IP address without which it could
not be answered. The dialog names GitHub and links both statements. The same holds for
the download, which happens in the browser.

## 4. What needs no consent

- **Web app.** `version.json` comes from the server that has just delivered the page,
  so nobody new receives anything. Stored is only what the user sets: "Later" and the
  switch (section 25(2) no. 2 TDDDG). A question would also promise too much: the
  browser fetches a new version at start-up by itself, whatever the answer.
- **Offline package.** No request at all.
- **Google Play.** No check of our own.

Information used only inside the device is no access in the sense of Art. 5(3) of the
ePrivacy Directive as long as it does not leave it (Guidelines 2/2023, no. 44). The
comparison of the version numbers happens there.

## 5. Before changing anything here

These belong together. If one changes, check the others:

- `privacy_policy.md` and `web/privacy.html`, sections 2, 4 to 10
- `UpdateCheck.noticeVersion`, to be raised with every new wording of `update_notice`. If
  the new one covers more (another recipient, more data), an older yes no longer counts
  and the app has to ask again
- the texts in the app, `update_notice`, `update_question` and `update_privacy_note` in
  `lib/i18n/app_strings.dart`
- `docs/PLAY_DATA_SAFETY.md`: the bundle for Google Play must stay without the
  permission, otherwise the form becomes false
- this file

Not without a new assessment: transmitting the installed version, a counter or an
identifier; another host; a text or a link taken from the answer; a request before
consent; a preselected answer; a check in the background.

## 6. Legal review of 31 December 2026

Done with Claude from the point of view of a data protection lawyer, not by one. Result:

- The consent meets Art. 4(11) and 7 GDPR. Added in v0.5.1: the person responsible in the
  notice, day and wording of the yes.
- That the web app needs none is defensible. A strict reading of Guidelines 2/2023 could
  see the weekly request of an open page differently, the risk is small.

Still for a lawyer, along with the medical device question:

- **GitHub Pages.** The Data Protection Agreement of GitHub covers its paid plans, not a
  free account. GitHub calls itself a controller towards visitors, which makes the
  present arrangement defensible, not certain. The clean way is a host in the EU with a
  processing agreement.
- **Postal address.** Section 18(1) MStV asks for one in the legal notice. Since
  2 January 2027 `web/impressum.html` gives the c/o address of a service that accepts
  formal service of documents. No supreme court has decided yet whether such an address is
  enough.
- The Data Privacy Framework is under appeal at the Court of Justice (C-703/25 P, no
  judgment as of December 2026). If it falls, section 8 of the privacy policy needs a new
  basis for the USA.

## Sources

- [Section 18 MStV](https://bravors.brandenburg.de/vertraege/mstv/7), legal notice
- GitHub, [customer terms](https://github.com/customer-terms), scope of the Data Protection Agreement
- DSK, [Orientierungshilfe digitale Dienste, version 1.2](https://datenschutzkonferenz-online.de/media/oh/OH_Digitale_Dienste.pdf)
- EDPB, [Guidelines 2/2023 on the technical scope of Art. 5(3) ePrivacy Directive](https://edpb.europa.eu/system/files/2024-10/edpb_guidelines_202302_technical_scope_art_53_eprivacydirective_v2_en_0.pdf)
- [Section 25 TDDDG](https://www.gesetze-im-internet.de/ttdsg/__25.html)
- [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement), effective 27 April 2026
- Court of Justice, [C-703/25 P, Latombe v Commission](https://eur-lex.europa.eu/eli/C/2025/6610/oj)
- Google Play, [Device and Network Abuse](https://support.google.com/googleplay/android-developer/answer/9888379)
