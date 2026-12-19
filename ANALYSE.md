# Repository-Analyse und native Umsetzung

Quelle: https://github.com/ohirahman-blip/uniflow
Branch: `main`; Commit: `b6435019209099519c04158156d36a2bb19a367f`.
Der Branch wurde vor dem Verpacken erneut abgefragt und stand noch auf demselben Commit.

## Architektur der bestehenden App

Das Repository enthält eine React-/TypeScript-Webapp mit Vite, umfangreichen CSS-Anpassungen, Supabase-Migrationen und Edge Functions sowie Vercel-Endpunkten. `src/App.tsx` koordiniert Anmeldung, Workspace, Navigation, Editorzustände und Synchronisation. Ausgelagerte Komponenten decken Dashboard, Modul-Lernen, Stundenplan, Freunde, Timer und Einstellungen ab.

`src/model.ts` definiert das Workspace-Format Version 2. Die Studiendaten sind nicht in unabhängige serverseitige Modul-/Termin-Tabellen aufgeteilt: `src/supabase.ts` lädt und speichert das gemeinsame JSON-Dokument in `private_workspaces` mit `user_id`, `payload` und `updated_at`. Daneben existieren Kataloge, Rollen, Accountinformationen, Freigaben und RPCs. Die SQL-Dateien definieren deren Berechtigungen. Die iOS-App setzt diese bestehende Architektur fort; es wird keine neue Datenbank benötigt.

Die nativen Datenmodelle verwenden eine verlustarme JSON-Repräsentation mit typisierten Zugriffen. Dadurch bleiben Felder erhalten, die in dieser iOS-Version noch keine eigenen Bedienelemente besitzen. Eine Auswahl zentraler Invarianten ist durch ausführbare Tests abgedeckt.

## Zuordnung

| Bestehender Bereich | Native Dateien / Ansichten | Umsetzung |
|---|---|---|
| `App.tsx`, Anmeldung, Onboarding | `UniFlowApp`, `LoginView`, `OnboardingView` | Native Navigation, E-Mail-Code und Studienstart |
| `supabase.ts` | `SupabaseClient`, `AppStore` | REST/Auth/RPC, Schlüsselbund, Benutzertrennung, lokale Kopie, atomare Prüfung der iOS-Schreibversion |
| `model.ts` | `JSONValue`, `CalendarEngine`, `CalendarSelection`, `WorkspaceMigration` | Workspace, Wiederholungen, Ausnahmen, Alternativauswahl, ältere Alternativen |
| `OverviewDashboard`, Dashboard-Komponenten | `DashboardView`, `EventRow`, `StatCard` | Studienkennzahlen, heutige Termine, Aufgaben und weitere Einstiege |
| Kalender in `App.tsx`, Monats-/Wochenkomponenten | `CalendarView`, `CalendarTimeline` | Tag / 2 Tage / Woche, Datumsauswahl, Filter, sichtbare Alternativen und Ausfälle |
| Veranstaltungs-, Verschiebe- und Alternativeditoren | `EventDetailView`, `RecordEditorView`, `ModuleScheduleView` | Einzeltermin oder Zukunft, bestehende Gruppen, Metadaten und Serien |
| `LearningDashboard`, Modulverzeichnis | `LearningView`, `ModuleRow` | Aktuell / vergangen / geplant / alle, Suche und Gruppierung nach Semester |
| `ModuleLearningHome` | `ModuleDetailView`, `ModuleCoverView` | Moduleinstieg, LP und Score, Titelbild, Lernen, Planung, Aufgaben und Veranstaltungen |
| `learning.ts`, `LessonFeedback`, `lesson-progress.ts` | `LearningEngine`, `LessonsView`, `LessonFeedbackView`, `LessonProgressView` | Stabile Inhalt/Woche-Schlüssel, Besuch getrennt von Verständnis, Lernstufen |
| `score.ts`, `streaks.ts` | `LearningEngine` | Stabile Punkte-IDs, keine mehrfachen Check-in-Punkte, Streak und 1,5-facher Sieben-Tage-Bonus |
| Lernsession-Formulare | `SessionFormView`, `SessionHistoryView`, `SessionEditView` | Manuelle Lernzeit, Inhalte, Bewertung, Bearbeiten und Löschen |
| `study-timer.ts`, Timer-Karten | `TimerStartView`, `StudyTimerView` | Zeitstempelbasierte Laufzeit, Pause, Fortsetzen, Eintragen |
| `adaptive-study-plan.ts`, Lernplan-Komponenten | `StudyPlanner`, `StudyPlanView`, `StudyPlanSettingsView` | Ganze Blöcke, echte freie Zeitfenster, Fristen, Stoffumfang, Wiederholungen |
| Prüfungen, `ExamTimeline`, Semester-/Modulübersicht | `AssessmentsView`, `AssessmentDetailView`, `StudyPlanView` | Terminlisten und Details, Alternativen, Gewichtung, Erledigt-Status, Prüfungsstoff; keine identische grafische Web-Timeline |
| Ziele und Studienverwaltung | `GoalsView`, `GoalDetailView`, `RecordEditorView` | Eigene LP-Ziele, Modulzuordnung und Umordnen |
| Aufgaben | `TasksView`, `RecordEditorView` | Fälligkeit, Notiz, Punkte und Erledigt-Status |
| `FriendsPage.tsx` und Freigabe-RPCs | `FriendsView` | Anfragen, Feed, Sichtbarkeit, Pausen, Namen und Entfernen |
| `settings-pages.ts`, Profil | `SettingsView` und einzelne Einstellungsansichten | Alle vorgesehenen Einstiegsseiten, Administration rollenabhängig |
| Studien-/Modulkatalog | `CatalogView`, Katalogseiten der Administration | Auswahl und native Katalogbearbeitung |
| `usePremiumAdvice`, `study-advice.ts` | `AIService`, `AISettingsView`, `AdviceCardView` | Lokale Empfehlung, datensparsame Kontextbildung, optionale Serverempfehlung und Cache |
| KI-Schnelleingabe in `ModuleScheduleEditor` und `ai-schedule.ts` | `QuickScheduleView`, `ScheduleImporter` | Text/Bild, Vorschau, lokale Validierung vor Import, keine automatische Übernahme |
| Mitteilungen / `api/notifications.ts` | `NotificationService`, `NotificationSettingsView` | Lokale iOS-Erinnerungen; Mail-Einstellung mit vorhandener Serverzuständigkeit |
| Export/Import und Cloud-Einstellungen | `DataSettingsView`, `WorkspaceDocument` | JSON-Sicherung, geprüfter Import mit Bestätigung und Konfliktauflösung |
| `AiConnectionPreparation`, MCP-Server | `AIConnectionView` | Bestehender Vorbereitungsstand; keine vorgetäuschte Freischaltung |

## Wichtige technische Feststellungen

- Dauerhafte Veranstaltungs-IDs und ursprüngliche Datumswerte bleiben bei Einzelausnahmen und Gruppenwechseln erhalten. Ein Gruppenwechsel erzeugt keine neue Terminserie.
- Alternative Gruppen nutzen denselben Lernschlüssel aus Modul, Inhalt und Wochenbeginn. Bereits eingetragene Bewertungen können dadurch derselben Unterrichtseinheit zugeordnet werden.
- Ein unbekanntes Terminende bleibt in den Daten unbekannt; im Kalender wird dafür wie im Webcode ein kleiner 30-Minuten-Platzhalter benutzt. Der Lernplan behandelt unbekannte Verpflichtungsenden konservativ.
- Prüfungsversuche gehören zu Komponenten. Nur der ausgewählte Versuch wird in der regulären Planung verwendet.
- Der Lernplan verwendet Wochen-/Einzelausschlüsse und echte Lücken mit Veranstaltungspuffern. Eine Tagesminutenzahl dient nicht als starres Budget.
- Server-Rollen und Premium-Berechtigungen werden weiterhin serverseitig kontrolliert. Die iOS-Oberfläche stellt keine zusätzlichen Serverrechte her.
- Bei bekannten Konfigurations- oder Netzwerkfehlern zeigt die App Fehler an. Weder SQL-Migrationen noch Deployments wurden für diese Erstellung ausgeführt.
- Der Vergleich der Cloud-Version schützt die iOS-Schreibvorgänge. Da der bestehende Webclient laut Quelle weiterhin blind vollständige Payloads speichert, ist die Gesamtlösung noch kein vollständig konfliktfreies Mehrgeräte-System. Siehe Hinweise zum ersten Live-Test in der Anleitung.

## Grenzen der Übertragung

Alle großen Funktionsbereiche sind durch native Ansichten abgedeckt, jedoch ist dies eine erste native Implementierung. Web-CSS, exakte Animationen, SVG-Score-Verlauf, Pixel-Szenen, Drag-and-drop und aufwendige Timeline-Darstellung sind nicht unverändert nach Swift übersetzbar und in diesem Paket nicht identisch nachgebaut. Die visuelle Struktur nutzt SwiftUI-Listen, Formulare und Standardnavigation. WidgetKit und die Browser-Erweiterung benötigen eigene Targets beziehungsweise bleiben eigenständige Produkte.

Der Quellbestand wurde für die Umsetzung lokal eingelesen. Drittanbieter-Code in `node_modules`, kompilierte `dist`-Dateien und binäre Medien enthalten keine zusätzliche Fachlogik. In dieser Designüberarbeitung wird jedoch die vorhandene Aeonik-Schriftdatei als benötigte Darstellungsressource eingebunden. **QUELLEN-INVENTAR.json** dokumentiert die tatsächlich eingelesenen Projektdateien mit Hashwerten und Symbolübersicht. Das ZIP enthält keine Kopie des vollständigen Web-Repositories und keine Zugangsdaten.
