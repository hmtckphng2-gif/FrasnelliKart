extends CharacterBody3D

# Abstimmung fuer ~8 m Streckenbreite & enge 7,1-m-Haarnadeln (T03 / T15)
@export var max_speed: float = 25.5          # ~92 km/h
@export var grass_max_speed: float = 12.5
@export var accel_rate: float = 15.0
@export var brake_rate: float = 24.0
@export var reverse_max: float = 6.5
@export var max_turn_rate: float = 2.6       # rad/s (fuer Haarnadeln T03/T15)
@export var drift_turn_bonus: float = 1.20   # progressiveres Drift-Verhalten

var speed_mps: float = 0.0
var is_drifting: bool = false
var is_off_track: bool = false

var _wheel_fl_pivot: Node3D
var _wheel_fr_pivot: Node3D
var _wheel_spins: Array[Node3D] = []
var _body_visual: Node3D
var _helmet_node: Node3D
var _spawn_pos: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0
var _steer_visual: float = 0.0


func _ready() -> void:
	_build_collision()
	_build_visual_kart()


func set_spawn(pos: Vector3, forward_dir: Vector3) -> void:
	var fwd: Vector3 = forward_dir
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.RIGHT
	fwd = fwd.normalized()
	_spawn_pos = pos + Vector3.UP * 0.1
	_spawn_yaw = atan2(-fwd.x, -fwd.z)
	reset_kart()


func reset_kart() -> void:
	global_position = _spawn_pos
	rotation = Vector3(0.0, _spawn_yaw, 0.0)
	velocity = Vector3.ZERO
	speed_mps = 0.0
	is_drifting = false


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
	# Tastenabfrage funktioniert direkt auf QWERTZ, QWERTY & Pfeiltasten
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

	var handbrake: bool = Input.is_key_pressed(KEY_SPACE)

	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var fwd_speed: float = horiz.dot(forward)
	var lat_speed: float = horiz.dot(right)

	var active_max: float = grass_max_speed if is_off_track else max_speed

	# Gas / Bremse / Rueckwaertsgang
	if throttle > 0.0:
		var drag_mult: float = 0.55 if is_off_track else 1.0
		fwd_speed += accel_rate * throttle * drag_mult * delta
	elif throttle < 0.0:
		if fwd_speed > 0.5:
			fwd_speed = maxf(0.0, fwd_speed - brake_rate * delta)
		else:
			fwd_speed -= accel_rate * 0.55 * delta
	else:
		var coast_drag: float = 6.5 if is_off_track else 2.6
		fwd_speed = move_toward(fwd_speed, 0.0, coast_drag * delta)

	if handbrake and fwd_speed > 6.0:
		fwd_speed = move_toward(fwd_speed, fwd_speed * 0.85, 5.5 * delta)

	fwd_speed = clampf(fwd_speed, -reverse_max, active_max)

	# Drift-Status fuer enge Haarnadeln
	is_drifting = (handbrake and absf(steer) > 0.1 and fwd_speed > 7.0) or (absf(lat_speed) > 4.2 and fwd_speed > 10.0)

	# Geschwindigkeitsabhaengige Lenkung
	var speed_abs: float = absf(fwd_speed)
	var steer_factor: float = clampf(speed_abs / 4.2, 0.0, 1.0)
	var high_speed_soften: float = lerpf(1.0, 0.68, clampf((speed_abs - 12.0) / 14.0, 0.0, 1.0))
	var dir_sign: float = 1.0 if fwd_speed >= -0.05 else -1.0
	var turn_mult: float = drift_turn_bonus if (handbrake and fwd_speed > 6.0) else 1.0
	var yaw_delta: float = steer * max_turn_rate * steer_factor * high_speed_soften * turn_mult * dir_sign * delta
	rotate_y(yaw_delta)

	# Neue Achsen nach Rotation
	forward = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	right = global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	# Hoher Seitenhalt normal, weiches Rutschen beim Driften
	var grip: float = 3.4 if (handbrake or is_drifting) else (5.5 if is_off_track else 10.5)
	lat_speed *= exp(-grip * delta)

	var new_horiz: Vector3 = forward * fwd_speed + right * lat_speed
	velocity.x = new_horiz.x
	velocity.z = new_horiz.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 25.0 * delta

	move_and_slide()

	# Nach Wandkontakt Geschwindigkeit aktualisieren, damit es nicht haengt
	speed_mps = Vector2(velocity.x, velocity.z).length()

	# Bodenhoehe stabil halten
	if global_position.y < 0.0:
		global_position.y = 0.0

	# Visuelle Animation (Lenkraeder, Reifenrollen, leichtes Lehnen des Fahrers)
	_steer_visual = lerpf(_steer_visual, steer * 0.42, clampf(delta * 12.0, 0.0, 1.0))
	if _wheel_fl_pivot != null:
		_wheel_fl_pivot.rotation.y = _steer_visual
	if _wheel_fr_pivot != null:
		_wheel_fr_pivot.rotation.y = _steer_visual

	var spin_delta: float = -fwd_speed * delta / 0.18
	for sp in _wheel_spins:
		sp.rotation.x += spin_delta

	if _helmet_node != null:
		_helmet_node.rotation.z = lerpf(_helmet_node.rotation.z, steer * 0.22, clampf(delta * 8.0, 0.0, 1.0))
	if _body_visual != null:
		_body_visual.rotation.z = lerpf(_body_visual.rotation.z, steer * 0.04 * steer_factor, clampf(delta * 10.0, 0.0, 1.0))
