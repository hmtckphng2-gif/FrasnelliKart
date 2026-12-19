extends SceneTree

const KartDynamicsScript = preload("res://scripts/kart_dynamics.gd")


func _initialize() -> void:
    _test_acceleration_and_coast()
    _test_braking()
    _test_steering_response()
    print("Kart dynamics smoke tests passed.")
    quit(0)


func _test_acceleration_and_coast() -> void:
    var dynamics: RefCounted = KartDynamicsScript.new()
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
    var dynamics: RefCounted = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -12.0)
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, -1.0, 0.0, false, false)
        local_velocity = state["local_velocity"]
    assert(float(state["speed_mps"]) < 12.0, "Brake input should reduce forward speed.")


func _test_steering_response() -> void:
    var dynamics: RefCounted = KartDynamicsScript.new()
    var local_velocity: Vector3 = Vector3(0.0, 0.0, -10.0)
    var state: Dictionary = {}
    for _i in range(120):
        state = dynamics.step(1.0 / 120.0, local_velocity, 0.0, 0.25, false, false)
        local_velocity = state["local_velocity"]
    assert(absf(float(state["yaw_rate"])) > 0.01, "Steering should create a yaw response.")
    assert(absf(float(state["front_slip_angle"])) > 0.001, "Front tyre slip should respond to steering.")
