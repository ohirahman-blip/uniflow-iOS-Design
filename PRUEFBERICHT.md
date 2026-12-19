# Prüfstand vom 19. Dezember 2026

## Durchgeführt

| Prüfung | Ergebnis |
|---|---|
| GitHub | Webreferenz b643501 und iOS-Ausgangsstand 06b765c bestätigt. Änderungen im separaten iOS-Branch. |
| Xcode 27.0, Build 27A266a | Debug für generisches iOS-Gerät erfolgreich, Deployment Target 17, Scheme UniFlow, zwei parallele Build-Aufgaben. Ohne Signierung, Indexierung und Vorschauen. |
| Swift-Kern mit lokalem JavaScriptCore-Paket | 45 von 45 Prüfungen erfolgreich. [Einzelergebnisse](Tests/ERGEBNIS.txt) und [Testfälle](Tests/main.swift). |
| App-Inhalt | Aeonik, Lucide-Pfade, Regelpaket, Privacy-Manifest und beide Audiodateien liegen im gebauten App-Paket vor und stimmen auf Byte-Ebene mit den Projektressourcen überein. |
| Inventar | Die Swift-Zielsymbole der 54 erfassten React-Komponenten sind im Projekt vorhanden. Der statische Abgleich erfasst auch bedingte Zweige. |

Die Tests prüfen unter anderem Datumswechsel, Terminserien, einmalige und zukünftige Änderungen, Rücknahme, Überschneidungen und alternative Gruppen. Weitere Fälle betreffen Lernplanung, Zeitfenster, Punktedopplungen, Streak-Multiplikator, Ereignisgruppen, KI-Import mit lokalen Beispieldaten und die Erhaltung unbekannter Felder. Sie führen keine Bedienabläufe in der App aus.

## Bekannte Unterschiede und ausstehende Prüfungen

- **Darstellung.** Auf Wunsch wurden keine Screenshots, visuellen Vergleiche oder Simulatorläufe durchgeführt. Exakte Position, Umbruch, Farbwirkung, Bildausschnitt, Tastaturabstände und Aussehen auf einzelnen Bildschirmgrößen sind offen.
- **Navigation und Formulare.** NavigationStack, das eigene Panel über fullScreenCover und die gemeinsame Editorstruktur ersetzen DOM-Overlays. Fokuswechsel, Tastatur, Schließen aus verschachtelten Fenstern und Zurückgesten können sich unterscheiden. Foto- und Dateiauswahl verwenden die Systemansichten.
- **Kalender.** SwiftUI wechselt die sichtbaren Tage bei einer Wischgeste. Die durchlaufende Zwei-Tage-Schiene des Webclients und die exakten Zwischenbilder beim Ziehen sind nicht vollständig übertragen. Scrollposition, automatisches Zentrieren und die Interaktion langer oder überlappender Termine sind auf dem Gerät offen.
- **Lernen und Dashboard.** Die native Ansicht fasst Lernpakete für ihre Listen anders zusammen. Diagramme, der Übergang in ein Modul, die laufende Vorlesung und die Zuordnung aller Sonderfälle bei Aufgaben brauchen noch einen Abgleich mit realen Daten. Animationsunterbrechungen, Ton und das Zusammenspiel mit gleichzeitig offenen Dialogen wurden nicht praktisch geprüft.
- **CSS und Bewegung.** Die Tabellen dokumentieren Fundstellen und ausgewählte native Entsprechungen. Eine vollständige Auflösung aller Selektoren, Hover-, Fokus- und Fehlerzustände sowie aller Animationskombinationen ist offen. Die Detailgleichheit ist nicht bestätigt.
- **Konten und Daten.** Kein Live-Login, kein Supabase-Schreibtest, keine Migration und kein Deployment. Das Verhalten bei OTP, Synchronisierungskonflikten, Freundesanfragen, Berechtigungen, KI-Funktionen und Mitteilungen ist nicht im laufenden System geprüft. Lokale Erinnerungen sind keine serverseitigen Push-Mitteilungen.
- **Gerät und Veröffentlichung.** Kein signierter Build, keine Installation auf dem iPhone und keine App-Store-Abnahme. Die Befehle zum Wiederholen der lokalen Prüfungen stehen in der [README](README.md).
