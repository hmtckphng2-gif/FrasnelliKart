# FrasnelliKart session telemetry

The simulator writes `user://telemetry_latest.csv` when the main scene starts. The file is overwritten at the start of each application session and sampled at approximately 10 Hz. Rows are flushed every ten samples and again when the main node exits.

## Columns

- `elapsed_s`: seconds since this application session started recording.
- `lap`, `lap_time_s`: current lap number and live lap timer.
- `track_s_m`: distance along the generated track centreline at the closest sampled track point. This is a sampled track coordinate, not GPS.
- `speed_kph`, `throttle`, `steering`: vehicle speed and normalized driver inputs. Inputs range from -1 to +1.
- `longitudinal_accel_mps2`, `lateral_accel_mps2`, `lateral_g`, `yaw_rate_rad_s`: planar vehicle response.
- `engine_rpm`, `engine_torque_nm`, `clutch_engagement`: estimated engine/drivetrain state from the current approximate model.
- `front_slip_rad`, `rear_slip_rad`: modelled axle slip angles in radians.
- `off_track`: 1 when the current track-position check marks the kart off track, otherwise 0.

## Notes and limitations

The logger records the current simulation model; it does not make the physics more accurate by itself. Track position is taken from the existing nearest-point lookup and can jump between samples in tight sections. Engine torque, RPM, grip, and axle parameters remain provisional until measured against the actual Birel ART N-35 XR ST / GX390 kart. The CSV can be opened in Excel, LibreOffice, or a Python data-analysis workflow for lap overlays and consistency analysis.

The file is stored in Godot's per-project user data directory. In Godot, use **Project > Open User Data Folder** to locate it.
