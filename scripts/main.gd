extends Node3D

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _track: Node3D = $TrackGenerator
@onready var _kart: CharacterBody3D = $Kart
@onready var _cam: Camera3D = $ChaseCamera
@onready var _hud: CanvasLayer = $HUD

var _engine_audio: AudioStreamPlayer3D
var _minimap: Control
var _lbl_status: Label
var _lbl_speed: Label
var _lbl_speed_racer: Label
var _lbl_sector: Label
var _lbl_lap: Label
var _lbl_time: Label
var _lbl_best: Label
var _lbl_warn: Label

const CAM_MODES: int = 3

var _cam_mode: int = 0
var _closest_idx: int = 0
var _max_idx_reached: int = 0
var _current_sector_idx: int = -1
var _lap_num: int = 1
var _lap_time: float = 0.0
var _best_lap: float = -1.0
var _last_lap: float = -1.0
var _lap_started: bool = false
var _telemetry_file: FileAccess = null
var _telemetry_accumulator: float = 0.0
var _telemetry_sample_interval: float = 0.1
var _telemetry_sample_count: int = 0
var _telemetry_elapsed_s: float = 0.0
var _r_was_pressed: bool = false
var _c_was_pressed: bool = false


func _ready() -> void:
	_setup_cinematic_sun()
	_setup_sky_environment()
	_track.call("build_track")

	var pts: Array[Vector3] = _track.get("points")
	var tans: Array[Vector3] = _track.get("tangents")
	var track_ups: Array[Vector3] = _track.get("ups")
	_kart.set("min_world_y", float(_track.get("min_elevation_y")) - 10.0)
	if pts.size() > 0:
		var start_pos: Vector3 = pts[0] - tans[0] * 3.5
		var start_up: Vector3 = track_ups[0] if track_ups.size() > 0 else Vector3.UP
		_kart.call("set_spawn", start_pos, tans[0], start_up)
		var init_info: Dictionary = _track.call("find_closest_index", start_pos, 0)
		_closest_idx = int(init_info["idx"])

	_setup_engine_audio()
	_build_hud()
	_open_telemetry_log()
	if _minimap != null:
		_minimap.call("setup", pts)
	_snap_camera()


func _setup_engine_audio() -> void:
	var audio_path: String = "res://res/audio/kart_engine.ogg"
	if not ResourceLoader.exists(audio_path):
		audio_path = "res://audio/kart_engine.ogg"
	if not ResourceLoader.exists(audio_path):
		return

	var res: Resource = load(audio_path)
	if res is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = res as AudioStreamOggVorbis
		ogg.loop = true
	if res is AudioStream:
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.name = "KartSound"
		_engine_audio.stream = res as AudioStream
		_engine_audio.volume_db = -12.0
		_engine_audio.max_db = -6.0
		_engine_audio.unit_size = 12.0
		_kart.add_child(_engine_audio)
		_engine_audio.play()


func _setup_sky_environment() -> void:
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	# Neutral daylight: more like an outdoor kart circuit than the previous orange sunset.
	sky_mat.sky_top_color = Color(0.19, 0.39, 0.66)
	sky_mat.sky_horizon_color = Color(0.62, 0.72, 0.79)
	sky_mat.ground_bottom_color = Color(0.16, 0.20, 0.14)
	sky_mat.ground_horizon_color = Color(0.48, 0.53, 0.48)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.82
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.75)
	env.fog_light_energy = 0.72
	env.fog_density = 0.00032
	env.fog_sky_affect = 0.12
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	# High-end Forward+ post-processing. These effects intentionally favour
	# image quality over frame rate; use the editor's renderer settings to step
	# down if the integrated GPU runs out of headroom.
	env.ssao_enabled = true
	env.ssao_radius = 2.2
	env.ssao_intensity = 1.65
	env.ssao_power = 1.35
	env.ssil_enabled = true
	env.ssil_radius = 5.0
	env.ssil_intensity = 0.75
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.06
	env.glow_strength = 0.55
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0012
	env.volumetric_fog_albedo = Color(0.72, 0.78, 0.84)
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_detail_spread = 2.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	_world_env.environment = env


func _setup_cinematic_sun() -> void:
	# Four cascaded shadow splits keep the kart and nearby track crisp while
	# preserving long-range shadows across the circuit.
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_max_distance = 180.0
	_sun.directional_shadow_blend_splits = true
	_sun.shadow_bias = 0.035
	_sun.shadow_normal_bias = 1.25
	_sun.light_angular_distance = 0.35
	_sun.light_energy = 1.25
	_sun.light_color = Color(1.0, 0.97, 0.92)


func _make_panel(pos: Vector2, anchor_preset: int) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.11, 0.72)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(anchor_preset)
	panel.position = pos
	return panel


func _make_label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _build_hud() -> void:
	# Oben links: Strecken-Status
	var is_real: bool = bool(_track.get("is_real_frasnelli"))
	var title: String = str(_track.get("track_title"))
	var p_status: PanelContainer = _make_panel(Vector2(18, 18), Control.PRESET_TOP_LEFT)
	var status_col: Color = Color(0.42, 0.92, 0.56) if is_real else Color(1.0, 0.80, 0.36)
	_lbl_status = _make_label(title, 15, status_col)
	p_status.add_child(_lbl_status)
	_hud.add_child(p_status)

	# Oben rechts: Rundenzeit
	var p_time: PanelContainer = _make_panel(Vector2.ZERO, Control.PRESET_TOP_RIGHT)
	p_time.offset_left = -230
	p_time.offset_top = 18
	p_time.offset_right = -18
	p_time.offset_bottom = 118
	var vb: VBoxContainer = VBoxContainer.new()
	_lbl_lap = _make_label("Runde 1", 16, Color(0.92, 0.94, 0.98))
	_lbl_time = _make_label("00:00.00", 26, Color.WHITE)
	_lbl_best = _make_label("Beste: --:--.--", 14, Color(0.75, 0.82, 0.90))
	vb.add_child(_lbl_lap)
	vb.add_child(_lbl_time)
	vb.add_child(_lbl_best)
	p_time.add_child(vb)
	_hud.add_child(p_time)

	# Unten links: Geschwindigkeit, Sektor, Tempo-Hinweis & Steuerung
	var p_spd: PanelContainer = _make_panel(Vector2.ZERO, Control.PRESET_BOTTOM_LEFT)
	p_spd.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p_spd.offset_left = 18
	p_spd.offset_top = -156
	p_spd.offset_right = 540
	p_spd.offset_bottom = -18
	var vb2: VBoxContainer = VBoxContainer.new()
	_lbl_speed = _make_label("0 km/h", 30, Color.WHITE)
	_lbl_sector = _make_label("Sektor: --", 16, Color(0.80, 0.84, 0.90))
	_lbl_speed_racer = _make_label("", 14, Color(0.2, 0.85, 0.3))
	var lbl_ctrl: Label = _make_label("WASD / Pfeile: Fahren  |  Leertaste: Grip-Test  |  C: Kamera  |  R: Start", 13, Color(0.80, 0.84, 0.90))
	vb2.add_child(_lbl_speed)
	vb2.add_child(_lbl_sector)
	vb2.add_child(_lbl_speed_racer)
	vb2.add_child(lbl_ctrl)
	p_spd.add_child(vb2)
	_hud.add_child(p_spd)

	# Warnung Mitte oben (Falsche Richtung / Rasen)
	_lbl_warn = _make_label("", 24, Color(1.0, 0.35, 0.25))
	_lbl_warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_warn.offset_left = -180
	_lbl_warn.offset_right = 180
	_lbl_warn.offset_top = 72
	_lbl_warn.offset_bottom = 112
	_lbl_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_lbl_warn)

	# Unten rechts: Minimap
	var mm_script: Script = load("res://scripts/minimap.gd")
	_minimap = Control.new()
	_minimap.set_script(mm_script)
	_minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_minimap.custom_minimum_size = Vector2(178, 138)
	_minimap.offset_left = -196
	_minimap.offset_top = -156
	_minimap.offset_right = -18
	_minimap.offset_bottom = -18
	_minimap.size = Vector2(178, 138)
	_hud.add_child(_minimap)


func _process(delta: float) -> void:
	var r_down: bool = Input.is_physical_key_pressed(KEY_R)
	if r_down and not _r_was_pressed:
		_kart.call("reset_kart")
		var init_info: Dictionary = _track.call("find_closest_index", _kart.global_position, 0)
		_closest_idx = int(init_info["idx"])
		_max_idx_reached = 0
		_current_sector_idx = -1
		_lap_time = 0.0
		_lap_started = false
		_snap_camera()
	_r_was_pressed = r_down

	var c_down: bool = Input.is_physical_key_pressed(KEY_C)
	if c_down and not _c_was_pressed:
		_cam_mode = (_cam_mode + 1) % CAM_MODES
	_c_was_pressed = c_down

	_update_camera(delta)
	_update_lap_and_hud(delta)
	_record_telemetry(delta)


func _desired_cam_pose() -> Dictionary:
	var kp: Vector3 = _kart.global_position
	var fwd: Vector3 = -_kart.global_transform.basis.z.normalized()
	var cam_up: Vector3 = _kart.global_transform.basis.y.normalized()
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.RIGHT
	if cam_up.length_squared() < 0.0001:
		cam_up = Vector3.UP

	if _cam_mode == 0:
		return {
			"pos": kp - fwd * 6.0 + cam_up * 2.55,
			"look": kp + fwd * 4.5 + cam_up * 0.75,
			"up": cam_up
		}
	elif _cam_mode == 1:
		return {
			"pos": kp - fwd * 12.5 + cam_up * 7.2,
			"look": kp + fwd * 3.0 + cam_up * 0.6,
			"up": cam_up
		}
	else:
		return {
			"pos": kp + fwd * 0.15 + cam_up * 1.18,
			"look": kp + fwd * 12.0 + cam_up * 0.9,
			"up": cam_up
		}


func _snap_camera() -> void:
	var pose: Dictionary = _desired_cam_pose()
	_cam.global_position = pose["pos"]
	_cam.look_at(pose["look"], pose["up"])


func _update_camera(delta: float) -> void:
	var pose: Dictionary = _desired_cam_pose()
	var rate: float = 22.0 if _cam_mode == 2 else 9.0
	_cam.global_position = _cam.global_position.lerp(pose["pos"], clampf(delta * rate, 0.0, 1.0))
	_cam.look_at(pose["look"], pose["up"])


func _fmt_time(t: float) -> String:
	var mins: int = int(t) / 60
	var secs: float = t - float(mins * 60)
	return "%02d:%05.2f" % [mins, secs]


func _find_active_corner(s_now: float, corners: Array) -> int:
	var best_idx: int = -1
	var best_apex_dist: float = INF
	for i in range(corners.size()):
		var entry: Variant = corners[i]
		if entry is Dictionary:
			var c: Dictionary = entry
			var s_start: float = float(c.get("s_start_m", c.get("s_m", -1.0)))
			var s_end: float = float(c.get("s_end_m", s_start))
			if s_start >= 0.0 and s_now >= s_start and s_now <= s_end:
				var s_apex: float = float(c.get("s_apex_m", (s_start + s_end) * 0.5))
				var d: float = absf(s_now - s_apex)
				if d < best_apex_dist:
					best_apex_dist = d
					best_idx = i
	return best_idx


func _find_next_corner(s_now: float, total_len: float, corners: Array) -> Dictionary:
	var best_idx: int = -1
	var best_dist: float = INF
	for i in range(corners.size()):
		var entry: Variant = corners[i]
		if entry is Dictionary:
			var c: Dictionary = entry
			var s_start: float = float(c.get("s_start_m", c.get("s_m", -1.0)))
			if s_start >= 0.0:
				var d: float = s_start - s_now
				if d < 0.0:
					d += maxf(total_len, 1.0)
				if d < best_dist:
					best_dist = d
					best_idx = i
	return {"idx": best_idx, "dist": best_dist}


func _update_lap_and_hud(delta: float) -> void:
	var pts: Array[Vector3] = _track.get("points")
	var tans: Array[Vector3] = _track.get("tangents")
	var widths: Array[float] = _track.get("widths")
	var cum_dist: Array[float] = _track.get("cum_dist")
	var total_len: float = float(_track.get("total_length"))
	var n: int = pts.size()
	if n < 4:
		return

	var spd_mps: float = float(_kart.get("speed_mps"))
	if _engine_audio != null:
		# Engine audio follows simulated GX390 RPM, not road speed (clutch slip matters).
		var rpm: float = float(_kart.get("engine_rpm"))
		var rpm_ratio: float = clampf((rpm - 1400.0) / 2200.0, 0.0, 1.0)
		_engine_audio.pitch_scale = lerpf(0.72, 1.62, rpm_ratio)
		_engine_audio.volume_db = lerpf(-18.0, -8.5, rpm_ratio)

	if not _lap_started and spd_mps > 1.0:
		_lap_started = true
	if _lap_started:
		_lap_time += delta

	var prev_idx: int = _closest_idx
	var info: Dictionary = _track.call("find_closest_index", _kart.global_position, _closest_idx)
	_closest_idx = int(info["idx"])
	var dist_to_center: float = float(info["dist"])

	var half_w: float = widths[_closest_idx] * 0.5
	var off_track: bool = dist_to_center > (half_w + 0.65)
	_kart.set("is_off_track", off_track)

	if _closest_idx > _max_idx_reached and _closest_idx < int(float(n) * 0.92):
		_max_idx_reached = _closest_idx

	# Zielueberfahrt erkennen
	if prev_idx > int(float(n) * 0.85) and _closest_idx < int(float(n) * 0.15) and _max_idx_reached > int(float(n) * 0.55):
		_last_lap = _lap_time
		if _best_lap < 0.0 or _last_lap < _best_lap:
			_best_lap = _last_lap
		_lap_num += 1
		_lap_time = 0.0
		_max_idx_reached = 0

	# Falsche Richtung erkennen
	var kart_fwd: Vector3 = -_kart.global_transform.basis.z.normalized()
	var track_fwd: Vector3 = tans[_closest_idx].normalized()
	var wrong_way: bool = (kart_fwd.dot(track_fwd) < -0.38) and (spd_mps > 2.2)

	var speed_kph: int = int(round(spd_mps * 3.6))
	_lbl_speed.text = "%d km/h" % speed_kph

	# Sektor & Kurventempo-Hinweis aus JSON-Kurven (T01-T18)
	var raw_corners: Variant = _track.get("json_corners")
	var corners: Array = []
	if raw_corners is Array:
		corners = raw_corners
	if corners.size() > 0 and cum_dist.size() > _closest_idx:
		var s_now: float = cum_dist[_closest_idx]
		_current_sector_idx = _find_active_corner(s_now, corners)
		if _current_sector_idx >= 0:
			var c_dict: Dictionary = corners[_current_sector_idx]
			var c_name: String = str(c_dict.get("id", "T%02d" % (_current_sector_idx + 1)))
			var c_dir_raw: String = str(c_dict.get("direction", ""))
			var c_dir: String = "R" if c_dir_raw == "right" else ("L" if c_dir_raw == "left" else "")
			var r_min: float = maxf(float(c_dict.get("r_min_m", 9.0)), 3.0)
			_lbl_sector.text = "Kurve: %s %s  (R %.1f m)" % [c_name, c_dir, r_min]
			var target_kph: int = int(round(sqrt(r_min * 9.81 * 1.15) * 3.6))
			if speed_kph <= target_kph:
				_lbl_speed_racer.text = "OPTIMAL (<= %d km/h)" % target_kph
				_lbl_speed_racer.add_theme_color_override("font_color", Color(0.2, 0.85, 0.3))
			elif speed_kph < int(round(float(target_kph) * 1.2)):
				_lbl_speed_racer.text = "AM LIMIT (~%d km/h)" % target_kph
				_lbl_speed_racer.add_theme_color_override("font_color", Color(0.95, 0.82, 0.25))
			else:
				_lbl_speed_racer.text = "ZU SCHNELL (Ziel ~%d km/h)" % target_kph
				_lbl_speed_racer.add_theme_color_override("font_color", Color(0.95, 0.28, 0.22))
		else:
			var nxt: Dictionary = _find_next_corner(s_now, total_len, corners)
			var n_idx: int = int(nxt["idx"])
			var n_dist: int = int(round(float(nxt["dist"])))
			if n_idx >= 0:
				var nc: Dictionary = corners[n_idx]
				var nc_name: String = str(nc.get("id", "T%02d" % (n_idx + 1)))
				var nc_dir_raw: String = str(nc.get("direction", ""))
				var nc_dir: String = "R" if nc_dir_raw == "right" else ("L" if nc_dir_raw == "left" else "")
				var nc_r: float = maxf(float(nc.get("r_min_m", 9.0)), 3.0)
				_lbl_sector.text = "Gerade  |  Nächste: %s %s in %d m (R %.1f m)" % [nc_name, nc_dir, n_dist, nc_r]
				var nc_kph: int = int(round(sqrt(nc_r * 9.81 * 1.15) * 3.6))
				if n_dist < 28 and speed_kph > int(round(float(nc_kph) * 1.2)):
					_lbl_speed_racer.text = "BREMSEN! (Ziel ~%d km/h)" % nc_kph
					_lbl_speed_racer.add_theme_color_override("font_color", Color(0.95, 0.65, 0.20))
				else:
					_lbl_speed_racer.text = "VOLLGAS"
					_lbl_speed_racer.add_theme_color_override("font_color", Color(0.2, 0.85, 0.3))
			else:
				_lbl_sector.text = "Sektor: --"
				_lbl_speed_racer.text = ""
	else:
		_current_sector_idx = -1
		_lbl_sector.text = "Sektor: --"
		_lbl_speed_racer.text = ""

	_lbl_lap.text = "Runde %d" % _lap_num
	_lbl_time.text = _fmt_time(_lap_time)
	if _best_lap >= 0.0:
		_lbl_best.text = "Beste: %s" % _fmt_time(_best_lap)
	elif _last_lap >= 0.0:
		_lbl_best.text = "Letzte: %s" % _fmt_time(_last_lap)

	if wrong_way:
		_lbl_warn.text = "FALSCHE RICHTUNG!"
		_lbl_warn.add_theme_color_override("font_color", Color(1.0, 0.30, 0.22))
	elif off_track:
		_lbl_warn.text = "RASEN"
		_lbl_warn.add_theme_color_override("font_color", Color(1.0, 0.82, 0.30))
	else:
		_lbl_warn.text = ""

	if _minimap != null:
		_minimap.call("update_kart", _kart.global_position)


func _open_telemetry_log() -> void:
	var path: String = "user://telemetry_latest.csv"
	_telemetry_file = FileAccess.open(path, FileAccess.WRITE)
	if _telemetry_file == null:
		push_warning("Telemetry CSV could not be opened: %s" % error_string(FileAccess.get_open_error()))
		return
	_telemetry_file.store_line("elapsed_s,lap,lap_time_s,track_s_m,speed_kph,throttle,steering,longitudinal_accel_mps2,lateral_accel_mps2,lateral_g,yaw_rate_rad_s,engine_rpm,engine_torque_nm,clutch_engagement,front_slip_rad,rear_slip_rad,off_track")
	_telemetry_file.flush()


func _record_telemetry(delta: float) -> void:
	if _telemetry_file == null:
		return
	_telemetry_elapsed_s += delta
	_telemetry_accumulator += delta
	if _telemetry_accumulator < _telemetry_sample_interval:
		return
	_telemetry_accumulator = fmod(_telemetry_accumulator, _telemetry_sample_interval)
	var data: Dictionary = _kart.call("get_telemetry")
	var cum_dist: Array[float] = _track.get("cum_dist")
	var track_s: float = float(cum_dist[_closest_idx]) if cum_dist.size() > _closest_idx else 0.0
	var elapsed: float = _telemetry_elapsed_s
	var fields: PackedStringArray = PackedStringArray([
		"%.3f" % elapsed,
		str(_lap_num),
		"%.3f" % _lap_time,
		"%.2f" % track_s,
		"%.2f" % float(data.get("speed_kph", 0.0)),
		"%.3f" % float(data.get("throttle", 0.0)),
		"%.3f" % float(data.get("steering", 0.0)),
		"%.3f" % float(data.get("longitudinal_accel_mps2", 0.0)),
		"%.3f" % float(data.get("lateral_accel_mps2", 0.0)),
		"%.3f" % float(data.get("lateral_g", 0.0)),
		"%.3f" % float(data.get("yaw_rate_rad_s", 0.0)),
		"%.1f" % float(data.get("engine_rpm", 0.0)),
		"%.2f" % float(data.get("engine_torque_nm", 0.0)),
		"%.3f" % float(data.get("clutch_engagement", 0.0)),
		"%.4f" % float(data.get("front_slip_angle_rad", 0.0)),
		"%.4f" % float(data.get("rear_slip_angle_rad", 0.0)),
		"1" if bool(data.get("is_off_track", false)) else "0"
	])
	_telemetry_file.store_line(",".join(fields))
	_telemetry_sample_count += 1
	if _telemetry_sample_count % 10 == 0:
		_telemetry_file.flush()


func _exit_tree() -> void:
	if _telemetry_file != null:
		_telemetry_file.flush()
		_telemetry_file.close()
		_telemetry_file = null
