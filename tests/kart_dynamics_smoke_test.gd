extends SceneTree

const KartDynamicsScript = preload("res://scripts/kart_dynamics.gd")
const KartTyreModelScript = preload("res://scripts/kart_tyre_model.gd")


func _initialize() -> void:
    _test_acceleration_and_coast()
    _test_braking()
    _test_steering_response()
    _test_combined_tyre_grip()
    _test_longitudinal_load_transfer()
    _test_solid_rear_axle_unloading()
    _test_engine_and_clutch()
    _test_track_grade_acceleration()
    _test_tyre_curve_and_combined_slip()
    _test_reverse_and_grip_telemetry()
    print("Kart dynamics smoke tests passed.")
    quit(0)


func _test_acceleration_and_coast() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3.ZERO
    var state: Dictionary = {}
    for _i in range(240):
        state = dynamics.step(1.0 / 120.0, local_velocity, 1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    var accelerated_speed: float = float(state["speed_mps"])
    assert(accelerated_speed > 3.0, "Kart should accelerate from rest.")
    for _i in range(240):
        state = dynamics.step(1.0 / 120.0, local_velocity, 0.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["speed_mps"]) < accelerated_speed, "Kart should slow down while coasting.")


func _test_braking() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -12.0)
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, -1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["speed_mps"]) < 12.0, "Brake input should reduce forward speed.")


func _test_steering_response() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -10.0)
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, 0.0, 0.25, false, false)
        local_velocity = state["local_velocity"]
    assert(absf(float(state["yaw_rate"])) > 0.01, "Steering should create a yaw response.")
    assert(absf(float(state["front_slip_angle"])) > 0.001, "Front tyre slip should respond to steering.")


func _test_combined_tyre_grip() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -12.0)
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, 1.0, 0.8, false, false)
        local_velocity = state["local_velocity"]
    var front_force: Vector2 = Vector2(float(state["front_longitudinal_force_n"]), float(state["front_lateral_force_n"]))
    var rear_force: Vector2 = Vector2(float(state["rear_longitudinal_force_n"]), float(state["rear_lateral_force_n"]))
    var front_limit: float = 1.15 * float(state["front_load_n"])
    var rear_limit: float = 1.15 * float(state["rear_load_n"])
    assert(front_force.length() <= front_limit + 0.1, "Front axle must remain inside its friction circle.")
    assert(rear_force.length() <= rear_limit + 0.1, "Rear axle must remain inside its friction circle.")
    assert(float(state["front_grip_utilization"]) <= 1.001, "Front grip utilisation must stay inside the friction circle.")
    assert(float(state["rear_grip_utilization"]) <= 1.001, "Rear grip utilisation must stay inside the friction circle.")


func _test_longitudinal_load_transfer() -> void:
    var accelerating: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3.ZERO
    var state: Dictionary = {}
    for _i in range(120):
        state = accelerating.step(1.0 / 120.0, local_velocity, 1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    var front_load_accel: float = float(state["front_load_n"])
    assert(front_load_accel < 160.0 * 9.81 * 0.42, "Acceleration should transfer load rearward.")

    var braking: Variant = KartDynamicsScript.new()
    local_velocity = Vector3(0.0, 0.0, -10.0)
    for _i in range(12):
        state = braking.step(1.0 / 120.0, local_velocity, -1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["front_load_n"]) > 160.0 * 9.81 * 0.42, "Braking should transfer load forward.")


func _test_solid_rear_axle_unloading() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -10.0)
    var state: Dictionary = {}
    for _i in range(180):
        state = dynamics.step(1.0 / 120.0, local_velocity, 0.0, 0.45, false, false)
        local_velocity = state["local_velocity"]
    var inside_load: float = float(state["rear_inside_wheel_load_n"])
    var outside_load: float = float(state["rear_outside_wheel_load_n"])
    var rear_axle_load: float = float(state["rear_load_n"])
    assert(outside_load > inside_load, "Cornering should unload the inside rear tyre.")
    assert(absf((inside_load + outside_load) - rear_axle_load) < 0.5, "Rear wheel loads should sum to rear axle load.")
    assert(state.has("rear_axle_scrub_moment_nm"), "Locked axle scrub moment should be available for telemetry.")


func _test_engine_and_clutch() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var state: Dictionary = dynamics.step(1.0 / 120.0, Vector3.ZERO, 0.0, 0.0, false, false)
    assert(absf(float(state["engine_rpm"]) - 1400.0) < 1.0, "Engine should idle at rest.")
    assert(float(state["clutch_engagement"]) < 0.01, "Centrifugal clutch should be disengaged at idle.")

    var local_velocity: Vector3 = Vector3.ZERO
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, 1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["engine_rpm"]) >= 2700.0, "Full throttle should bring the engine into its governed range.")
    assert(float(state["clutch_engagement"]) > 0.99, "Clutch should engage above its full engagement RPM.")
    assert(float(state["engine_torque_nm"]) > 0.0, "Engine torque should be available to telemetry.")


func _test_track_grade_acceleration() -> void:
    var flat_speed: float = _speed_after_grade(0.0)
    var uphill_speed: float = _speed_after_grade(-1.2)
    var downhill_speed: float = _speed_after_grade(1.2)
    assert(downhill_speed > flat_speed, "Downhill gravity should increase forward speed.")
    assert(uphill_speed < flat_speed, "Uphill gravity should reduce forward speed.")


func _speed_after_grade(grade_accel_mps2: float) -> float:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -8.0)
    var state: Dictionary = {}
    for _i in range(60):
        state = dynamics.step(1.0 / 60.0, local_velocity, 0.0, 0.0, false, false, grade_accel_mps2)
        local_velocity = state["local_velocity"]
    return -local_velocity.z


func _test_tyre_curve_and_combined_slip() -> void:
    var low_slip: float = KartTyreModelScript.lateral_force(0.035, 8500.0, 650.0, 1.15, 0.0, 650.0)
    var peak_slip: float = KartTyreModelScript.lateral_force(0.088, 8500.0, 650.0, 1.15, 0.0, 650.0)
    var post_peak: float = KartTyreModelScript.lateral_force(0.30, 8500.0, 650.0, 1.15, 0.0, 650.0)
    assert(low_slip > 0.0 and peak_slip > low_slip, "Tyre force should build with slip angle.")
    assert(post_peak < peak_slip and post_peak > 0.0, "Tyre force should fall progressively after peak slip.")
    var braking_corner_force: float = KartTyreModelScript.lateral_force(0.088, 8500.0, 650.0, 1.15, 500.0, 650.0)
    assert(braking_corner_force < peak_slip, "Longitudinal braking should reduce available lateral grip.")
    var reversed_force: float = KartTyreModelScript.lateral_force(-0.08, 8500.0, 650.0, 1.15, 0.0, 650.0)
    assert(reversed_force < 0.0, "Tyre lateral force must reverse with slip direction.")


func _test_reverse_and_grip_telemetry() -> void:
    var dynamics: Variant = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3.ZERO
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, -1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(local_velocity.z > 0.1, "Negative throttle from rest should engage reverse.")
    var reverse_speed: float = float(state["speed_mps"])
    for _i in range(60):
        state = dynamics.step(1.0 / 120.0, local_velocity, 1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["speed_mps"]) < reverse_speed, "Positive throttle while reversing should brake the kart.")
    assert(float(state["front_grip_utilization"]) >= 0.0, "Front grip telemetry should be non-negative.")
    assert(float(state["rear_grip_utilization"]) >= 0.0, "Rear grip telemetry should be non-negative.")
