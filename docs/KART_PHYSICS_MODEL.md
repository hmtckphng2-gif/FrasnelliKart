# Kart dynamics v1 — FrasnelliKart

This change replaces the previous direct speed/turn-rate arcade controller with a small planar dynamic model while preserving the existing `CharacterBody3D`, scene tree, keyboard bindings, camera, track and visual kart builder.

## Model included

- Signed longitudinal speed with a power-limited engine force (6.2 kW starting point, corresponding approximately to the supplied 8.4 PS label).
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

The repository does not yet contain measured kart+driver mass, wheelbase/CG measurements, tyre data, engine torque curve, gear ratio, brake data or measured friction. Therefore `160 kg`, `1.04 m` wheelbase, `42/58` static axle load, tyre cornering stiffness, friction coefficients, yaw inertia, drag area and brake force are **initial tuning assumptions**, not verified Birel ART N-35 XR ST specifications.

This remains a planar approximation, not a full four-wheel kart model. Rear inside/outside loads and locked-axle scrub are approximated; it does not yet resolve each tyre contact patch, the exact rear-axle kinematics and chassis-jacking geometry, lateral load transfer at the front axle, tyre temperature/wear, bumps, chassis flex, engine RPM/gear ratio or calibrated force feedback. The jacking and scrub coefficients need calibration from measured kart behaviour. The Space key is a debug rear-grip reduction, not a physical kart handbrake; leave it unused for normal training.

## Smoke test

With Godot installed, run from the project root:

```bash
godot --headless --path . --script res://tests/kart_dynamics_smoke_test.gd
```

The test covers acceleration, coasting, braking, steering response, combined-slip friction-circle limits, longitudinal load transfer and rear inside-wheel unloading/load conservation. It is not a substitute for on-track calibration or a full project launch.

## First calibration data needed

1. Kart mass and driver mass (weighed together).
2. Wheelbase, front/rear track width and approximate CG position.
3. Measured speed vs RPM / gearing (if RPM can be read).
4. GPS speed trace and lap video for acceleration/braking/turning comparisons.
5. Tyre compound, pressure and surface condition.
