# Quellenbasierte Designüberarbeitung

Dieses Paket enthält die überarbeitete native Oberfläche. Öffne das enthaltene `UniFlow.xcodeproj`. Die erste Version enthielt 34 Swift-Dateien; diese Version enthält 35, darunter die gemeinsamen Designwerte in `Views/WebDesign.swift`. Die eingebundene Originalschrift benötigt keine manuelle Installation.

Farben, Maße, Abstände und Hauptansichten wurden anhand des bestehenden CSS und React-Aufbaus angepasst. Die konkrete Zuordnung und verbleibende Unterschiede stehen in **DESIGNWERTE.md**. Ein pixelgenauer 1:1-Vergleich wurde noch nicht durchgeführt. Der Simulator-Build wurde erneut erfolgreich erstellt; produktive Supabase-Daten wurden dafür nicht verändert.

Für ein eigenes neues Projekt die Datei `Resources/Info.plist` nicht als normale Ressource kopieren. Stattdessen die übrigen Swift-Dateien, das Privacy-Manifest und die Schrift übernehmen und `Aeonik-Pro-Medium.ttf` in deiner eigenen Info.plist unter „Fonts provided by application“ eintragen. Im beigelegten Projekt ist dies bereits erledigt.

Die ursprüngliche Start- und Datenanleitung folgt; ihre Hinweise zum ersten Live-Test gelten weiterhin.

---

# UniFlow für iOS

Native SwiftUI-Umsetzung auf Grundlage von https://github.com/ohirahman-blip/uniflow.
Analysierter und zuletzt erneut bestätigter main-Commit: `b6435019209099519c04158156d36a2bb19a367f`.
Erstellt am 14.12.2026. Mindestversion: iOS / iPadOS 17.0.

## Am einfachsten starten

1. ZIP entpacken und **UniFlow.xcodeproj** öffnen.
2. Oben das Scheme **UniFlow** und ein iPhone als Simulator auswählen. Falls keiner installiert ist, den iOS-Simulator in den Xcode-Einstellungen nachinstallieren.
3. Mit **⌘R** starten. Mit **„Erst einmal lokal starten“** kannst du die App ohne Serverkonfiguration einrichten und ausprobieren.
4. Für deine bestehenden Daten auf der Anmeldeseite **„Supabase einrichten“** öffnen. Dieselbe Projekt-URL und denselben öffentlichen Publishable-/anon-Key wie in der Webapp eintragen. Du findest sie dort als `VITE_SUPABASE_URL` und `VITE_SUPABASE_PUBLISHABLE_KEY`, zum Beispiel in der bestehenden Vercel-Konfiguration.
5. Mit derselben E-Mail wie in der Webapp anmelden und den zugesandten Code eingeben. Die App lädt deinen vorhandenen privaten Workspace.

Es sind keine externen Swift-Pakete nötig. Die App verwendet Apples Frameworks und die bestehenden Supabase-REST-, Auth-, RPC- und Edge-Function-Endpunkte direkt. Die Server-Funktionen und Datenbanktabellen bleiben dieselben.

Du kannst die beiden öffentlichen Konfigurationswerte alternativ in `UniFlow/Services/SupabaseClient.swift` unter `UniFlowConfiguration` eintragen. Es sind absichtlich keine Zugangsdaten vorgegeben. Ein `service_role`-Key, `sb_secret_`-Key oder Anbieter-API-Key gehört nicht in eine iOS-App.

## Swift-Dateien in ein eigenes Xcode-Projekt kopieren

1. Ein neues **iOS → App**-Projekt mit **SwiftUI**, **Swift** und **Storage: None** erstellen.
2. Die automatisch erzeugten Dateien `ContentView.swift` und die automatisch erzeugte `…App.swift` aus dem Target entfernen.
3. Den gesamten Ordner **UniFlow** aus diesem Paket hineinziehen, „Copy items if needed“ aktivieren und dein App-Target auswählen. Core, Services und Views vollständig übernehmen, nicht nur einzelne Seiten.
4. Deployment Target auf mindestens **iOS 17.0** setzen.
5. Sicherstellen, dass genau **eine** mit `@main` markierte App-Klasse vorhanden ist: `UniFlowApp`.
6. Die Datei `Resources/PrivacyInfo.xcprivacy` zum App-Target hinzufügen, sofern dies beim Kopieren nicht automatisch geschehen ist.

Die Dateien unter **Tests** gehören nicht in das iOS-App-Target. `Tests/main.swift` ist ein separates ausführbares Logiktestprogramm.

## Auf dem eigenen iPhone testen

Unter **Signing & Capabilities** dein eigenes Team und gegebenenfalls eine eigene eindeutige Bundle-ID auswählen. Das beigelegte Projekt hat absichtlich kein fest eingetragenes Entwicklerteam. Danach dein verbundenes iPhone als Ziel wählen. Gerätesignierung und Developer Mode richtet Xcode für deinen Account ein. Der Simulator-Build benötigt keine Signierung.

## Enthaltene Bereiche

- Dashboard mit LP-Fortschritt, Durchschnitt, Streak, Tagesplan, offenen Aufgaben, Lernplan und Empfehlungen.
- Kalender mit Tag, zwei Tagen und Woche, Monats-Datumsauswahl, Modulfilter, Alternativen und Ausfällen.
- Veranstaltungen bearbeiten, einmalig oder zukünftig verschieben, ausfallen lassen, aussetzen und zwischen vorhandenen Alternativgruppen wechseln.
- Module, Titelbilder, Status, Noten, Farben, Semesterzuordnung und eigenes LP-Ziel.
- Besuch und Verständnis getrennt erfassen; Inhalte benennen; Lernfortschritt und Punkte.
- Lernzeit eintragen, bearbeiten und löschen; Fokus-Timer mit Pause, Fortsetzen und Speicherung.
- Automatischer Lernplan mit Prüfungsfristen, freien Zeitfenstern, Lerntagen, Schwierigkeitsgraden, Stoffauswahl und Wiederholung; eigene Lernblöcke.
- Prüfungen, Hausaufgaben, Alternativtermine, Gewichtung, Notizen und Erledigt-Status.
- Aufgaben, Ziele, Modulzuordnung und Zielsortierung.
- Freunde, Anfragen, Umbenennen, Entfernen, Sichtbarkeit, Pausieren und Tagesplan.
- Profil, Studium, Semester, Darstellung, Sound, lokale Mitteilungen, Datenexport und -import.
- Studienkatalog und – für vorhandene Admin-Konten – Kontoverwaltung, Premium-Schalter und Katalogbearbeitung.
- KI-Schnelleingabe mit Text/Bild und überprüfbarer Vorschau über die vorhandene Supabase-Funktion; optionale KI-Empfehlungen.

## Daten und erster Live-Test

Die Webapp speichert ihre Studiendaten in `private_workspaces.payload`. Die iOS-App nutzt genau dieses Format. Unbekannte JSON-Felder werden beim Bearbeiten mitgeführt. Die Sitzung liegt im Schlüsselbund; lokale Arbeitskopien sind nach Supabase-Projekt und Benutzer getrennt.

Vor dem ersten Live-Test ein JSON-Backup in deiner Webapp exportieren. Beim ersten Test nicht gleichzeitig Änderungen in Webapp und iOS-App vornehmen. Die iOS-App prüft beim Schreiben `updated_at` atomar und hält bei einem Konflikt an. Der unveränderte Webclient schreibt laut Repository jedoch weiterhin vollständige Workspaces ohne diese Prüfung; spätere parallele Web-Schreibvorgänge können daher weiterhin eine neuere Version ersetzen. Die iOS-Sicherung allein löst dieses Problem nicht auf beiden Seiten.

Bei einem Konflikt unter **Einstellungen → Deine Daten** zuerst die lokale Kopie exportieren und danach die Cloud-Version laden. Ein Import ersetzt nach ausdrücklicher Bestätigung den gesamten Workspace. Es gibt keine automatische Zusammenführung zweier Versionen.

Lokal angelegte Daten werden bei einer späteren Anmeldung nicht automatisch hochgeladen. Dafür lokal exportieren, anmelden und die Datei bei Bedarf ausdrücklich importieren.

## Was noch separat getestet bzw. fertiggestellt werden muss

Der Simulator-Build und die Logiktests sind geprüft. **Es wurde kein Login mit deinem Konto ausgeführt und kein Live-Workspace verändert.** E-Mail-Zustellung, Datenbankberechtigungen, Freundschafts-RPCs, Premium-Status und KI-Funktionen müssen mit deiner tatsächlichen Serverkonfiguration praktisch getestet werden. Fehlende bereits vorhandene Migrationen oder nicht bereitgestellte Edge Functions werden durch dieses Paket nicht automatisch eingerichtet.

Die Ansichten sind nativ neu aufgebaut. Web-spezifische Drag-and-drop-Gesten, Pixel-/Belohnungsanimationen und der SVG-Score-Verlauf sind nicht identisch übernommen; die zugrunde liegenden Punkte und Lernaktivitäten werden weiterverwendet. Der Kalender lässt Termine über die Detailansicht verschieben. Die Monatsansicht ist eine native Datumsauswahl. Ein WidgetKit-Target und die ISIS-Browser-Erweiterung gehören nicht zu diesem iOS-App-Target. Der Login verwendet den bestehenden E-Mail-Code; ein nativer Apple-Login ist nicht implementiert.

iOS-Mitteilungen sind lokale Erinnerungen für die nächsten 14 Tage, die beim Öffnen und bei Änderungen erneuert werden. Sie ersetzen keine serverseitige APNs-Infrastruktur. KI-Empfehlungen werden auf Wunsch angefordert; der bestehende serverseitige Cache und dessen Sperrfristen bleiben maßgeblich. Die Chatbot/MCP-Seite zeigt wie die Webapp den vorbereiteten Stand; sie schaltet keine Verbindung frei.

Für eine App-Store-Abgabe fehlen noch dein finales App-Icon, Screenshots, deine Datenschutzangaben/Support-URLs, die Prüfung der tatsächlich betriebenen Datenerhebung sowie Gerätesignierung und Veröffentlichung. Das enthaltene Privacy-Manifest dokumentiert die vorgesehenen Datenarten und den verwendeten UserDefaults-Grund; es ersetzt keine Prüfung deiner Veröffentlichung.

## Prüfungen selbst ausführen

Mit installiertem Xcode:

```sh
xcodebuild -project UniFlow.xcodeproj -scheme UniFlow \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/UniFlowDerivedData CODE_SIGNING_ALLOWED=NO build

./Tests/run.sh
```

Falls Xcode auf einer externen SSD liegt und die Kommandozeilen-Werkzeuge aktuell auf „CommandLineTools“ zeigen, in **Xcode → Settings → Locations → Command Line Tools** die installierte Xcode-Version auswählen. Alternativ `DEVELOPER_DIR` nur für den jeweiligen Befehl auf den tatsächlichen `Xcode.app/Contents/Developer`-Pfad setzen.

Details zu Quellen und Funktionszuordnung: **ANALYSE.md**. Prüfergebnis: **PRUEFBERICHT.md**.
