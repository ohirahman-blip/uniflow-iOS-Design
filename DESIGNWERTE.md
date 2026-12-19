# Designwerte und Interaktionen

[Kaskade.json](Abgleich/Kaskade.json) enthält die Reihenfolge der 30 statisch importierten Stylesheets und die erfassten Keyframes. Die sechs Dateien `Regeln-*.json` enthalten 5.224 Regeln in Quellreihenfolge mit Selektor, Quelle, Gültigkeitsbereich und Deklarationen. Die letzten drei Dateien sind december-ui.css, settings-learning-refinements.css und interaction-refinements.css. Spätere Deklarationen entscheiden bei gleicher Priorität und Spezifität. Bedingungen, Vererbung und wichtige Deklarationen bleiben zu beachten. Die Aufstellung ist eine statische Auswertung. Vollständig berechnete Browserstile für jede Zustandskombination liegen nicht vor.

## Native Werte

| Bereich | Dunkel | Hell | Swift-Ziel |
|---|---|---|---|
| Seite | #0c0c0c | #ffffff | UFTheme.page |
| Fläche | #161616 | #f2f2f2 | surface |
| Erhöhte Fläche | #1b1b1b | #eaeaea | strong |
| Eingabe | #222222 | #e7e7e7 | control |
| Hervorhebung | #2c2c2c | #dfdfdf | hover |
| Text | #f2f2f2 | #353535 | text |
| Nebentext | #a5a5a5 | #595959 | muted |
| Linie | #ffffff0d | #2021260d | line |
| Auswahl | #595959 | #cccccc | selected |

| Webquelle | Umsetzung in SwiftUI |
|---|---|
| calm-interface, ui-controls | Radien 12, 14, 16, 22 und 28 pt. Auslöser mindestens 42 pt hoch. Schalter 42 × 24 pt, Mehrfachauswahl 18 × 18 pt. |
| module-directory, module-cover, december-ui | Modulkarten 92 bzw. 104 pt hoch, Radius 14 bzw. 16 pt, Abstand 8 bzw. 12 pt. Bildfüllung mit Beschnitt, schwarze Überlagerung 7/15, geplante Module mit 60 % Deckkraft. |
| brand-theme, interaction-refinements | Bis einschließlich 720 pt untere Navigation mit 58 pt hohen Zielen, 42-pt-Markierung und 21-pt-Symbolen. Darüber Seitenleiste mit 185 bzw. oberhalb 900 pt mit 225 pt. |
| Calendar und calendar-week-strip | Zwei Stunden entsprechen 82 pt in der Woche und 114 pt in den übrigen Modi. Das aufgeklappte Element erhält seine gemessene Höhe plus 24 pt. Schneidende Karten lassen diese Fläche frei. |
| UniflowPicker, form-controls | UFTrigger, UFChoice, UFInputPanel und UFWheel. Aeonik Pro Medium ist als Font registriert. UFIcon verwendet 76 als Pfad gespeicherte Lucide-Symbole mit 24er Koordinatensystem. Lizenz unter Tools. |

Die Größen sind Zielwerte in logischen Punkten. Dynamic Type, Safe Area, Zeilenumbruch und Rundung auf Gerätepixel können Abweichungen erzeugen. Das Target enthält den Medium-Schnitt. UFTheme.font erzeugt keine künstlichen Fettschnitte.

## Dialogabläufe

| Einstieg | Inhalt und Aktion | Schließen und Grenzen |
|---|---|---|
| UFChoice | Suche bei längeren Auswahllisten, Markierung der aktiven Option, eigene Veranstaltungsart | Auswahl übernimmt sofort. Abbrechen über Kopf, Außenfläche oder Ziehen. |
| Datum, Uhrzeit und Dauer | Eingabeentwurf, Monatsgitter oder Rollen, Bereichsprüfung, optionales Leeren | Erst Übernehmen schreibt den Wert. Die Tastaturverwaltung übernimmt iOS. |
| Kalender-Plus | Veranstaltung, Prüfung, Hausaufgabe oder Aufgabe | Öffnet nach dem Schließen des Menüs den passenden Editor. |
| Marker in der Datumsleiste | Einzelne Prüfung direkt öffnen, mehrere Einträge über eine Liste | Detailansicht im Navigationsstapel. |
| Termin und Alternative | Antippen klappt auf, Halten öffnet Aktionen, Ziehen zeigt einen Vorschlag, Gültigkeitsbereich wählen | Änderung erst nach Bestätigung. Inline-Rücknahme fünf Sekunden, solange der Datenstand gleich bleibt. |
| Editor und Löschbestätigung | RecordEditorView, ufConfirmation, UFPanel | Speichern prüft Eingaben. Löschaktionen werden im jeweiligen Ablauf bestätigt. |
| Sitzung und Serie | Punkte und Tagesfolge aus gespeicherten Ereignissen | Antippen oder Ablauf beendet die Anzeige. Ton folgt der Einstellung. |
| Fehler und Konflikte | UFNotice und Konflikthinweis des AppStore | Schließen beseitigt die Meldung. Ein Datenkonflikt muss gesondert behandelt werden. |

## Bewegung

[Animationen.tsv](Abgleich/Animationen.tsv) umfasst 425 CSS-Fundstellen einschließlich Überschreibungen und deaktivierter Übergänge. Die Tabelle unten beschreibt die wichtigsten nativen Abläufe. CSS-Fundstellen können mehrfach zu einem einzigen Ablauf gehören.

| Auslöser | Start und Ziel | Laufzeit und Verhalten |
|---|---|---|
| Tabwechsel | Kreis zum neuen Ziel | 420 ms, Bézier (0,22 / 1 / 0,36 / 1), erneute Auswahl verschiebt das Ziel. |
| Seitenwischen | Eintritt mit 20 % Breitenversatz bis 0 | 300 ms, bei Abbruch 220 ms zurück. Kalender behandelt seine horizontalen Gesten separat. |
| Markenwechsel | −240° über 18° auf 0°, Maßstab 0,78 über 1,12 auf 1 | 428 und 202 ms, bei reduzierter Bewegung Endzustand. |
| Dialog | Von unten in das Panel, Hintergrund bis 55 % Schwarz | Kompakt 160 ms, regulär 260 ms, Ziehen unter der Schwelle 200 ms zurück. Die eigene Schließanimation dauert 160 ms. Direktes Setzen des Bindings kann sie überspringen. |
| Schalter | Regler auf die andere Seite | 180 ms auslaufend, bei reduzierter Bewegung unmittelbar. |
| Kalender | Woche wechseln, Monat öffnen, Terminbereich aufklappen | 360 ms, Bézier (0,2 / 0,8 / 0,2 / 1). Automatische Zentrierung mit Verzögerung von 160 ms. |
| Zeitachse | Abblenden, Daten wechseln, einblenden | 140 und 220 ms. Eine neue Auswahl ersetzt die laufende Aufgabe. |
| Live-Check-in | Antwort anzeigen und zurücksetzen | 3 Sekunden, an die neue Auswahl gekoppelt. |
| Punkte | Zähler und Balken von 0 bis zur Summe, 54 Partikel | Zähler 1,6 Sekunden, Ton nach 280 ms, anschließend 2,6 Sekunden bis zum Schließen. Reduzierte Bewegung zeigt den Endstand. |
| Tagesfolge | Drei Flammenpfade und Zähler, ab sieben Tagen violett | Ton nach 280 ms, danach 2,3 Sekunden bis zum Schließen. Antippen beendet die aktuelle Anzeige. |

Die nativen Zeitkurven, Abbrüche und die Reaktion auf reduzierte Bewegung sind nicht für sämtliche CSS-Regeln einzeln nachgewiesen.
