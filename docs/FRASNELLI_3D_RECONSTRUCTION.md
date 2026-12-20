# Frasnelli Kart – 3D-Rekonstruktion v4

## Datenbasis

- 300 aufeinanderfolgende Onboard-Frames aus `getvideoframes-024e017f-d757-4491-b2a1-1d07a6eb77c6.zip` wurden gesichtet. Sie dienen als Referenz für Fahrtrichtung, Fahrerperspektive, Asphalt, Randlinien, Kerbs, Barrieren, Gras, Zaun, Bäume und sichtbare Streckenbereiche.
- Die bestehende 998-Punkte-Mittellinie aus `frasnelli_v3.json` bleibt geometrisch erhalten. Die lokale Mittellinienlänge beträgt 997,6 m; die Betreiberangabe ist ca. 1.030 m. Das sind zwei unterschiedliche Mess-/Definitionsgrundlagen und wurden nicht künstlich gleichgesetzt.
- Das Höhenprofil stammt aus dem offiziellen 0,5-m-Digitalen Geländemodell der Autonomen Provinz Bozen (LiDAR-DTM, CC0), WCS-Coverage `p_bz-Elevation__DigitalTerrainModel-0.5m`.

## Erzeugte 3D-Daten

- `data/frasnelli_v4.json` enthält weiterhin alle 998 Mittellinienpunkte, jetzt mit `y_m`-Höhenwerten.
- Das Höhenprofil wurde aus dem 0,5-m-DTM bilinear abgetastet, auf ein 2-m-Raster resampelt und mit 12 m Gauß-Glättung beruhigt, damit einzelne Rasterkanten nicht zu unrealistischen Sprüngen auf der Fahrbahn werden.
- Die resultierende Mittellinie hat im lokalen Spielkoordinatensystem rund 2,66 m Höhenunterschied; der aus dem geglätteten Profil abgeleitete maximale Längsgradient liegt bei etwa +6,7 % / -5,8 %.
- Ein passendes 2-m-Terrainraster (171 × 106 Höhenwerte) liegt im selben JSON. Der Track-Generator baut daraus eine sichtbare Terrain-Meshfläche samt Kollisionskörper. Die Asphaltfläche liegt leicht über dem Terrain und nutzt dieselbe Höhenbasis.
- Das Kart-Dynamikmodell berücksichtigt bereits die Hangbeschleunigung aus dem lokalen Oberflächennormalenvektor; mit den neuen 3D-Punkten wird diese Komponente jetzt durch das echte Terrainprofil gespeist.

## Georeferenzierungsqualität / Grenzen

Der öffentlich gelistete Safety-Park-Punkt (46.436389 N, 11.313889 E) wurde als provisorischer Mittelpunkt der bestehenden lokalen Streckengeometrie verwendet, um diese mit dem LiDAR-DTM zu verbinden. Die Höhenwerte stammen aus einem echten amtlichen DTM, aber die horizontale Verankerung ist noch nicht durch Vermessungs-GCPs oder eine GNSS-Spur bestätigt. Das Profil ist daher eine LiDAR-basierte Rekonstruktion und noch keine zertifizierte 1:1-Vermessung der Asphaltoberfläche.

Die Frames enthalten keine kalibrierte Kamerapose, GPS-/IMU-Höhenkurve oder vollständige Telemetrie. Sie können Oberflächen- und Streckenmerkmale belegen, aber nicht allein absolute Höhen in Metern liefern.

## Technische Umsetzung

- `scripts/track_generator.gd` lädt jetzt `data/frasnelli_v4.json`.
- Die Gelände-Meshfläche verwendet glatte, aus dem Höhenraster berechnete Normalen und eine passende Terrain-Kollision.
- Die vorhandene Road-Mesh-Kollision bleibt bestehen; das tiefe WorldBoundary-Fallback liegt unterhalb des LiDAR-Terrains.
- Regressionstest: `tests/frasnelli_v4_data_smoke_test.gd`.

## Quellen

- Autonome Provinz Bozen, Digitales Geländemodell 0,5 m: https://data.europa.eu/data/datasets/p_bz-elevation-digitalterrainmodel-0-5m~~1
- WCS-Service der Provinz: https://geoservices9.civis.bz.it/geoserver/ows
- Frasnelli Kart, Streckenlänge und Abmessungen: https://www.frasnelli-kart.com/de/
