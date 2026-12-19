# UniFlow für iPhone und iPad

Dieses Repository enthält die SwiftUI-App für iOS 17 oder neuer. Referenz ist [UniFlow Web](https://github.com/ohirahman-blip/uniflow/tree/b6435019209099519c04158156d36a2bb19a367f). Der Stand ist in Arbeit. Bekannte Unterschiede und die ausgeführten Tests stehen im [Prüfbericht](PRUEFBERICHT.md).

## Start in Xcode

1. Den Branch `codex/swiftui-webabgleich` auschecken oder das GitHub-Archiv entpacken. Das enthaltene **UniFlow.xcodeproj** öffnen und das Scheme **UniFlow** auswählen.
2. Für das iPhone unter **Signing & Capabilities** das eigene Team und bei Bedarf eine freie Bundle-ID auswählen. Das verbundene iPhone als Ziel wählen und mit **⌘R** starten. Auf einem Mac mit 8 GB RAM können Simulator und Vorschauen dabei geschlossen bleiben.
3. Über **Erst einmal lokal starten** lassen sich Studium und Semester ohne Server einrichten. Nach der Einrichtung startet die App beim ersten Mal unter **Lernen**. Später merkt sie sich die zuletzt gewählte Seite pro Konto.
4. Zum Verbinden unter **Supabase einrichten** die Projekt-URL und den öffentlichen Publishable- oder anon-Key der Webapp eintragen. Im Webprojekt heißen die Werte `VITE_SUPABASE_URL` und `VITE_SUPABASE_PUBLISHABLE_KEY`. Anschließend mit der bisherigen E-Mail und dem zugeschickten Code anmelden. Private Server- und KI-Schlüssel gehören niemals in die App.

Schrift, Lucide-Pfade, Töne und das lokal ausgeführte Regelpaket sind im Target enthalten. Für die App werden weder Node noch externe Swift-Pakete benötigt. Die Oberfläche wird von SwiftUI gezeichnet. JavaScriptCore führt ausgewählte Regeln aus dem Webprojekt aus. Details stehen in der [Zuordnung](ANALYSE.md).

## Daten und erster Live-Test

Die Webapp speichert ihre Studiendaten in `private_workspaces.payload`. Die iOS-App nutzt genau dieses Format. Unbekannte JSON-Felder werden beim Bearbeiten mitgeführt. Die Sitzung liegt im Schlüsselbund; lokale Arbeitskopien sind nach Supabase-Projekt und Benutzer getrennt.

Vor dem ersten Live-Test ein JSON-Backup in deiner Webapp exportieren. Beim ersten Test nicht gleichzeitig Änderungen in Webapp und iOS-App vornehmen. Die iOS-App prüft beim Schreiben `updated_at` atomar und hält bei einem Konflikt an. Der unveränderte Webclient schreibt laut Repository jedoch weiterhin vollständige Workspaces ohne diese Prüfung; spätere parallele Web-Schreibvorgänge können daher weiterhin eine neuere Version ersetzen. Die iOS-Sicherung allein löst dieses Problem nicht auf beiden Seiten.

Bei einem Konflikt unter **Einstellungen → Deine Daten** zuerst die lokale Kopie exportieren und danach die Cloud-Version laden. Ein Import ersetzt nach ausdrücklicher Bestätigung den gesamten Workspace. Es gibt keine automatische Zusammenführung zweier Versionen.

Lokal angelegte Daten werden bei einer späteren Anmeldung nicht automatisch hochgeladen. Dafür lokal exportieren, anmelden und die Datei bei Bedarf ausdrücklich importieren.

## Lokal prüfen

Im Projektordner mit ausgewähltem Xcode ausführen. Die Befehle verwenden keinen Simulator und keine Signierung.

```sh
xcodebuild -project UniFlow.xcodeproj -scheme UniFlow -configuration Debug \
  -destination 'generic/platform=iOS' -jobs 2 CODE_SIGNING_ALLOWED=NO \
  COMPILER_INDEX_STORE_ENABLE=NO ENABLE_PREVIEWS=NO DEBUG_INFORMATION_FORMAT=dwarf build
zsh Tests/run.sh
```

Liegt Xcode auf einer externen SSD, in Xcode unter **Settings → Locations → Command Line Tools** die installierte Version auswählen. Die Projektdatei enthält keinen fest eingetragenen SSD-Pfad.

- [Komponenten und fachliche Zuordnung](ANALYSE.md)
- [Designwerte, Dialoge und Bewegungen](DESIGNWERTE.md)
- [Technische Prüfungen und offene Punkte](PRUEFBERICHT.md)
