# Frasnelli Kart – Höhen- und 3D-Daten

## Aktueller Stand: v4 LiDAR

`data/frasnelli_v4.json` enthält 998 Mittellinienpunkte mit `x_m`, `y_m` und `z_m`. Zusätzlich enthält es ein 2-m-Terrainraster (171 × 106 Werte), das vom Track-Generator als sichtbares Gelände und als Kollisionsfläche aufgebaut wird.

## Herkunft der Höhenwerte

Das Höhenprofil wurde aus dem offiziellen 0,5-m-Digitalen Geländemodell der Autonomen Provinz Bozen (LiDAR-DTM, CC0) gewonnen. Die Mittellinie wurde bilinear aus dem DTM abgetastet; das Gelände wurde auf 2 m resampelt und mit 12 m Gauß-Glättung beruhigt, um Rasterkanten nicht als abrupte Rampen zu simulieren.

Die Werte im Spiel sind relativ zu einer Referenzhöhe von 235 m. Die rekonstruierte Mittellinie umfasst etwa 2,66 m Höhenunterschied; der aus dem geglätteten Profil abgeleitete Gradient liegt bei ungefähr +6,7 % / -5,8 %.

## 300 Onboard-Frames

Das ZIP mit 300 Onboard-JPEG-Frames wurde als visuelle Referenz für Fahrtrichtung, Perspektive, Asphalt, Randlinien, Kerbs, Barrieren, Gras, Zaun, Bäume und weitere sichtbare Streckenbereiche verwendet. Die Frames enthalten keine kalibrierte Kamerapose, GPS-/IMU-Höhenkurve oder vollständige Telemetrie. Sie liefern daher keine absoluten Höhenmeter allein.

## Georeferenzierung

Der öffentlich gelistete Safety-Park-Punkt (46.436389 N, 11.313889 E) wurde als provisorischer Mittelpunkt der bestehenden lokalen Streckengeometrie verwendet, um diese mit dem LiDAR-DTM zu verbinden. Die Höhen stammen aus einem amtlichen DTM; die horizontale Verankerung ist jedoch noch nicht durch Vermessungs-GCPs oder eine GNSS-Spur bestätigt. Das ist eine LiDAR-basierte Rekonstruktion, noch keine zertifizierte 1:1-Vermessung der Asphaltoberfläche.

## Kompatibilität

Der Loader akzeptiert `y_m`, `elevation_m` und `altitude_m`. Bei vorhandenen Höhen werden 3D-Tangenten, lokale Up-Vektoren und 3D-Streckensuche verwendet. Kart-Physik, Spawn und Kamera übernehmen den lokalen Streckenrahmen. Die Hangbeschleunigung wird aus dem Oberflächennormalenvektor in die vorhandene Dynamik eingespeist.

## Validierung

- Daten-Smoke-Test: `tests/frasnelli_v4_data_smoke_test.gd`
- Physik-Smoke-Test: `tests/kart_dynamics_smoke_test.gd`
- Der GDScript-Parser wurde mit `gdformat` geprüft. Ein Godot-4.8-Runtime-Test war in der Remote-Umgebung nicht verfügbar.

## Quellen

- Provinz Bozen, offizielles DTM 0,5 m: https://data.europa.eu/data/datasets/p_bz-elevation-digitalterrainmodel-0-5m~~1
- WCS-Service: https://geoservices9.civis.bz.it/geoserver/ows
- Frasnelli Kart, Streckenlänge ca. 1.030 m: https://www.frasnelli-kart.com/de/
