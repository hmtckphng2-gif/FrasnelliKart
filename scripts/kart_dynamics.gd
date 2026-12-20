extends RefCounted

const KartTyreModelScript = preload("res://scripts/kart_tyre_model.gd")

# First-pass planar kart dynamics. Parameters are explicit tuning assumptions,
# not verified factory specifications for the Birel ART N-35 XR ST.

var mass_kg: float = 160.0
var engine_power_w: float = 6200.0 # Nominal peak power target, not a measured dyno curve.
var engine_idle_rpm: float = 1400.0
var engine_governed_rpm: float = 3600.0
var clutch_engage_start_rpm: float = 1850.0
var clutch_engage_full_rpm: float = 2700.0
var drivetrain_ratio: float = 5.2 # Placeholder; calibrate from front/rear sprocket tooth counts.
var drivetrain_efficiency: float = 0.85
var rear_tyre_radius_m: float = 0.14 # Placeholder; measure loaded rolling radius.
var max_drive_force_n: float = 650.0
var max_brake_force_n: float = 1050.0
var max_speed_mps: float = 25.5
var grass_max_speed_mps: float = 12.5
var wheelbase_m: float = 1.04
var rear_track_width_m: float = 1.08
var cg_height_m: float = 0.24
var rear_lateral_load_transfer_fraction: float = 0.72
var rear_jacking_gain: float = 0.42
var rear_axle_scrub_coefficient: float = 0.16
var cg_to_front_m: float = 0.46
var cg_to_rear_m: float = 0.58
var front_weight_fraction: float = 0.42
var front_cornering_stiffness_n_rad: float = 8500.0
var rear_cornering_stiffness_n_rad: float = 10500.0
var asphalt_mu: float = 1.15
var grass_mu: float = 0.62
var max_steer_angle_rad: float = 0.38
var yaw_inertia_kgm2: float = 32.0
var rolling_resistance: float = 0.018
var drag_area_m2: float = 0.72
var air_density_kg_m3: float = 1.225
var reverse_max_mps: float = 6.5
var reverse_power_fraction: float = 0.35

var yaw_rate_rad_s: float = 0.0
var front_slip_angle_rad: float = 0.0
var rear_slip_angle_rad: float = 0.0
var lateral_accel_mps2: float = 0.0
var longitudinal_accel_mps2: float = 0.0
var front_load_n: float = 0.0
var rear_load_n: float = 0.0
var front_lateral_force_n: float = 0.0
var rear_lateral_force_n: float = 0.0
var front_longitudinal_force_n: float = 0.0
var rear_longitudinal_force_n: float = 0.0
var rear_inside_wheel_load_n: float = 0.0
var rear_outside_wheel_load_n: float = 0.0
var rear_axle_scrub_moment_nm: float = 0.0
var engine_rpm: float = 1400.0
var engine_torque_nm: float = 0.0
var clutch_engagement: float = 0.0


func reset() -> void:
    yaw_rate_rad_s = 0.0
    front_slip_angle_rad = 0.0
    rear_slip_angle_rad = 0.0
    lateral_accel_mps2 = 0.0
    longitudinal_accel_mps2 = 0.0
    front_load_n = 0.0
    rear_load_n = 0.0
    front_lateral_force_n = 0.0
    rear_lateral_force_n = 0.0
    front_longitudinal_force_n = 0.0
    rear_longitudinal_force_n = 0.0
    rear_inside_wheel_load_n = 0.0
    rear_outside_wheel_load_n = 0.0
    rear_axle_scrub_moment_nm = 0.0
    engine_rpm = engine_idle_rpm
    engine_torque_nm = 0.0
    clutch_engagement = 0.0


# local_velocity uses Godot local axes: +X is right and -Z is forward.
# throttle_input is signed: +1 accelerator, -1 brake/reverse.
func step(
    delta: float,
    local_velocity: Vector3,
    throttle_input: float,
    steer_input: float,
    debug_rear_grip_reduction: bool,
    off_track: bool,
    grade_accel_mps2: float = 0.0
) -> Dictionary:
    if delta <= 0.0:
        return {
            "local_velocity": local_velocity,
            "yaw_rate": yaw_rate_rad_s,
            "is_drifting": false,
            "speed_mps": Vector2(local_velocity.x, local_velocity.z).length(),
            "lateral_accel_mps2": lateral_accel_mps2,
            "engine_rpm": engine_rpm,
            "engine_torque_nm": engine_torque_nm,
            "clutch_engagement": clutch_engagement,
            "front_slip_angle": front_slip_angle_rad,
            "rear_slip_angle": rear_slip_angle_rad
        }

    var dt: float = minf(delta, 0.05)
    var longitudinal_speed: float = -local_velocity.z
    var lateral_speed_right: float = local_velocity.x
    var lateral_speed_left: float = -lateral_speed_right
    var speed_abs: float = absf(longitudinal_speed)
    var travel_sign: float = 1.0 if longitudinal_speed >= 0.0 else -1.0
    var throttle: float = clampf(throttle_input, -1.0, 1.0)
    var steer: float = clampf(steer_input, -1.0, 1.0)
    var mu: float = grass_mu if off_track else asphalt_mu
    var grade_accel: float = clampf(grade_accel_mps2, -3.5, 3.5)
    var normal_gravity_mps2: float = sqrt(maxf(9.81 * 9.81 - grade_accel * grade_accel, 0.0))
    var total_normal_load_n: float = mass_kg * normal_gravity_mps2

    # GX390 torque curve and centrifugal clutch drive the rear axle.
    var drive_force_n: float = 0.0
    var brake_force_n: float = 0.0
    var reverse_request: float = 0.0
    var wheel_coupled_rpm: float = speed_abs / maxf(rear_tyre_radius_m, 0.01) * drivetrain_ratio * 60.0 / TAU
    if throttle > 0.0:
        if longitudinal_speed < -0.5:
            brake_force_n = throttle * max_brake_force_n
        else:
            var throttle_target_rpm: float = engine_idle_rpm + throttle * (engine_governed_rpm - engine_idle_rpm)
            engine_rpm = clampf(maxf(wheel_coupled_rpm, throttle_target_rpm), engine_idle_rpm, engine_governed_rpm)
            clutch_engagement = _smoothstep(clutch_engage_start_rpm, clutch_engage_full_rpm, engine_rpm)
            engine_torque_nm = _gx390_torque_at_rpm(engine_rpm)
            var power_scale: float = 0.62 if off_track else 1.0
            var wheel_drive_force_n: float = engine_torque_nm * drivetrain_ratio * drivetrain_efficiency / maxf(rear_tyre_radius_m, 0.01)
            drive_force_n = minf(max_drive_force_n, wheel_drive_force_n * power_scale) * throttle * clutch_engagement
    elif throttle < 0.0:
        if longitudinal_speed > 0.5:
            brake_force_n = -throttle * max_brake_force_n
        else:
            reverse_request = -throttle
            drive_force_n = -minf(max_drive_force_n * reverse_power_fraction, engine_power_w * reverse_power_fraction / maxf(speed_abs, 2.5)) * reverse_request
            engine_rpm = engine_idle_rpm + reverse_request * (engine_governed_rpm - engine_idle_rpm) * 0.45
            engine_torque_nm = _gx390_torque_at_rpm(engine_rpm) * reverse_power_fraction
            clutch_engagement = 1.0

    if absf(throttle) < 0.001 or longitudinal_speed > 0.5:
        engine_rpm = clampf(maxf(engine_idle_rpm, wheel_coupled_rpm), engine_idle_rpm, engine_governed_rpm)
        clutch_engagement = _smoothstep(clutch_engage_start_rpm, clutch_engage_full_rpm, wheel_coupled_rpm)
        engine_torque_nm = _gx390_torque_at_rpm(engine_rpm)

    # Rolling resistance and aerodynamic drag oppose motion, not steering.
    var aero_drag_n: float = 0.5 * air_density_kg_m3 * drag_area_m2 * longitudinal_speed * absf(longitudinal_speed)
    var rolling_n: float = rolling_resistance * total_normal_load_n * travel_sign if speed_abs > 0.15 else 0.0
    var brake_direction: float = travel_sign
    # Front and rear axle loads start from the static distribution.
    var front_load_n: float = total_normal_load_n * front_weight_fraction
    var rear_load_n: float = total_normal_load_n * (1.0 - front_weight_fraction)
    var steer_angle: float = steer * max_steer_angle_rad
    if longitudinal_speed < -0.5:
        steer_angle = -steer_angle
    var denominator: float = maxf(absf(longitudinal_speed), 1.0)

    # Standard single-track slip-angle equations, converted to Godot's +X-right axes.
    front_slip_angle_rad = steer_angle - atan2(lateral_speed_left + yaw_rate_rad_s * cg_to_front_m, denominator) * travel_sign
    rear_slip_angle_rad = -atan2(lateral_speed_left - yaw_rate_rad_s * cg_to_rear_m, denominator) * travel_sign

    var rear_mu: float = mu * (0.62 if debug_rear_grip_reduction else 1.0)
    var front_force_left_n: float = 0.0
    var rear_force_left_n: float = 0.0

    # Approximate longitudinal load transfer. Acceleration moves load rearward;
    # braking moves it forward. Keep both axle loads positive and plausible.
    var front_brake_share: float = 0.35
    var front_long_force_n: float = -travel_sign * brake_force_n * front_brake_share
    var rear_long_force_n: float = drive_force_n - travel_sign * brake_force_n * (1.0 - front_brake_share)
    var raw_long_force_n: float = front_long_force_n + rear_long_force_n - aero_drag_n - rolling_n + grade_accel * mass_kg
    var raw_long_accel: float = raw_long_force_n / mass_kg
    var load_transfer_n: float = mass_kg * raw_long_accel * cg_height_m / maxf(wheelbase_m, 0.1)
    front_load_n = clampf(front_load_n - load_transfer_n, total_normal_load_n * 0.15, total_normal_load_n * 0.75)
    rear_load_n = total_normal_load_n - front_load_n

    # A kart's solid rear axle cannot let the rear wheels rotate independently.
    # Approximate rear lateral load transfer and chassis jacking: the inside
    # rear tyre unloads in a corner, which is essential for kart rotation.
    var rear_lateral_transfer_n: float = mass_kg * absf(lateral_accel_mps2) * cg_height_m / maxf(rear_track_width_m, 0.1) * rear_lateral_load_transfer_fraction
    rear_lateral_transfer_n = minf(rear_lateral_transfer_n, rear_load_n * 0.49)
    var inside_base_load_n: float = rear_load_n * 0.5 - rear_lateral_transfer_n
    var outside_base_load_n: float = rear_load_n * 0.5 + rear_lateral_transfer_n
    var jacking_unload_n: float = minf(maxf(inside_base_load_n, 0.0), rear_load_n * rear_jacking_gain * clampf(absf(lateral_accel_mps2) / 7.0, 0.0, 1.0))
    rear_inside_wheel_load_n = maxf(inside_base_load_n - jacking_unload_n, 0.0)
    rear_outside_wheel_load_n = outside_base_load_n + jacking_unload_n
    var rear_effective_load_n: float = rear_inside_wheel_load_n + rear_outside_wheel_load_n

    # Longitudinal force consumes part of each axle's friction budget.
    front_long_force_n = clampf(front_long_force_n, -mu * front_load_n, mu * front_load_n)
    rear_long_force_n = clampf(rear_long_force_n, -rear_mu * rear_effective_load_n, rear_mu * rear_effective_load_n)

    # Load-sensitive slip curve: progressive build-up, a clear peak and a
    # controllable post-peak fall-off, with combined-slip capacity per axle.
    # Resolve each axle into left/right tyres. This lets lateral load transfer
    # change the two tyres' force contribution instead of treating an axle as
    # one perfectly uniform contact patch.
    var front_left_load_n: float = front_load_n * 0.5
    var front_right_load_n: float = front_load_n * 0.5
    var front_left_long_n: float = front_long_force_n * 0.5
    var front_right_long_n: float = front_long_force_n * 0.5
    var front_reference_wheel_load_n: float = mass_kg * 9.81 * front_weight_fraction * 0.5
    var front_wheel_stiffness: float = front_cornering_stiffness_n_rad * 0.5
    front_force_left_n = KartTyreModelScript.lateral_force(
        front_slip_angle_rad, front_wheel_stiffness,
        front_left_load_n, mu, front_left_long_n, front_reference_wheel_load_n
    ) + KartTyreModelScript.lateral_force(
        front_slip_angle_rad, front_wheel_stiffness,
        front_right_load_n, mu, front_right_long_n, front_reference_wheel_load_n
    )

    var rear_inside_long_n: float = rear_long_force_n * rear_inside_wheel_load_n / maxf(rear_effective_load_n, 1.0)
    var rear_outside_long_n: float = rear_long_force_n - rear_inside_long_n
    var rear_reference_wheel_load_n: float = mass_kg * 9.81 * (1.0 - front_weight_fraction) * 0.5
    var rear_wheel_stiffness: float = rear_cornering_stiffness_n_rad * 0.5
    rear_force_left_n = KartTyreModelScript.lateral_force(
        rear_slip_angle_rad, rear_wheel_stiffness,
        rear_inside_wheel_load_n, rear_mu, rear_inside_long_n, rear_reference_wheel_load_n
    ) + KartTyreModelScript.lateral_force(
        rear_slip_angle_rad, rear_wheel_stiffness,
        rear_outside_wheel_load_n, rear_mu, rear_outside_long_n, rear_reference_wheel_load_n
    )

    # Locked-axle scrub: if the inside rear tyre stays loaded, the axle resists
    # yaw. Chassis jacking reduces this resistance as the inside wheel unloads.
    var inside_load_ratio: float = rear_inside_wheel_load_n / maxf(rear_effective_load_n, 1.0)
    var scrub_force_n: float = rear_axle_scrub_coefficient * rear_mu * rear_inside_wheel_load_n * clampf(speed_abs / 8.0, 0.0, 1.5)
    rear_axle_scrub_moment_nm = -signf(yaw_rate_rad_s) * scrub_force_n * rear_track_width_m * 0.5
    rear_axle_scrub_moment_nm *= inside_load_ratio

    var longitudinal_accel: float = (front_long_force_n + rear_long_force_n - aero_drag_n - rolling_n) / mass_kg + grade_accel
    longitudinal_speed += longitudinal_accel * dt
    longitudinal_accel_mps2 = longitudinal_accel
    front_lateral_force_n = front_force_left_n
    rear_lateral_force_n = rear_force_left_n
    front_longitudinal_force_n = front_long_force_n
    rear_longitudinal_force_n = rear_long_force_n
    self.front_load_n = front_load_n
    self.rear_load_n = rear_load_n
    lateral_accel_mps2 = (front_force_left_n + rear_force_left_n) / mass_kg
    # Body-frame lateral dynamics include the yaw/longitudinal coupling term.
    lateral_speed_left += (lateral_accel_mps2 - longitudinal_speed * yaw_rate_rad_s) * dt

    # Yaw moment from the front and rear axle lateral forces.
    var yaw_moment_nm: float = cg_to_front_m * front_force_left_n - cg_to_rear_m * rear_force_left_n + rear_axle_scrub_moment_nm
    var yaw_accel_rad_s2: float = yaw_moment_nm / maxf(yaw_inertia_kgm2, 1.0)
    yaw_rate_rad_s += yaw_accel_rad_s2 * dt
    yaw_rate_rad_s *= exp(-0.18 * dt)
    yaw_rate_rad_s = clampf(yaw_rate_rad_s, -4.5, 4.5)

    # Soft speed limits preserve the existing track/off-track behaviour.
    var speed_limit: float = grass_max_speed_mps if off_track else max_speed_mps
    longitudinal_speed = clampf(longitudinal_speed, -reverse_max_mps, speed_limit)
    if absf(longitudinal_speed) < 0.12 and absf(throttle) < 0.01:
        longitudinal_speed = 0.0
        lateral_speed_left *= exp(-2.0 * dt)
        yaw_rate_rad_s *= exp(-1.5 * dt)

    var speed_mps: float = Vector2(longitudinal_speed, lateral_speed_left).length()
    var is_drifting: bool = absf(rear_slip_angle_rad) > 0.16 or absf(lateral_speed_left) > 2.0
    return {
        "local_velocity": Vector3(-lateral_speed_left, 0.0, -longitudinal_speed),
        "yaw_rate": yaw_rate_rad_s,
        "is_drifting": is_drifting,
        "speed_mps": speed_mps,
        "lateral_accel_mps2": lateral_accel_mps2,
        "longitudinal_accel_mps2": longitudinal_accel_mps2,
        "grade_accel_mps2": grade_accel,
        "front_load_n": front_load_n,
        "rear_load_n": rear_load_n,
        "rear_inside_wheel_load_n": rear_inside_wheel_load_n,
        "rear_outside_wheel_load_n": rear_outside_wheel_load_n,
        "rear_axle_scrub_moment_nm": rear_axle_scrub_moment_nm,
        "engine_rpm": engine_rpm,
        "engine_torque_nm": engine_torque_nm,
        "clutch_engagement": clutch_engagement,
        "front_lateral_force_n": front_lateral_force_n,
        "rear_lateral_force_n": rear_lateral_force_n,
        "front_longitudinal_force_n": front_longitudinal_force_n,
        "rear_longitudinal_force_n": rear_longitudinal_force_n,
        "front_grip_utilization": Vector2(front_longitudinal_force_n, front_lateral_force_n).length() / maxf(mu * front_load_n, 1.0),
        "rear_grip_utilization": Vector2(rear_longitudinal_force_n, rear_lateral_force_n).length() / maxf(rear_mu * rear_effective_load_n, 1.0),
        "front_slip_angle": front_slip_angle_rad,
        "rear_slip_angle": rear_slip_angle_rad
    }


func _gx390_torque_at_rpm(rpm: float) -> float:
    # Approximate smooth torque curve; calibrate against the exact engine variant.
    if rpm <= 1400.0:
        return 15.0
    if rpm <= 2500.0:
        return lerpf(15.0, 18.5, (rpm - 1400.0) / 1100.0)
    return lerpf(18.5, 16.4, clampf((rpm - 2500.0) / 1100.0, 0.0, 1.0))


func _smoothstep(edge0: float, edge1: float, value: float) -> float:
    var t: float = clampf((value - edge0) / maxf(edge1 - edge0, 0.001), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
