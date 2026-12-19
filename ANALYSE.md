# Abgleich mit UniFlow Web

Die Referenz ist [uniflow auf b643501](https://github.com/ohirahman-blip/uniflow/tree/b6435019209099519c04158156d36a2bb19a367f). Der iOS-Branch baut auf [06b765c](https://github.com/ohirahman-blip/uniflow-iOS-Design/tree/06b765c6bb654bc9608addc6c154cff9a7952832) auf. Beide Referenzen wurden am 19. Dezember 2026 nochmals gegen GitHub geprüft.

## Inventar

[Komponenten.json](Abgleich/Komponenten.json) ordnet 54 statisch ermittelte React-Funktionen Swift-Symbolen zu. Die Einträge enthalten die Fundstelle, erkannte Zustände, Daten, Kindkomponenten, Aktionen und Klassen. [Dialoge.tsv](Abgleich/Dialoge.tsv) verzeichnet 345 Fundstellen samt Zielbereich, auch Auslöser, verschachtelte Elemente und wiederholte Treffer. Die Zahl entspricht daher keiner Anzahl eigenständiger Dialoge. Die Zuordnung belegt einen Einstieg im Code. Laufzeitbedingungen, anonyme Hilfsansichten und alle Kombinationen der Zustände sind damit nur teilweise erfasst.

Die statische Importkette beginnt in `src/main.tsx`. Nicht darin enthalten sind AnimatedScore, CalendarMonthOverview, LearningDashboard, LearningStickyHeader, LessonFeedback, PixelScoreScene, ScoreTrend und StartupSplash. Gleichnamige Funktionen können über andere Dateien aktiv sein. Die aktuelle Monatsleiste kommt beispielsweise aus CalendarMonthStrip. Der Punkteverlauf verwendet die Berechnung aus score-trend.ts. Die Schalter SHOW_DASHBOARD_GREETING und SHOW_UPCOMING_ASSESSMENTS sind im Referenzstand aus. StudyUtilities blendet die Flamme standardmäßig aus. Das Dashboard rendert dort auch keine separate Empfehlungskarte. Das ältere [Quellinventar](QUELLEN-INVENTAR.json) gehört zur Ausgangsversion und beschreibt denselben Web-Commit.

## Wege durch die App

| Webbereich | Native Einstiegspunkte | Übertragene Abläufe und Grenzen |
|---|---|---|
| App, AuthScreen, Onboarding | UniFlowApp, RootView, LoginView, OnboardingView | Lokaler Start, Verbindung, E-Mail-Code, Ladezustand, Studium und Semester. Anmeldung am Server ungeprüft. |
| BrandMark, StudyUtilities | MainTabView, UFBrand, UFBottomNavigation, UFPageHeading | Vier Ziele, gemerkte Seite, erneutes Antippen von Lernen, Profil in der Seitenleiste, Admin nach Rolle. SwiftUI verwaltet den Navigationsstapel. |
| OverviewDashboard, DashboardTimer | DashboardView, UFWeekSummaryView, UFAttendance, StudyTimerView | Woche und Semesteranwesenheit, laufende Vorlesung, Verständnis, nächster Termin, Lernroute und Aufgaben. Die Terminsuche betrachtet bis zu 60 Folgetage des aktiven Semesters. |
| ModuleLearningHome, ModuleHub | LearningView, UFModuleCard, ModuleDetailView, UFHistory | Filter, Semestergruppen, Cover, Modulaktionen, Verlauf, Lernstoff, freies Lernen. Die Detailseite hat einen eigenen nativen Navigationsübergang. |
| SemesterOverview, ExamTimeline, StudyPlanTimeline | UFTimeline, UFExamRail, UFTrend | Prüfungsauswahl, Zeitachse und Punktedaten. Die Zeichnung und Beschriftung erfolgen nativ. |
| ModuleStudyPlan, StudyPlanSettings | StudyPlanView, StudyPlanSettingsView, StudyPlanner | Automatische Planung, Lernfenster und eigene Blöcke. Der native Adapter zerlegt die Webpakete für die Listen. |
| LearningSessionForm, StudyTimerCard | SessionFormView, SessionHistoryView, SessionEditView, TimerStartView, StudyTimerView | Dauer, Datum, Bewertung, Stoffauswahl, Pause, Fortsetzen und Abschluss. |
| Calendar, CalendarMonthStrip | CalendarView, UFCalendarStrip, CalendarTimeline | Tag, zwei Tage, Woche, Monatsgitter, Prüfungsmarker, Filter, Alternativen, Aufklappen, Verschieben und Rücknahme. Das Scrollen nutzt eine eigene SwiftUI-Umsetzung. |
| EventDetails, EntryEditor, AlternativeEditor, AssessmentEditor | EventDetailView, RecordEditorView, AssessmentDetailView | Einzeltermin oder Zukunft, Gruppe ersetzen oder zusätzlich wählen, aussetzen, verschieben, absagen, Aufgaben und Prüfungen. |
| ModuleScheduleEditor, ModuleCoverInput | ModuleScheduleView, RecordEditorView, QuickScheduleView | Modultermine, Alternative, Bild, Schnelleingabe. Bildauswahl über PhotosPicker. |
| StudyManagement, ModuleGoalSheet, ModuleGoalDetail | GoalsView, GoalDetailView, RecordEditorView | Ziele, LP und Modulzuordnung. Die Formulare verwenden gemeinsame native Abschnitte. |
| FriendsPage | FriendsView | Anfragen, Alias, Entfernen, Freigabe mit Restzeit und Tagesplan. Serverantworten ungeprüft. |
| ProfileOverlay, AiConnectionPreparation, AdminPanel | SettingsView, AIConnectionView, AdminView, AdminCatalogEditor | Daten, Studienorganisation, Aussehen, Mitteilungen, KI und rollenabhängiger Katalog. Die vorbereitete Chatbot-Verbindung bleibt inaktiv. |
| StreakCelebration, LearningRewardCelebration | UFRewards, UFReward, UFFire | Punkte aus gespeicherter Ereignisgruppe, Tagesmarkierung, Flamme, Konfetti und lokale Töne. |

## Fachlogik und Daten

Die Oberfläche ist SwiftUI. JavaScriptCore lädt ausschließlich das mitgelieferte `UniRules.js`. Die App übergibt JSON als Funktionsargument. Sie verwendet dafür weder einen Browser noch nachgeladenen Code. Die Quellen der gemeinsamen Regeln stammen aus der Webreferenz. Dazu gehören die adaptive Planung, Zeitfenster, das Modulverzeichnis, die Zeitachse, der Punktetrend, die Uhrzeiteingabe, das Blättern und mehrere Kalenderänderungen. Die native Kalenderaufbereitung, Lernbewertungen und die Synchronisierung bleiben eigene Swift-Implementierungen.

[Tools/rules.ts](Tools/rules.ts) ist der Einstieg für das Regelpaket. Um es erneut zu erzeugen, die Webreferenz unter `web` und das iOS-Projekt unter `ios` im gleichen Arbeitsordner bereitstellen. Im Arbeitsordner mit Node und esbuild 0.25.12 ausführen.

```sh
node - <<'JS'
const fs=require('fs');require('esbuild').buildSync({stdin:{contents:fs.readFileSync('ios/Tools/rules.ts','utf8'),loader:'ts',resolveDir:process.cwd()+'/web/src'},bundle:true,format:'iife',globalName:'UniRules',target:'safari17',outfile:'ios/UniFlow/Resources/UniRules.js'})
JS
```

Der Workspace bleibt ein JSON-Objekt. Die Swift-Zugriffe verändern einzelne Felder bestehender Datensätze. Die Tests enthalten Beispiele mit unbekannten Feldern. Bei einem Konflikt mit einer neueren Cloud-Version stoppt die App den Schreibvorgang. Gleichzeitige Änderungen durch den Webclient können weiterhin Daten überschreiben. Siehe [Startanleitung](README.md) und [Prüfbericht](PRUEFBERICHT.md).
