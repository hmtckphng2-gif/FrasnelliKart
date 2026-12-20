extends CharacterBody3D

const KartDynamicsScript = preload("res://scripts/kart_dynamics.gd")

# Abstimmung fuer ~8 m Streckenbreite & enge 7,1-m-Haarnadeln (T03 / T15)
@export var max_speed: float = 31.5          # Requested limiter: ~113 km/h
@export var grass_max_speed: float = 13.5
@export var accel_rate: float = 15.0 # Legacy compatibility; new dynamics use engine power.
@export var brake_rate: float = 24.0 # Legacy compatibility; new dynamics use brake force.
@export var reverse_max: float = 6.5
@export var max_turn_rate: float = 2.6       # Legacy compatibility; yaw now comes from tyre forces.
@export var drift_turn_bonus: float = 1.20   # Legacy compatibility; no artificial steering bonus.

@export_group("Wheel / gamepad input")
@export var wheel_device_id: int = -1 # -1 = first connected controller
@export_range(0, 15, 1) var wheel_steering_axis: int = JOY_AXIS_LEFT_X
@export_range(0, 15, 1) var wheel_throttle_axis: int = JOY_AXIS_TRIGGER_RIGHT
@export_range(0, 15, 1) var wheel_brake_axis: int = JOY_AXIS_TRIGGER_LEFT
@export_range(0.0, 0.2, 0.005) var wheel_steering_deadzone: float = 0.025
@export_range(0.25, 3.0, 0.05) var wheel_steering_exponent: float = 1.0
@export_range(-1.0, 1.0, 0.05) var wheel_trigger_rest_value: float = 0.0

var speed_mps: float = 0.0
var lateral_accel_mps2: float = 0.0
var front_slip_angle_rad: float = 0.0
var rear_slip_angle_rad: float = 0.0
var longitudinal_accel_mps2: float = 0.0
var front_load_n: float = 0.0
var rear_load_n: float = 0.0
var rear_inside_wheel_load_n: float = 0.0
var rear_outside_wheel_load_n: float = 0.0
var rear_axle_scrub_moment_nm: float = 0.0
var engine_rpm: float = 1400.0
var engine_torque_nm: float = 0.0
var clutch_engagement: float = 0.0
var throttle_input: float = 0.0
var steer_input: float = 0.0
var _dynamics: Variant = null
var is_drifting: bool = false
var is_off_track: bool = false

var _wheel_fl_pivot: Node3D
var _wheel_fr_pivot: Node3D
var _wheel_spins: Array[Node3D] = []
var _body_visual: Node3D
var _helmet_node: Node3D
var _spawn_pos: Vector3 = Vector3.ZERO
var _spawn_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var _spawn_up: Vector3 = Vector3.UP
var _heading_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var min_world_y: float = -10.0
var _steer_visual: float = 0.0


func _ready() -> void:
	floor_snap_length = 0.55
	floor_max_angle = deg_to_rad(48.0)
	_dynamics = KartDynamicsScript.new()
	_dynamics.max_speed_mps = max_speed
	_dynamics.grass_max_speed_mps = grass_max_speed
	_dynamics.reverse_max_mps = reverse_max
	_build_collision()
	_build_visual_kart()


func set_spawn(pos: Vector3, forward_dir: Vector3, surface_up: Vector3 = Vector3.UP) -> void:
	_spawn_up = surface_up.normalized() if surface_up.length_squared() > 0.0001 else Vector3.UP
	var fwd: Vector3 = forward_dir - _spawn_up * forward_dir.dot(_spawn_up)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0.0, 0.0, -1.0)
	_spawn_forward = fwd.normalized()
	_spawn_pos = pos + _spawn_up * 0.1
	reset_kart()


func reset_kart() -> void:
	global_position = _spawn_pos
	_heading_forward = _spawn_forward
	_align_to_surface(_spawn_up)
	velocity = Vector3.ZERO
	speed_mps = 0.0
	is_drifting = false
	if _dynamics != null:
		_dynamics.reset()


func _build_collision() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.25, 0.75, 1.85)
	col.shape = shape
	col.position = Vector3(0.0, 0.42, 0.0)
	add_child(col)


func _build_visual_kart() -> void:
	_body_visual = Node3D.new()
	_body_visual.name = "KartVisual"
	add_child(_body_visual)

	var mat_red: StandardMaterial3D = StandardMaterial3D.new()
	mat_red.albedo_color = Color(0.84, 0.14, 0.14)
	mat_red.roughness = 0.35

	var mat_white: StandardMaterial3D = StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.95, 0.95, 0.95)
	mat_white.roughness = 0.35

	var mat_dark: StandardMaterial3D = StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.14, 0.15, 0.18)
	mat_dark.roughness = 0.8

	var mat_metal: StandardMaterial3D = StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.66, 0.69, 0.72)
	mat_metal.metallic = 0.75
	mat_metal.roughness = 0.35

	var mat_tire: StandardMaterial3D = StandardMaterial3D.new()
	mat_tire.albedo_color = Color(0.08, 0.08, 0.09)
	mat_tire.roughness = 0.92

	var mat_helmet: StandardMaterial3D = StandardMaterial3D.new()
	mat_helmet.albedo_color = Color(0.12, 0.42, 0.92)
	mat_helmet.roughness = 0.25

	# Chassis-Bodenplatte
	_add_box(_body_visual, Vector3(0.92, 0.08, 1.72), Vector3(0.0, 0.16, 0.0), mat_dark)
	# Seitenkaesten (rot mit weissem Streifen)
	_add_box(_body_visual, Vector3(0.24, 0.22, 0.95), Vector3(-0.54, 0.27, 0.08), mat_red)
	_add_box(_body_visual, Vector3(0.24, 0.22, 0.95), Vector3(0.54, 0.27, 0.08), mat_red)
	_add_box(_body_visual, Vector3(0.25, 0.06, 0.90), Vector3(-0.54, 0.30, 0.08), mat_white)
	_add_box(_body_visual, Vector3(0.25, 0.06, 0.90), Vector3(0.54, 0.30, 0.08), mat_white)
	# Frontspoiler & Nase (-Z ist vorne)
	_add_box(_body_visual, Vector3(1.12, 0.14, 0.22), Vector3(0.0, 0.20, -0.84), mat_red)
	_add_box(_body_visual, Vector3(0.46, 0.22, 0.56), Vector3(0.0, 0.30, -0.58), mat_white)
	# Heckstossstange & Motorblock
	_add_box(_body_visual, Vector3(1.12, 0.16, 0.14), Vector3(0.0, 0.24, 0.86), mat_dark)
	_add_box(_body_visual, Vector3(0.30, 0.28, 0.36), Vector3(0.30, 0.34, 0.48), mat_metal)
	# Sitz
	_add_box(_body_visual, Vector3(0.48, 0.10, 0.46), Vector3(0.0, 0.25, 0.18), mat_dark)
	_add_box(_body_visual, Vector3(0.46, 0.42, 0.10), Vector3(0.0, 0.44, 0.42), mat_dark)
	# Lenksaeule & Lenkrad
	var wheel_ring: MeshInstance3D = _add_box(_body_visual, Vector3(0.30, 0.22, 0.06), Vector3(0.0, 0.52, -0.28), mat_dark)
	wheel_ring.rotation_degrees = Vector3(-28.0, 0.0, 0.0)

	# Fahrer (stilisierter Koerper + blauer Rennhelm)
	_add_box(_body_visual, Vector3(0.40, 0.42, 0.26), Vector3(0.0, 0.56, 0.22), mat_white)
	_helmet_node = Node3D.new()
	_helmet_node.position = Vector3(0.0, 0.92, 0.20)
	_body_visual.add_child(_helmet_node)
	var helm: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.17
	sph.height = 0.34
	sph.radial_segments = 12
	sph.rings = 8
	helm.mesh = sph
	helm.material_override = mat_helmet
	_helmet_node.add_child(helm)
	_add_box(_helmet_node, Vector3(0.24, 0.09, 0.12), Vector3(0.0, 0.02, -0.13), mat_dark)

	# 4 Slick-Reifen (vorne lenkbar, alle rollend)
	_wheel_fl_pivot = _create_wheel(Vector3(-0.62, 0.17, -0.58), 0.17, 0.16, mat_tire, mat_metal)
	_wheel_fr_pivot = _create_wheel(Vector3(0.62, 0.17, -0.58), 0.17, 0.16, mat_tire, mat_metal)
	_create_wheel(Vector3(-0.66, 0.20, 0.56), 0.20, 0.24, mat_tire, mat_metal)
	_create_wheel(Vector3(0.66, 0.20, 0.56), 0.20, 0.24, mat_tire, mat_metal)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _create_wheel(pos: Vector3, radius: float, width: float, mat_tire: Material, mat_rim: Material) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = pos
	add_child(pivot)

	var spin: Node3D = Node3D.new()
	pivot.add_child(spin)
	_wheel_spins.append(spin)

	var tire: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = width
	cyl.radial_segments = 14
	tire.mesh = cyl
	tire.material_override = mat_tire
	tire.rotation.z = PI * 0.5
	spin.add_child(tire)

	var rim: MeshInstance3D = MeshInstance3D.new()
	var rcyl: CylinderMesh = CylinderMesh.new()
	rcyl.top_radius = radius * 0.52
	rcyl.bottom_radius = radius * 0.52
	rcyl.height = width + 0.02
	rcyl.radial_segments = 10
	rim.mesh = rcyl
	rim.material_override = mat_rim
	rim.rotation.z = PI * 0.5
	spin.add_child(rim)

	return pivot


func _physics_process(delta: float) -> void:
	# Preserve the existing keyboard controls while keeping input separate from physics.
	var throttle: float = 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle -= 1.0

	var steer: float = 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer += 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer -= 1.0

	var wheel_input: Dictionary = _read_wheel_inputs()
	if bool(wheel_input.get("connected", false)):
		steer = clampf(steer + float(wheel_input["steer"]), -1.0, 1.0)
		var wheel_throttle: float = float(wheel_input["throttle"])
		var wheel_brake: float = float(wheel_input["brake"])
		if wheel_throttle > 0.01 or wheel_brake > 0.01:
			throttle = wheel_throttle if wheel_throttle >= wheel_brake else -wheel_brake

	# Space remains an optional debug aid; normal training should be done without it.
	throttle_input = throttle
	steer_input = steer
	var debug_rear_grip_reduction: bool = Input.is_key_pressed(KEY_SPACE)
	var surface_normal: Vector3 = get_floor_normal() if is_on_floor() else Vector3.UP
	var forward_on_surface: Vector3 = -global_transform.basis.z
	if is_on_floor():
		forward_on_surface = (forward_on_surface - surface_normal * forward_on_surface.dot(surface_normal)).normalized()
	var grade_accel_mps2: float = Vector3.DOWN.dot(forward_on_surface) * 9.81 if is_on_floor() else 0.0
	var local_velocity: Vector3 = global_transform.basis.inverse() * velocity
	var state: Dictionary = _dynamics.step(
		delta,
		local_velocity,
		throttle,
		steer,
		debug_rear_grip_reduction,
		is_off_track,
		grade_accel_mps2
	)

	var current_forward: Vector3 = -global_transform.basis.z
	var yaw_delta: float = float(state["yaw_rate"]) * minf(delta, 0.05)
	_heading_forward = current_forward.rotated(surface_normal.normalized(), yaw_delta)
	_align_to_surface(surface_normal)
	var updated_local_velocity: Vector3 = state["local_velocity"]
	var updated_world_velocity: Vector3 = global_transform.basis * updated_local_velocity
	velocity = updated_world_velocity
	if not is_on_floor():
		velocity += Vector3.DOWN * 25.0 * delta
	move_and_slide()
	if is_on_floor():
		_align_to_surface(get_floor_normal())

	speed_mps = float(state["speed_mps"])
	is_drifting = bool(state["is_drifting"])
	lateral_accel_mps2 = float(state["lateral_accel_mps2"])
	front_slip_angle_rad = float(state["front_slip_angle"])
	rear_slip_angle_rad = float(state["rear_slip_angle"])
	longitudinal_accel_mps2 = float(state["longitudinal_accel_mps2"])
	front_load_n = float(state["front_load_n"])
	rear_load_n = float(state["rear_load_n"])
	rear_inside_wheel_load_n = float(state["rear_inside_wheel_load_n"])
	rear_outside_wheel_load_n = float(state["rear_outside_wheel_load_n"])
	rear_axle_scrub_moment_nm = float(state["rear_axle_scrub_moment_nm"])
	engine_rpm = float(state["engine_rpm"])
	engine_torque_nm = float(state["engine_torque_nm"])
	clutch_engagement = float(state["clutch_engagement"])

	if global_position.y < min_world_y:
		global_position.y = min_world_y
		velocity.y = 0.0

	# Visual steering and wheel rotation remain independent of the physics model.
	_steer_visual = lerpf(_steer_visual, steer * 0.42, clampf(delta * 12.0, 0.0, 1.0))
	if _wheel_fl_pivot != null:
		_wheel_fl_pivot.rotation.y = _steer_visual
	if _wheel_fr_pivot != null:
		_wheel_fr_pivot.rotation.y = _steer_visual

	var longitudinal_speed: float = -updated_local_velocity.z
	var spin_delta: float = -longitudinal_speed * delta / 0.18
	for sp in _wheel_spins:
		sp.rotation.x += spin_delta

	var steer_factor: float = clampf(speed_mps / 4.2, 0.0, 1.0)
	if _helmet_node != null:
		_helmet_node.rotation.z = lerpf(_helmet_node.rotation.z, steer * 0.22, clampf(delta * 8.0, 0.0, 1.0))
	if _body_visual != null:
		_body_visual.rotation.z = lerpf(_body_visual.rotation.z, steer * 0.04 * steer_factor, clampf(delta * 10.0, 0.0, 1.0))


func _align_to_surface(surface_normal: Vector3) -> void:
	var up: Vector3 = surface_normal.normalized()
	if up.length_squared() < 0.5:
		up = Vector3.UP
	var forward: Vector3 = _heading_forward - up * _heading_forward.dot(up)
	if forward.length_squared() < 0.0001:
		var current_forward: Vector3 = -global_transform.basis.z
		forward = current_forward - up * current_forward.dot(up)
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD - up * Vector3.FORWARD.dot(up)
	forward = forward.normalized()
	var right: Vector3 = forward.cross(up).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	up = right.cross(forward).normalized()
	_heading_forward = forward
	var xf: Transform3D = global_transform
	xf.basis = Basis(right, up, -forward).orthonormalized()
	global_transform = xf


func _read_wheel_inputs() -> Dictionary:
	var devices: Array[int] = Input.get_connected_joypads()
	if devices.is_empty():
		return {"connected": false, "steer": 0.0, "throttle": 0.0, "brake": 0.0}
	var device_id: int = wheel_device_id
	if device_id < 0 or not devices.has(device_id):
		device_id = devices[0]
	var raw_steer: float = Input.get_joy_axis(device_id, wheel_steering_axis)
	var steer_abs: float = absf(raw_steer)
	var steer_value: float = 0.0
	if steer_abs > wheel_steering_deadzone:
		var scaled_steer: float = (steer_abs - wheel_steering_deadzone) / maxf(1.0 - wheel_steering_deadzone, 0.001)
		steer_value = -signf(raw_steer) * pow(scaled_steer, wheel_steering_exponent)
	var raw_throttle: float = Input.get_joy_axis(device_id, wheel_throttle_axis)
	var raw_brake: float = Input.get_joy_axis(device_id, wheel_brake_axis)
	return {
		"connected": true,
		"steer": clampf(steer_value, -1.0, 1.0),
		"throttle": _normalize_trigger_axis(raw_throttle),
		"brake": _normalize_trigger_axis(raw_brake)
	}


func _normalize_trigger_axis(raw_value: float) -> float:
	return clampf((raw_value - wheel_trigger_rest_value) / maxf(1.0 - wheel_trigger_rest_value, 0.001), 0.0, 1.0)


func get_telemetry() -> Dictionary:
	return {
		"speed_mps": speed_mps,
		"speed_kph": speed_mps * 3.6,
		"longitudinal_accel_mps2": longitudinal_accel_mps2,
		"lateral_accel_mps2": lateral_accel_mps2,
		"lateral_g": lateral_accel_mps2 / 9.81,
		"front_slip_angle_rad": front_slip_angle_rad,
		"rear_slip_angle_rad": rear_slip_angle_rad,
		"front_load_n": front_load_n,
		"rear_load_n": rear_load_n,
		"rear_inside_wheel_load_n": rear_inside_wheel_load_n,
		"rear_outside_wheel_load_n": rear_outside_wheel_load_n,
		"rear_axle_scrub_moment_nm": rear_axle_scrub_moment_nm,
		"engine_rpm": engine_rpm,
		"engine_torque_nm": engine_torque_nm,
		"clutch_engagement": clutch_engagement,
		"throttle": throttle_input,
		"steering": steer_input,
		"yaw_rate_rad_s": _dynamics.yaw_rate_rad_s if _dynamics != null else 0.0,
		"is_drifting": is_drifting,
		"is_off_track": is_off_track
	}
