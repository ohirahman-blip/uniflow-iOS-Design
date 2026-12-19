# Prüfbericht zur Designüberarbeitung

| Prüfung | Ergebnis |
|---|---|
| Xcode-Debug-Build, generisches iOS-Simulator-Ziel | **BUILD SUCCEEDED** |
| Architekturen | arm64 und x86_64 |
| Swift-Dateien | 35 |
| Originalschrift im App-Bundle | Dateihash stimmt mit der eingebundenen Repository-Datei überein |
| Registrierung der Schrift | `UIAppFonts = [Aeonik-Pro-Medium.ttf]` in der gebauten Info.plist geprüft |
| Kalender-, Lern-, Migrations- und Datenlogik in Core | Bytegleich zur zuvor mit 30 bestandenen Logiktests geprüften Version |
| Interaktiver Simulator-/Screenshot-Test | Nicht durchgeführt |
| Produktiver Login / Schreibvorgänge | Nicht durchgeführt |

Der Build wurde mit dem installierten Xcode und iPhoneSimulator27.0-SDK erzeugt. Wie bei der ersten Version benötigte der Compiler-Makroprozess in dieser eingeschränkten Arbeitsumgebung die Kommandozeilenoption `-Xfrontend -disable-sandbox`. Diese Option ist nicht im ausgelieferten Xcode-Projekt gespeichert. Die darüberliegende Ausführungsumgebung wurde nicht verändert. CoreSimulator-Dienstmeldungen verhinderten den generischen Build nicht.

Die bestehende Logiktest-Ausgabe und der ausführbare Testcode liegen weiterhin unter Tests. Für die optische Überarbeitung wurden keine zusätzlichen Tests angelegt, die nur einzelne SwiftUI-Konstanten nachprüfen würden. Die übertragenen Designwerte, Quellen und noch nicht verifizierten Unterschiede sind in DESIGNWERTE.md dokumentiert.
