# Kart dynamics v1 — FrasnelliKart

This change replaces the previous direct speed/turn-rate arcade controller with a small planar dynamic model while preserving the existing `CharacterBody3D`, scene tree, keyboard bindings, camera, track and visual kart builder.

## Model included

- Signed longitudinal speed with an approximate GX390 torque curve (about 16.4 Nm at 3,600 rpm gives roughly 6.2 kW, close to the supplied 8.4 PS label).
- Centrifugal-clutch engagement based on engine RPM, plus an adjustable fixed drivetrain ratio and loaded rear-tyre radius.
- Rolling resistance and quadratic aerodynamic drag.
- Separate front/rear lateral tyre forces from slip angles.
- Combined-slip friction circles: braking/drive force reduces the lateral grip available on the same axle.
- Smooth arctangent tyre-force saturation to avoid an abrupt hard-clamp transition at the grip limit.
- Approximate longitudinal load transfer between axles using CG height and wheelbase.
- Kart-specific solid rear axle approximation: lateral load transfer across the rear track, lateral-acceleration-dependent inside-rear unloading (jacking), and a yaw-resisting scrub moment while the inside tyre remains loaded.
- Yaw moment and yaw inertia, plus the body-frame `-u*r` lateral coupling term.
- A simple static front/rear load split and an optional rear-grip-reduction debug input on Space.
- Existing off-track speed and grip behaviour retained as tunable limits.
- Slip angles, lateral/longitudinal acceleration, axle loads and yaw rate exposed through `get_telemetry()` for future logging and coaching.

## Explicit assumptions — calibrate before calling it a training-accurate model

The repository does not yet contain measured kart+driver mass, wheelbase/CG measurements, tyre data, exact GX390 torque curve, sprocket ratio, loaded tyre radius, brake data or measured friction. Therefore `160 kg`, `1.04 m` wheelbase, `42/58` static axle load, tyre cornering stiffness, friction coefficients, yaw inertia, drag area, brake force, `5.2:1` drivetrain ratio and `0.14 m` rear tyre radius are **initial tuning assumptions**, not verified Birel ART N-35 XR ST specifications. The torque curve is an approximate shape consistent with roughly 8.4 PS at 3,600 rpm, not a measured dyno trace.

This remains a planar approximation, not a full four-wheel kart model. Rear inside/outside loads and locked-axle scrub are approximated; it does not yet resolve each tyre contact patch, the exact rear-axle kinematics and chassis-jacking geometry, lateral load transfer at the front axle, tyre temperature/wear, bumps, chassis flex, a measured engine dyno curve, verified sprocket ratio/loaded tyre radius or calibrated force feedback. The jacking and scrub coefficients need calibration from measured kart behaviour. The Space key is a debug rear-grip reduction, not a physical kart handbrake; leave it unused for normal training.

## Smoke test

With Godot installed, run from the project root:

```bash
godot --headless --path . --script res://tests/kart_dynamics_smoke_test.gd
```

The test covers acceleration, coasting, braking, steering response, combined-slip friction-circle limits, longitudinal load transfer, rear inside-wheel unloading/load conservation, and engine/clutch state at idle and launch. It is not a substitute for on-track calibration or a full project launch.

## First calibration data needed

1. Kart mass and driver mass (weighed together).
2. Wheelbase, front/rear track width and approximate CG position.
3. Measured speed vs RPM / gearing (if RPM can be read).
4. GPS speed trace and lap video for acceleration/braking/turning comparisons.
5. Tyre compound, pressure and surface condition.
6. Front/rear sprocket tooth counts and loaded rear-tyre rolling radius to replace the provisional 5.2:1 ratio and 0.14 m radius.
7. Exact GX390 variant / governor setting and a torque or power curve if available.


## 3D-Streckenrahmen und Eingabegeräte (Dezember 2026)

- Der Track-Loader akzeptiert weiterhin optionale gemessene `y_m`-Werte. Wenn Höhen vorhanden sind, werden nächste Mittellinienpunkte in 3D statt nur in X/Z gesucht.
- Das Kart richtet seine Vorwärtsachse und die Gierrotation am lokalen Oberflächen-Normalenvektor aus; Spawn und Kamera übernehmen den lokalen Streckenrahmen. Die Längsdynamik bleibt ein vereinfachtes lokales Kart-Modell, keine voll aufgelöste 6-DOF-/Vier-Rad-Simulation.
- Die Asphalt-Albedo erhält zur Laufzeit abgeleitete, dezente Normal- und Roughness-Maps. Das ist PBR-Detail aus der vorhandenen Textur, kein photogrammetrischer Scan des echten Asphalts.
- Motor-Audio-Pitch folgt der simulierten Motordrehzahl statt der Fahrgeschwindigkeit.
- Generische Lenkrad-/Gamepad-Achsen für Lenkung, Gas und Bremse sind im `Kart`-Inspector konfigurierbar; siehe `docs/CONTROLLER_SETUP.md`.
- Die 300 Onboard-Frames sind als visuelle Referenz dokumentiert (`docs/VIDEO_REFERENCE_AUDIT.md`). Sie enthalten keine kalibrierte Höhenmessung; das bestehende JSON bleibt deshalb ohne erfundene Höhenwerte.
