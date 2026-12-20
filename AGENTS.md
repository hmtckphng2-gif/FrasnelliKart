# AGENTS.md — FrasnelliKart (Godot 4)

Technisches Briefing für den Coding-Agenten (Hermes). Ziel ist ein flüssiger, originalgetreuer **1:1-Go-Kart-Simulator** der **Frasnelli Kart**-Strecke (Safety Park, Vadena / Südtirol) in **Godot 4**.

---

## 1. Projektstatus & Architektur

Aktuell liegt das direkt startbare Godot-4-Projekt (Stand `v3` inkl. Parse-Error-Fix **und echter `data/frasnelli_v3.json` mit 998 Punkten**) vor. `track_generator.gd` lädt die echte Strecke automatisch über den Top-Level-Key `samples`.

```text
FrasnelliKart/
├── project.godot              # Godot 4.8, Forward+, 1280x720, high-quality rendering
├── main.tscn                  # Hauptszene (Main, Sun, WorldEnvironment, TrackGenerator, Kart, ChaseCamera, HUD)
├── icon.svg                   # Projekt-Icon
├── .gitignore                 # Schließt .godot/, Logs, Exporte, Archive, .env aus
├── ANLEITUNG.txt              # Kurzanleitung für den Nutzer
├── data/
│   └── frasnelli_v3.json      # Echte 1:1-Strecke (998 Punkte, 18 Kurven T01-T18, Metadaten)
├── textures/
│   ├── asphalt.png            # Nahtlose 256x256-Asphalttextur (leichte Ideallinie)
│   └── grass.png              # Nahtlose 256x256-Wiesentextur
└── scripts/
    ├── main.gd                # Himmel, HUD, Kamera (3 Modi), Rundenzeit, Off-Track-/Falschrichtung-Check
    ├── track_generator.gd     # JSON-Loader (Fallback: Demo-Catmull-Rom), Asphalt, Randlinien, Kerbs, Startbogen, Banden, Bäume
    ├── kart.gd                # CharacterBody3D-Kartphysik (Drift für Haarnadeln, Off-Track-Bremse, 3D-Primitive-Kart)
    └── minimap.gd             # 2D-Streckenkarte unten rechts (Control._draw)
```

---

## 2. Verbindliche Hardware- & Engine-Regeln

- **Ziel-Hardware:** Lenovo Flex 5 Laptop (mobiler Ryzen 5, integrierte Radeon-Grafik, geteilter RAM).
- **Renderer:** Der aktuelle Qualitätsstandard ist `Forward Plus` mit SSAO/SSIL/SSR, volumetrischem Nebel und MSAA. `gl_compatibility` ist nur ein Fallback, falls Vulkan/Forward+ auf dem Zielgerät nicht startet.
- **Performance:** Der Nutzer priorisiert Bildqualität vor FPS. Wiederholte Objekte (Bäume, Reifenstapel, Banden, Zäune, Zelte) bevorzugt über `MultiMeshInstance3D` instanzieren; eine Hauptlichtquelle (`DirectionalLight3D`) verwenden und Texturen schlank halten (256–1024 px).
- **Strikte GDScript-4-Typisierung:** In `for`-Schleifen über Listen/Arrays (z. B. `for side_v in [-1.0, 1.0]:`), bei `Dictionary`-Zugriffen und untypisierten Arrays **niemals `:=`** zur Typableitung nutzen. Immer explizit typisieren (`var side: float = float(side_v)`, `var bp: Vector3 = ...`).
  - *Hintergrund:* Im ersten Export traten genau dadurch Parse-Errors in `track_generator.gd` bei `bp` und `tp` auf (in `v2` behoben).
- **Keine Secrets im Repo:** Niemals Tokens, API-Keys oder private Zugangsdaten committen.

---

## 3. Streckendaten: `frasnelli_v3` (Phase 1 abgeschlossen)

Die echte JSON-Datei `frasnelli_v3.json` liegt **direkt im Repo unter `data/frasnelli_v3.json`** (998 Punkte, `samples`-Array, `corners`-Array `T01–T18`, `meta`-Block).

### Kennzahlen
- **Mittellinien-Länge** (0,2540 m/px): **997,60 m** (−3,1 % ggü. offiziellen 1.030 m)
- **Maßstabs-Unsicherheit** (0,2511–0,2591 m/px): **986,2 m – 1.017,6 m**
- **Außenkante (links) / Innenkante (rechts):** **1.023,2 m** (−0,7 % ggü. 1.030 m) / **971,9 m**
- **Netto-Drehwinkel (Topologie-Check):** **+359,74°** (Ziel +360°, Uhrzeigersinn)
- **Streckenbreite:** Mittelwert **7,98 m** (**7,19–8,70 m**)
- **Abtastung:** **998** gleichmäßig gesetzte Stützpunkte (~1,0 m Abstand)
- **Koordinatensystem:** `+X` Ost, `+Y` hoch, `+Z` Süd (Ursprung an Start/Ziel bei Pixel `(725, 1163)`)
- **Erwartete Felder pro Punkt:** `s_m`, `x_m`, `z_m`, Tangente (`tx`, `tz`), Rechtsnormale (`nx_right`, `nz_right`), geglättete Krümmung (`kappa_rad_per_m`), `width_m`; zusätzlich **18 erkannte Kurven (`T01–T18`)** und Metadaten.

### Kritische Kurvenradien (`R_min`)
- **T03** (SE-Haarnadel): **7,1 m**
- **T15** (NW-Innentasche oben bei Pixel `(226, 974)`): **7,1 m**
- **T13 / T14** (NW-Pocket): **9,0 m / 9,2 m**
- **T16** (untere NW-Kehre bei `(196, 1170)`): **9,3 m**
- **T17** (Übergang zu den weißen Zelten): **13,3 m**
- **T18** (Linksbogen auf die Startboxen): **22,9 m**

### Bereits behobene Fehler aus v2 → v3 (nicht versehentlich rückgängig machen!)
1. **Ausfahrt entlang weißer Zelte & kleinem Gebäude (`x = 280–545`):** v2 lief über zwei grüne Rasenstreifen (`(372, 1146)`, `(462, 1202)`). v3 folgt dem echten Asphaltkorridor südlich davon: `(284, 1134) → (378, 1181) → (412, 1196)` zwischen Rasen und Vorfahrt-Dreieck (▽), dann um den zweiten Rasenstreifen (`(486, 1226)`) in die Startboxen ab `x ≈ 535`.
2. **Innere NW-Tasche (`x = 225–325, y = 960–1035`):** v2 streifte fast den runden Betonkreis innen (`(224, 998)`) und lag südlich zu tief. v3 liegt mittig zwischen den hellen Kerbs: `(324, 985) → (278, 1028) → (237, 998) → (226, 974)`.
3. **Untere NW-Kehre (`x ≈ 196`):** 5 px nach Süden auf `(196, 1170)` korrigiert (exakt zwischen Kerbs bei `y = 1150` und `y = 1190`).
4. **Bewusste Korrektur ggü. Handlinie:** Innere NW-Gerade (`y = 1030–1110`) bleibt gemäß Farbmaske mittig auf Asphalt (`x = 157–163`), ebenso mittig im Korridor bei `x = 330–420`.

---

## 4. Bekannte Prüf- & Arbeitsaufträge (nächste Schritte)

Mit der jetzt enthaltenen `data/frasnelli_v3.json`:

1. **JSON-Schema abgleichen (`track_generator.gd`):**
   - Der Loader prüft aktuell die Top-Level-Keys `["points", "centerline", "samples", "track_points", "polyline"]` (oder direkt ein Root-Array). Prüfen, wie die Punktliste in `frasnelli_v3.json` heißt, und bei Bedarf `tx`, `tz`, `nx_right`, `nz_right`, `s_m` sowie `T01–T18`-Metadaten direkt übernehmen statt neu zu berechnen.
2. **Banden- & Baum-Abstand an den 7,1-m-Haarnadeln (`T03` & `T15`) prüfen:**
   - Bei `R_min = 7,1 m` beträgt der Mittellinien-Durchmesser ~14,2 m; bei ~7,98 m Fahrbahnbreite bleiben innen nur ~6,2 m zwischen den Asphaltkanten.
   - Aktuell setzt `_build_barriers_and_trees()` Banden bei `hw + 3,6 m` (≈ 7,6 m von der Mittellinie) mit `_is_clear_of_track(pos, i, 2.2)` (Mindestabstand 6,2 m zur gegenüberliegenden Mittellinie). Unbedingt prüfen, dass weder Banden/Collider noch Bäume auf dem Asphalt oder in der engen NW-Tasche (`T13–T15`) stehen.
3. **Kerbs verfeinern:**
   - Aktuell werden Kerbs bei `absf(kappas[i]) > 0.028` auf *beiden* Seiten erzeugt. Später nach realer Strecke / Kurvenscheitel (innen/außen) differenzieren und optional leicht rüttelndes Feedback (Audio/Kamera) ergänzen.
4. **Kart-Physik & Fahrgefühl (`kart.gd`):**
   - Einlenken, Grip und Drift in **T03** und **T15** testen (`max_turn_rate = 2.45`, `drift_turn_bonus = 1.28`, `max_speed = 25.5 m/s` ≈ 92 km/h). Sicherstellen, dass das Kart an Kerbs/Banden sauber gleitet und nicht hängenbleibt.
   - Note: `FloorCollider` ist aktuell eine flache `WorldBoundaryShape3D` auf `y = 0.0` (ausreichend, solange keine Höhenunterschiede modelliert werden).
5. **Atmosphäre & Gameplay (danach, schrittweise in kleinen Commits):**
   - Sektoren/Split-Zeiten aus `T01–T18`, Ghost-Kart der Bestrunde, einfacher Zweitakt-Motorsound + Reifenquietschen.
   - Charakteristische Streckendetails als leichte Low-Poly-Elemente: weiße Zelte & kleines Gebäude an der Ausfahrt (`x = 280–545`), Startboxen ab `x ≈ 535`, Reifenstapel, Vorfahrt-Markierung (▽).

---

## 5. Workflow-Regeln

- Änderungen in **kleinen, einzeln testbaren Commits** (oder separaten Branches) vornehmen.
- Nach jeder Änderung soll der Nutzer per `git pull` aktualisieren und in Godot mit **F5** kurz gegenprüfen.
- Demo-Fallback in `track_generator.gd` vorerst behalten, falls `data/frasnelli_v3.json` noch fehlt.
