# Design aus dem Web-Quellcode übertragen

Diese Überarbeitung verwendet die CSS-Werte und die React-Struktur des bestehenden Projekts als Designvorgabe. Quelle und erneut überprüfter main-Commit: `b6435019209099519c04158156d36a2bb19a367f`.

## Direkte Wertzuordnung

| Vorgabe im Webcode | Wert | Native Umsetzung |
|---|---|---|
| `styles.css`, `@font-face` | `Aeonik-Pro-Medium.ttf`, Gewicht 500 | Originaldatei unter Resources, `UIAppFonts`, `UFTheme.font` |
| `calm-interface.css`, `--uf-calm-page` dunkel | `color-mix(in srgb,#f2f2f2 5%,black)` | `UFTheme.page`: gerundet `#0c0c0c` |
| `--uf-calm-surface` dunkel | 9 % von `#f2f2f2` auf Schwarz | `UFTheme.surface`: `#161616` |
| `--uf-calm-surface-strong` dunkel | 11 % | `UFTheme.strong`: `#1b1b1b` |
| `--uf-calm-control` / `--uf-calm-hover` dunkel | 14 % / 18 % | `#222222` / `#2c2c2c` |
| Text / Nebenfarbe dunkel | `#f2f2f2` / `#a5a5a5` | Dynamische SwiftUI-Farben |
| Canvas / Fläche hell | `#fff` / `#f2f2f2` | Dynamische SwiftUI-Farben |
| Stärkere Fläche / Control / Hover hell | 80/20, 70/30, 50/50 aus `#f2f2f2` und `#ccc` | `#eaeaea`, `#e7e7e7`, `#dfdfdf` |
| Text hell | `color-mix(in srgb,#595959 60%,black)` | `#353535` |
| Linie dunkel | `#ffffff0d` / `#ffffff16` | RGBA inklusive Alpha; Hex-Parser unterstützt 3/4/6/8 Stellen |
| `--uf-calm-radius-xl/lg/md/sm` | 28 / 22 / 16 / 14 px | Zentrale Radius-Konstanten und entsprechende RoundedRectangles |
| `ui-controls.css`, `--ui-field-height`, `--ui-field-radius` | 42 px / 12 px | Zentrale Konstanten; 42 pt Mindestzeilenhöhe der nativen Formularcontainer |
| `december-ui.css`, primäre Aktion dunkel / hell | `#353535` / `#ccc` | `UFButtonStyle`, separate Textfarbe je Farbschema |
| `button-1` | mindestens 48 px, Radius 14 px | Primärer `UFButtonStyle` |
| `module-directory.css`, Mobilkarte | Höhe 92 px, Radius 14 px, Padding 10 px, Schrift 14 px | `UFModuleCard` |
| Modulübersicht mobil | 2 Spalten, 8 px Abstand | `LazyVGrid` |
| Karte ohne Bild | Modulfarbe mit 20 % über der neutralen Fläche | Native Farbebenen |
| Karte mit Bild, spätere `interaction-refinements.css`-Regel | Gleichmäßiger schwarzer Überzug `#0007` | Native Bildansicht mit schwarzer RGBA-Ebene |
| Geplantes Modul | Graustufen, Opazität 0,6 | `.saturation(0).opacity(0.6)` |
| `settings-learning-refinements.css`, Einstellungen | Radius 16 px, Padding 16/14 px, Icon 24 px, Abstand 12 px | Eigene Einstellungszeilen |
| `december-ui.css`, laufende Veranstaltung | Padding 18 px, Radius 20 px, Titel 15 px, Nebeninfo 11 px | Dashboard-Check-in-Karte |
| Check-in-Aktionen | 2 Spalten, 8 px Abstand, Radius 14 px | Native Aktionszeile |
| Modulbanner mobil | Minimum 142 px, mit Bild 170 px, Radius 24 px | Native Banneransicht |
| `App.tsx`, `heightPerSlot` | Woche 82 px je 2 h, Tag/2 Tage 114 px je 2 h | 41 bzw. 57 pt pro Stunde |
| Kalenderkurs, spätere `calm-interface.css`-Regel | Radius 12 px, Fläche `#171719` / `#f0f0f2` | Native Kalenderkacheln |
| Kalender-Datumswahl | Kreis 34 px, Wochenreihe 52 px, Labelreihe 22 px | `UFCalendarStrip` |
| Navigation | Dashboard → Lernen → Plan → Freunde | Gleiche Reihenfolge in `MainTabView` |
| Untere Navigation | Höhe 58 px plus Geräte-Safe-Area, Symbole 21 px, Indikator 42 px | Eigene native Navigation mit bewegtem Kreis |
| Auf-/Zuklappen | 360 ms, Kurve `(0.2,0.8,0.2,1)` | `UFTheme.ease` |

Die Mischungsergebnisse oben sind auf acht Bit pro Farbkanal gerundet. Bei einem normalen iPhone-Viewport entspricht ein CSS-Pixel einer logischen Größenangabe, nicht einem physischen Displaypixel. Deshalb werden die Maße nicht mit dem Retina-Faktor multipliziert. Safe Areas werden vom nativen Layout zusätzlich berücksichtigt.

## Struktur statt bloß Umfärben

- Das Dashboard zeigt Datum, Wochenbesuche, aktuelle bzw. nächste Veranstaltung, täglichen Lernplan und offene Aufgaben in der Reihenfolge des React-Codes. Die zusätzlichen Studienstatistik-Karten der ersten nativen Version wurden aus diesem Einstieg entfernt.
- Die Modulübersicht verwendet die kompakten farbigen Bildkarten und die Filter-/Ziele-Leiste. Der Moduleinstieg hat Titel/Score im Kopf, das Lernbanner und die kompakten Aktionen.
- Die Freunde-Seite hat wieder eigenständige Freigabe- und Freundeskarten. Die Serveroperationen der vorherigen Version bleiben erhalten.
- Einstellungen erhalten eigene beschriftete Zeilen mit Piktogramm. Untergeordnete native Formulare werden mit derselben Schrift, Palette und Zeilenbasis gestaltet.
- Im Kalender ersetzt eine aufklappbare Datumsleiste die separate native Monatsauswahl. Die Stunden-Skalierung und die neutralen Terminflächen folgen dem Webcode.

## Was damit noch nicht bewiesen ist

Eine Wertübertragung liefert eine deutlich konkretere Vorlage als eine frei entworfene native Oberfläche. Sie ist trotzdem kein Nachweis pixelgenauer Übereinstimmung: CSS-Kaskade, Schriftgewicht-Matching, Textgrundlinien, Zeilenumbruch, native Eingabefelder und dynamische Inhaltszustände sind getrennt zu berücksichtigen. Schriftdatei und zahlreiche numerische Vorgaben sind übernommen; manche Bedienelemente der untergeordneten Formulare bleiben native SwiftUI-Controls. Die Navigationssymbole sind native Konturen im Lucide-Stil, keine unverändert gerenderten SVGs. Die Web-Timeline mit zusätzlich aufklappenden Inline-Terminkarten ist ebenfalls nicht vollständig nachgebaut.

Es wurde keine interaktive Screenshot- oder Overlay-Prüfung durchgeführt. Das Paket wird daher als quellenbasierte Designüberarbeitung geliefert, nicht als nachgewiesene 1:1-Replik. Ein solcher Vergleich wäre die Abschlusskontrolle, nicht die Quelle der Designwerte.
