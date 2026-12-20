# FrasnelliKart tyre model notes

The tyre response in `scripts/kart_tyre_model.gd` is an original GDScript implementation for this kart project. It uses general brush-tyre modelling ideas: load-sensitive peak slip, progressive force build-up, post-peak fall-off, and a combined-slip friction budget. It is not a source-code port of rustyAC and contains no copied rustyAC implementation.

Reference studied: [thesupersupersigma/rustyAC](https://github.com/thesupersupersigma/rustyAC), especially its tyre subsystem (`crates/rustyac-physics/src/tyre/brush.rs`, `tyre/mod.rs`, and `tyre/vanilla_tyre.rs`). The inspected `rustyac-physics` crate declares `GPL-3.0-or-later`; its brush and vanilla tyre files also carry SPDX `GPL-3.0-or-later` headers and note their Assetto Corsa provenance. Those source files are therefore not copied into FrasnelliKart.

## Current model

- Peak slip changes gently with normal load.
- Lateral force rises progressively toward the grip peak.
- Force falls smoothly after peak slip, retaining a tunable residual force.
- Longitudinal braking/drive force reduces the lateral force budget through a friction-circle approximation.
- Front and rear axles use their own load, friction and cornering-stiffness inputs.

All numerical values are initial tuning assumptions, not measured tyre data for the Birel kart. Calibrate them against real track tests and tyre measurements before claiming physical accuracy.
