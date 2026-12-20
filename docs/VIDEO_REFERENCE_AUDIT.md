# Frasnelli Kart – Sichtprüfung der 300 Referenzframes

## Material
- Upload: ZIP mit 300 JPEG-Frames, `frame_00001.jpg` bis `frame_00300.jpg`.
- Auflösung: 1280 × 720 Pixel pro Frame.
- Perspektive: Onboard-/Fahrerperspektive aus einem Go-Kart.
- Sichtbare Overlays: Strecken-Mini-Map mit Positionsmarker und digitaler Geschwindigkeitsanzeige.

## Direkt sichtbare Referenzmerkmale
- Grobkörniger, grauer Asphalt mit sichtbaren Abrieb-/Reifenspuren.
- Weiße Randlinien und rot-weiße Kerbs.
- Rot-weiße modulare Streckenbarrieren, Gras-Runoff, Maschendrahtzaun und Bäume.
- Im Hintergrund sind weitere Karts, Gebäude-/Dachkanten und die Bergkulisse sichtbar.
- Das Cockpit zeigt Lenkrad, Fahrerhände, Verkleidung und ein digitales Kart-Display.

## Ablesbare Geschwindigkeiten aus einzelnen Frames
Die Zahlen sind nur Momentaufnahmen der sichtbaren Anzeige, keine vollständige Telemetrie-Zeitreihe:
- Frame 00001: 45 km/h
- Frame 00120: 67 km/h
- Frame 00240: 49 km/h
- Frame 00300: 82 km/h

## Was sich damit rekonstruieren lässt
- Sichtbare Streckenoberfläche und grobe Materialwirkung.
- Typen von Kerbs, Barrieren, Zaun, Gras und Bepflanzung.
- Fahrerperspektive, Lenkrad-/Cockpit-Proportionen und grobe Geschwindigkeitsbereiche.
- Streckenfortschritt anhand des eingeblendeten Mini-Maps.

## Was die Frames nicht belegen
- Keine absolute Höhe oder Steigung in Metern. Die Kamera bewegt sich, aber es fehlen kalibrierte Kamerapose, bekannte Referenzmaße und Tiefenmessung.
- Keine GPS-/IMU-Daten, keine Zeitstempel pro Frame und keine vollständige Geschwindigkeit-/RPM-Aufzeichnung.
- Kein Audio im ZIP; daraus lassen sich weder Motor- noch Reifen-Sounds extrahieren.
- Die exakte Position und Abmessung jedes Gebäudes kann aus einzelnen Perspektivbildern allein nicht zuverlässig vermessen werden.

## Konsequenz für die Simulation
Die Frames dienen als visuelle Referenz für Materialien, Streckenrand-Ausstattung, Fahreransicht und plausible Geschwindigkeitsbereiche. Die vorhandene 998-Punkte-Mittellinie bleibt die 2D-Geometriegrundlage. Ein Höhenprofil wird erst eingetragen, wenn es aus vermessenen Höhenpunkten, GPS/IMU-Daten oder kalibrierter Photogrammetrie stammt. Keine erfundenen Höhenwerte werden als 1:1-Daten ausgegeben.
