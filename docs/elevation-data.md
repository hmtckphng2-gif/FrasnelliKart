# Optional Frasnelli track elevation data

The track loader supports measured height values per centerline sample. Existing `data/frasnelli_v3.json` is intentionally kept unchanged and remains a flat X/Z reference because its 998 samples do not contain elevation measurements.

## JSON sample format

Add `y_m` to each object in the existing `samples` array. Coordinates are metres in the project's existing axis convention: `x_m` east, `y_m` up, `z_m` south. For example:

```json
{
  "s_m": 0.0,
  "x_m": 0.0,
  "y_m": 0.0,
  "z_m": 0.0,
  "tx": 0.97204,
  "tz": -0.23481,
  "nx_right": 0.23481,
  "nz_right": 0.97204,
  "kappa_rad_per_m": -0.01018,
  "width_m": 8.636
}
```

The loader also accepts `elevation_m` or `altitude_m` as aliases for `y_m`. Three-value array samples are interpreted as `[x, y, z]`; existing two-value arrays remain `[x, z]`.

## Behaviour when heights are present

- The track generator detects a height range greater than 2 cm and rebuilds 3D tangent/right/up frames.
- Asphalt vertices, edge lines, kerbs, start grid and barrier transforms follow the local 3D frame.
- The asphalt mesh receives a static triangle-mesh collision surface. The broad fallback ground remains below the lowest track point.
- Kart dynamics receive gravity projected along the current forward tangent. Normal tyre load and rolling resistance are adjusted for the grade.
- The kart body and chase camera follow the road frame. Existing tyre forces, GX390/clutch model and telemetry remain in place.

No elevation profile is generated from guesses. Until measured `y_m` values are supplied, the current track remains flat and the new grade path is dormant. This keeps the current geometry honest rather than inventing real-world hills.

## Validation

Run the existing Godot smoke test `tests/kart_dynamics_smoke_test.gd`. It now includes a grade regression asserting that downhill gravity increases speed and uphill gravity reduces it. Also test the scene in Godot with the measured elevation JSON before treating the 3D road as calibrated.
