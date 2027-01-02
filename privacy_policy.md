# Datenschutzerklärung / Privacy Policy — PerfusionCalc

**Stand / Last updated:** 02.01.2027 · **Gilt für / Applies to:** PerfusionCalc Android-App, iOS-App, Web-App ([perfusioncalc.de](https://perfusioncalc.de)) und die Offline-Windows-Distribution.

Online-Fassung / online version: **https://perfusioncalc.de/privacy.html**

---

# Deutsch

## 1. Verantwortlicher und Kontakt

Nils Röder
E-Mail: perfusioncalc@unbox.at

Angaben zum Anbieter: [Impressum](https://perfusioncalc.de/impressum.html)

Anfragen zum Datenschutz werden über diese E-Mail-Adresse beantwortet.

**Wenn Sie eine E-Mail schreiben,** werden Ihre Adresse und der Inhalt Ihrer Nachricht verarbeitet, um sie zu beantworten. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; das berechtigte Interesse liegt in der Antwort auf Ihre Anfrage. Beteiligt sind zwei Dienste in Deutschland: adminForge (Merkenicher Hauptstr. 206, 50769 Köln) leitet die Nachricht weiter, das Postfach stellt die Heinlein Hosting GmbH (mailbox.org, Schwedter Straße 8/9B, 10119 Berlin). Die Nachricht wird gelöscht, sobald sie nicht mehr gebraucht wird und keine gesetzliche Pflicht zur Aufbewahrung besteht.

**Wenn Sie einen Brief schreiben,** gilt dasselbe für Ihre Anschrift und den Inhalt des Briefs. Die Post an die Anschrift im Impressum nimmt die Antavi IT Solutions GmbH entgegen (Blankeneser Chaussee 6a, 22869 Schenefeld). Sie öffnet und scannt die Briefe, stellt sie in einem Online-Postfach bereit und bewahrt die Originale bis zur Weiterleitung auf.

**Beiträge auf GitHub** (Issues, Discussions, Pull Requests) sind öffentlich. Dafür gilt das [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).

## 2. Kurzfassung

**Über die App erhält und speichert der Entwickler keine personenbezogenen Daten.** Es gibt keine Registrierung, kein Nutzerkonto, keine Analytics, kein Tracking, keine Werbung, keine Werbe-IDs und keine Crash-Reporting-Dienste. Alle Berechnungen laufen ausschließlich auf dem Gerät, eingegebene Werte werden nie übertragen. Nur wenn Sie selbst Kontakt aufnehmen, erhält der Entwickler, was Sie ihm schreiben (Ziffer 1).

Zwei Vorgänge laufen über GitHub. Dabei verarbeitet GitHub technisch bedingt die IP-Adresse: der Abruf der Web-App (Ziffer 6) und die Update-Prüfung der Android-APK (Ziffer 5, nur mit Ihrer Einwilligung oder auf Ihr Antippen).

## 3. Eingegebene Messwerte

Alle in der App eingegebenen Werte (Größe, Gewicht, Hb/Hkt, Blutgase, Elektrolyte, Flussraten, Kardioplegie-Parameter usw.) werden **ausschließlich im Arbeitsspeicher** verarbeitet. Sie werden nicht auf ein Speichermedium geschrieben, nicht in ein Backup übernommen und nicht übertragen. Beim Schließen der App bzw. beim Neuladen der Webseite gehen sie verloren.

Ausnahme: Wenn Sie selbst über die Export-Funktion ein PDF erzeugen, enthält diese Datei die von Ihnen eingegebenen Werte. Die Datei entsteht lokal auf Ihrem Gerät an dem von Ihnen gewählten Speicherort. Ab diesem Zeitpunkt liegt sie in Ihrer Verantwortung.

## 4. Lokal gespeicherte Einstellungen

In der geräteeigenen Ablage (Android/iOS: `SharedPreferences`; Web: `localStorage`) werden ausschließlich Programmeinstellungen abgelegt:

| Gespeichert | Zweck |
|---|---|
| Sprachauswahl (DE/EN) | Oberflächensprache über Neustarts hinweg |
| Design (Hell/Dunkel/System) | Darstellung |
| del-Nido-Mischungsverhältnis | gespeicherte Einstellung für die del-Nido-Mischung |
| Zusammensetzung der Calafiore-Perfusorspritze (KCl- und MgSO₄-Volumen und -Konzentration, Eingabeeinheit) | gespeicherte Einstellung, damit die Spritze nicht bei jedem Start neu eingegeben werden muss |
| Hämatokrit des Erythrozytenkonzentrats | gespeicherte Einstellung für die pädiatrische Transfusionsberechnung |
| Gewählte Einheiten (PO₂/PCO₂, Hb, Widerstände) | Anzeige der Werte |
| Favorisierte Reiter | Reihenfolge der Reiter |
| Vermerk, dass die Kurzanleitung gezeigt wurde | damit sie nur beim ersten Start von selbst erscheint |
| Ihre Wahl zur Update-Prüfung (ein oder aus), bei der Android-APK nach einem Ja auch dessen Datum und die Fassung des Hinweistextes | damit sie erhalten bleibt und sich belegen lässt |
| Datum, bis zu dem der Update-Hinweis ruht | nach Antippen von „Später“ |
| Nur Android-APK bei eingeschalteter Prüfung: Zeitpunkt der letzten Prüfung, Nummer einer gefundenen neueren Version | damit höchstens einmal pro Woche gefragt wird und der Hinweis nach einem Neustart erhalten bleibt |

Diese Einträge enthalten keine personenbezogenen Daten und keine Kennung. Sie sind für die jeweils genutzte Funktion erforderlich (§ 25 Abs. 2 Nr. 2 TDDDG), die Einträge zur automatischen Update-Prüfung der Android-APK beruhen auf Ihrer Einwilligung (§ 25 Abs. 1 TDDDG). Kein Eintrag verlässt das Gerät. Beim Ausschalten der Update-Prüfung werden alle zugehörigen Einträge bis auf die Wahl selbst gelöscht. Sämtliche Einträge lassen sich durch Deinstallation der App bzw. durch Löschen der Websitedaten im Browser vollständig entfernen.

Die Android-App ist ausdrücklich von der Google-Cloud-Sicherung und von der Geräte-zu-Gerät-Übertragung ausgenommen (`android:allowBackup="false"`, `data_extraction_rules.xml`). Auch diese Einstellungen verlassen das Gerät also nicht.

## 5. Android-App: Berechtigungen und Update-Prüfung

**Fassung aus Google Play:** Sie verlangt keine Berechtigungen, insbesondere keine `INTERNET`-Berechtigung, und ist damit technisch außerstande, Daten zu übertragen. Updates liefert Google Play; dafür gelten die Datenschutzhinweise von Google.

**APK von GitHub, ab Version 0.4.56:** Sie verlangt als einzige Berechtigung `INTERNET` und nutzt sie nur für die Update-Prüfung:

- **Was geschieht:** Haben Sie die automatische Prüfung eingeschaltet, fragt die App einmal pro Woche bei github.com, welche Version die neueste ist. Unabhängig davon fragt sie, wenn Sie „Auf Updates prüfen“ antippen. Antwortet GitHub nicht, wiederholt sie die automatische Abfrage bei geöffneter App, bis eine Antwort kommt. Eine geschlossene App fragt nicht.
- **Welche Daten:** IP-Adresse, Zeitpunkt, abgerufene Adresse und der Name „PerfusionCalc“. Nicht übertragen werden die installierte Version, Gerätemodell, Kennungen und eingegebene Werte. Verglichen wird auf dem Gerät.
- **Empfänger:** GitHub (Anschriften unter Ziffer 8). Der Entwickler erhält diese Daten nicht.
- **Zweck:** auf neue Versionen hinzuweisen, damit niemand unbemerkt mit einer fehlerhaften oder veralteten Fassung lernt.
- **Rechtsgrundlage der automatischen Prüfung:** Ihre Einwilligung (Art. 6 Abs. 1 lit. a DSGVO, § 25 Abs. 1 TDDDG). Die App fragt danach beim ersten Start, nach einem Update von einer älteren Version oberhalb der Reiter. Keine Antwort ist vorausgewählt; solange Sie nichts wählen, geht keine automatische Abfrage an GitHub. Die Einwilligung ist freiwillig, die App ist auch ohne sie voll nutzbar.
- **Widerruf:** jederzeit im Menü mit dem Schalter „Automatisch“. Was bis dahin geschah, bleibt rechtmäßig.
- **Rechtsgrundlage der Prüfung von Hand:** Art. 6 Abs. 1 lit. f DSGVO. Sie fordern die Auskunft selbst an, darin liegt das berechtigte Interesse.
- **Herunterladen:** Die App lädt nichts selbst. Tippen Sie auf „Herunterladen“, öffnet sich der Browser mit der Datei bei GitHub. Auch dabei erhält GitHub Ihre IP-Adresse. Für die Seiten von GitHub gilt zusätzlich das [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).

Die Berechtigungen lassen sich im Manifest der veröffentlichten Dateien nachprüfen.

## 6. Web-App (perfusioncalc.de)

Die Web-App wird als statische Seite über GitHub Pages ausgeliefert (GitHub, Inc., 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA). Beim Abruf verarbeitet GitHub als Hosting-Dienstleister technisch notwendige Verbindungsdaten — insbesondere IP-Adresse, Zeitpunkt, angeforderte Ressource und User-Agent — in Server-Logfiles. Ohne diese Daten lässt sich keine Webseite ausliefern; der Entwickler hat auf die Logfiles keinen Zugriff. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; das berechtigte Interesse liegt darin, die Lern-App bereitzustellen und sicher zu betreiben. Einzelheiten: [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement) und [GitHub Pages Data Collection](https://docs.github.com/pages/getting-started-with-github-pages/about-github-pages#data-collection).

Die Anwendung selbst lädt **keine** externen Ressourcen: keine CDNs, keine Schriftarten von Drittanbietern, keine Analyse-Skripte, keine Cookies. Die verwendete Schriftart (Roboto, Apache-2.0) ist seit Version 0.4.3 im Programm enthalten und wird nicht von einem Google-Server nachgeladen. Ein Service Worker legt die Programmdateien im Browser-Cache ab, damit die Anwendung offline funktioniert; dafür ist er erforderlich (§ 25 Abs. 2 Nr. 2 TDDDG). Eingabedaten werden dabei nicht gespeichert.

**Update-Hinweis:** Beim Start und bei länger geöffneter App einmal pro Woche ruft die Web-App die Datei `version.json` von perfusioncalc.de ab, um auf eine neue Version hinzuweisen. Dabei fallen dieselben Verbindungsdaten an wie beim Abruf der Seite selbst. Der Hinweis ist im Menü abschaltbar.

## 7. Offline-Windows-Distribution

Das Windows-Bundle enthält die Web-App und einen lokalen Webserver (Caddy), der ausschließlich an `localhost` gebunden ist. Es besteht keine Verbindung nach außen. Statt einer Update-Prüfung weist das Paket nach sechs Monaten auf sein Alter hin; dafür vergleicht es nur das Datum des Rechners mit dem eigenen. Links öffnen sich erst, wenn Sie sie anklicken.

## 8. Empfänger, Drittland, automatisierte Entscheidungen

Aus App und Website gehen Daten nur an GitHub, und zwar in den unter Ziffer 5 und 6 beschriebenen Fällen (zu E-Mails und Briefen siehe Ziffer 1):

- GitHub, Inc., 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA
- GitHub B.V., Prins Bernhardplein 200, 1097 JB Amsterdam, Niederlande

GitHub verarbeitet Daten auch in den USA. Nach eigenen Angaben ist GitHub unter dem EU-US Data Privacy Framework zertifiziert (Angemessenheitsbeschluss der EU-Kommission vom 10.07.2023, Art. 45 DSGVO) und verwendet für Länder ohne Angemessenheitsbeschluss Standardvertragsklauseln. Einzelheiten: [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).

Es erfolgt keine automatisierte Entscheidungsfindung und kein Profiling.

## 9. Speicherdauer

Über die App werden beim Entwickler keine personenbezogenen Daten gespeichert; für E-Mails und Briefe gilt Ziffer 1. Wie lange GitHub Verbindungsdaten aufbewahrt, richtet sich nach dem GitHub Privacy Statement, das dafür keine feste Frist nennt. Lokale Einstellungen verbleiben bis zur Deinstallation bzw. bis zum Löschen der Websitedaten auf Ihrem Gerät.

## 10. Ihre Rechte

Ihnen stehen die Rechte nach Art. 15–21 DSGVO zu (Auskunft, Berichtigung, Löschung, Einschränkung, Datenübertragbarkeit, Widerspruch) sowie das Beschwerderecht bei einer Aufsichtsbehörde nach Art. 77 DSGVO. Eine Einwilligung in die automatische Update-Prüfung können Sie jederzeit im Menü widerrufen (Art. 7 Abs. 3 DSGVO). Wer nur die App nutzt, über den liegen beim Entwickler keine Daten vor; eine Auskunft fällt dann entsprechend aus. Für die Verbindungsdaten bei GitHub ist GitHub der richtige Ansprechpartner.

> **Widerspruchsrecht (Art. 21 DSGVO):** Soweit eine Verarbeitung auf Art. 6 Abs. 1 lit. f DSGVO beruht (Abruf der Website, Prüfung von Hand, E-Mails, Briefe), können Sie ihr jederzeit aus Gründen widersprechen, die sich aus Ihrer besonderen Situation ergeben. Eine E-Mail an perfusioncalc@unbox.at genügt.

## 11. Kinder

Die Anwendung richtet sich an Erwachsene, die Kardiotechnik lernen oder lehren. Sie ist nicht für Kinder bestimmt und erhebt keine Daten von Kindern.

## 12. Zweckbestimmung und MDR

PerfusionCalc ist ausschließlich für Aus-, Fort- und Weiterbildung bestimmt. Diese Zweckbestimmung legt der Hersteller fest: Die Anwendung hat **keine medizinische Zweckbestimmung**, sie trägt keine CE-Kennzeichnung und hat kein Konformitätsbewertungsverfahren nach der Verordnung (EU) 2017/745 (MDR) durchlaufen. Sie darf nicht an Patienten angewendet werden: nicht zum Berechnen, Gegenrechnen, Überwachen oder Dokumentieren und nicht als Grundlage für Diagnose oder Therapieentscheidungen.

## 13. Änderungen

Änderungen dieser Erklärung werden unter der oben genannten URL veröffentlicht. Maßgeblich ist die dort abrufbare Fassung mit dem jeweils aktuellen Datum.

---

# English

## 1. Controller and contact

Nils Röder
E-mail: perfusioncalc@unbox.at

About the provider: [Legal notice (Impressum)](https://perfusioncalc.de/impressum.html)

Data protection enquiries are answered at this e-mail address.

**If you write an e-mail,** your address and the content of your message are processed in order to answer it. The legal basis is Art. 6(1)(f) GDPR; the legitimate interest lies in replying to your enquiry. Two services in Germany take part: adminForge (Merkenicher Hauptstr. 206, 50769 Cologne) forwards the message, and Heinlein Hosting GmbH (mailbox.org, Schwedter Straße 8/9B, 10119 Berlin) provides the mailbox. The message is deleted as soon as it is no longer needed and no law requires it to be kept.

**If you write a letter,** the same applies to your address and the content of the letter. Mail to the address in the legal notice is received by Antavi IT Solutions GmbH (Blankeneser Chaussee 6a, 22869 Schenefeld, Germany). It opens and scans the letters, makes them available in an online mailbox and keeps the originals until it forwards them.

**Contributions on GitHub** (issues, discussions, pull requests) are public. The [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement) applies to them.

## 2. Summary

**Through the app the developer receives and stores no personal data.** There is no sign-up, no user account, no analytics, no tracking, no advertising, no advertising identifiers and no crash-reporting service. All calculations run entirely on the device, and entered values are never transmitted. Only if you get in touch yourself does the developer receive what you write (section 1).

Two things go through GitHub, which for technical reasons processes the IP address: loading the web app (section 6) and the update check of the Android APK (section 5, only with your consent or when you tap it).

## 3. Measurement values you enter

Every value entered into the app (height, weight, Hb/Hct, blood gases, electrolytes, flow rates, cardioplegia parameters and so on) is held **in memory only**. It is never written to storage, never included in a backup and never transmitted. Closing the app or reloading the web page discards it.

One exception: if you use the export function to produce a PDF, that file contains the values you entered. It is created locally, at a location you choose. From that point the file is your responsibility.

## 4. Settings stored locally

Only application settings are written to device storage (Android/iOS: `SharedPreferences`; web: `localStorage`):

| Stored | Purpose |
|---|---|
| Language (DE/EN) | interface language across restarts |
| Theme (light/dark/system) | appearance |
| del Nido mixing ratio | saved setting for the del Nido mixture |
| Calafiore Perfusor syringe composition (KCl and MgSO₄ volume and concentration, entry unit) | saved setting, so the syringe does not have to be re-entered on every start |
| Hematocrit of the RBC concentrate | saved setting for the pediatric transfusion calculation |
| Selected units (PO₂/PCO₂, Hb, resistances) | how values are displayed |
| Favourite tabs | order of the tabs |
| Note that the short guide has been shown | so it opens by itself on the first start only |
| Your choice about the update check (on or off); in the Android APK after a yes also its date and the version of the notice | so it is kept and can be shown |
| Date until which the update hint stays quiet | after tapping "Later" |
| Android APK only, with the check turned on: time of the last check, number of a newer version found | so it asks once a week at most and the hint survives a restart |

None of these contain personal data or an identifier. They are necessary for the function being used (section 25(2) no. 2 of the German TDDDG); those of the automatic update check of the Android APK rest on your consent (section 25(1) TDDDG). No entry leaves the device. Turning the update check off deletes all of its entries except the choice itself. All entries are removed completely by uninstalling the app or clearing site data in the browser.

The Android app is explicitly excluded from Google cloud backup and from device-to-device transfer (`android:allowBackup="false"`, `data_extraction_rules.xml`), so these settings do not leave the device either.

## 5. Android app: permissions and update check

**Version from Google Play:** it requests no permissions, in particular no `INTERNET` permission, which makes data transmission technically impossible. Google Play delivers the updates; Google's privacy information applies to that.

**APK from GitHub, from version 0.4.56:** it requests `INTERNET` as its only permission and uses it for the update check alone:

- **What happens:** if you have turned on the automatic check, the app asks github.com once a week which version is the latest. Independently of that it asks when you tap "Check for updates". If GitHub does not answer, it repeats the automatic request while it is open, until an answer arrives. A closed app asks nobody.
- **Which data:** IP address, time, requested address and the name "PerfusionCalc". Not transmitted: the installed version, device model, identifiers and entered values. The comparison happens on the device.
- **Recipient:** GitHub (addresses in section 8). The developer does not receive these data.
- **Purpose:** pointing out new versions, so that nobody learns with a faulty or outdated one without noticing.
- **Legal basis of the automatic check:** your consent (Art. 6(1)(a) GDPR, section 25(1) TDDDG). The app asks for it on the first start, or above the tabs after an update from an older version. Neither answer is preselected; as long as you choose nothing, no automatic request goes to GitHub. Consent is voluntary, the app is fully usable without it.
- **Withdrawal:** at any time in the menu with the switch "Automatic". What happened until then remains lawful.
- **Legal basis of the check by hand:** Art. 6(1)(f) GDPR. You ask for the information yourself, which is the legitimate interest.
- **Download:** the app downloads nothing itself. Tapping "Download" opens the browser with the file on GitHub. GitHub receives your IP address then as well. On GitHub's pages the [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement) applies in addition.

The permissions can be verified in the manifest of the published files.

## 6. Web app (perfusioncalc.de)

The web app is served as a static site via GitHub Pages (GitHub, Inc., 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA). As hosting provider, GitHub processes technically necessary connection data in server log files — IP address, timestamp, requested resource and user agent. No web page can be delivered without them; the developer has no access to these log files. The legal basis is Art. 6(1)(f) GDPR; the legitimate interest lies in providing the learning app and running it securely. Details: [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement) and [GitHub Pages Data Collection](https://docs.github.com/pages/getting-started-with-github-pages/about-github-pages#data-collection).

The application itself loads **no** external resources: no CDNs, no third-party fonts, no analytics scripts, no cookies. The typeface used (Roboto, Apache-2.0) has been bundled with the program since version 0.4.3 and is not fetched from a Google server. A service worker caches the program files in the browser so the app works offline; it is necessary for that (section 25(2) no. 2 TDDDG). No entered data is cached.

**Update hint:** at start-up, and once a week while it stays open, the web app fetches the file `version.json` from perfusioncalc.de in order to point out a new version. This involves the same connection data as loading the page itself. The hint can be turned off in the menu.

## 7. Offline Windows distribution

The Windows bundle contains the web app and a local web server (Caddy) bound to `localhost` only. No outbound connection is made. Instead of checking for updates, the package points out its age after six months; for that it only compares the date of the computer with its own. Links open only when you click them.

## 8. Recipients, third countries, automated decisions

App and website send data to GitHub only, in the cases described in sections 5 and 6 (for e-mails and letters see section 1):

- GitHub, Inc., 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA
- GitHub B.V., Prins Bernhardplein 200, 1097 JB Amsterdam, The Netherlands

GitHub also processes data in the USA. According to its own statement GitHub is certified under the EU-U.S. Data Privacy Framework (adequacy decision of the European Commission of 10 July 2023, Art. 45 GDPR) and uses standard contractual clauses for countries without an adequacy decision. Details: [GitHub Privacy Statement](https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).

There is no automated decision-making and no profiling.

## 9. Retention

Through the app no personal data are stored at the developer; for e-mails and letters see section 1. How long GitHub keeps connection data follows from the GitHub Privacy Statement, which gives no fixed period. Local settings remain on your device until you uninstall the app or clear site data.

## 10. Your rights

You have the rights set out in Art. 15–21 GDPR (access, rectification, erasure, restriction, portability, objection) and the right to lodge a complaint with a supervisory authority under Art. 77 GDPR. You can withdraw consent to the automatic update check at any time in the menu (Art. 7(3) GDPR). The developer holds no data about anybody who only uses the app, and a request for access is answered accordingly. For the connection data at GitHub, GitHub is the right contact.

> **Right to object (Art. 21 GDPR):** where processing rests on Art. 6(1)(f) GDPR (loading the website, the check by hand, e-mails, letters), you can object to it at any time on grounds relating to your particular situation. An e-mail to perfusioncalc@unbox.at is enough.

## 11. Children

The application is aimed at adults learning or teaching perfusion. It is not directed at children and collects no data from children.

## 12. Intended purpose and the MDR

PerfusionCalc is intended exclusively for education and training. That intended purpose is the manufacturer's own: the application has **no medical purpose**, carries no CE marking and has not been through a conformity assessment under Regulation (EU) 2017/745 (MDR). It must not be used on patients: not for calculating, cross-checking, monitoring or documenting, and not as a basis for diagnosis or treatment decisions.

## 13. Changes

Changes to this policy are published at the URL above. The version available there, bearing the current date, is the authoritative one.
