extends Node3D

const FRASNELLI_JSON_PATH := "res://data/frasnelli_v4.json"

# Oeffentliche Streckendaten fuer Kart, Minimap & Rundenzeit
var points: Array[Vector3] = []
var tangents: Array[Vector3] = []
var rights: Array[Vector3] = []
var ups: Array[Vector3] = []
var has_elevation: bool = false
var min_elevation_y: float = 0.0
var terrain_grid: Array = []
var terrain_grid_origin_x_m: float = 0.0
var terrain_grid_origin_z_m: float = 0.0
var terrain_grid_spacing_m: float = 2.0
var max_elevation_y: float = 0.0
var widths: Array[float] = []
var kappas: Array[float] = []
var cum_dist: Array[float] = []
var total_length: float = 0.0
var is_real_frasnelli: bool = false
var track_title: String = "Demo-Kartstrecke (Startbereit)"
# Aus JSON uebernommene Rohdaten (wenn verfuegbar)
var json_s_m: Array[float] = []
var json_corners: Array[Dictionary] = []
var json_has_frames: bool = false

var _asphalt_tex: Texture2D
var _grass_tex: Texture2D
var _asphalt_normal_tex: Texture2D
var _asphalt_roughness_tex: Texture2D

# Kontrollpunkte fuer die eingebaute Demo-Strecke (nur genutzt, falls frasnelli_v4.json noch fehlt)
const DEMO_CTRL: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(48.0, 0.0),
	Vector2(84.0, 4.0),
	Vector2(96.0, 20.0),
	Vector2(86.0, 40.0),
	Vector2(66.0, 40.0),
	Vector2(52.0, 26.0),
	Vector2(34.0, 22.0),
	Vector2(28.0, 38.0),
	Vector2(42.0, 62.0),
	Vector2(26.0, 78.0),
	Vector2(2.0, 72.0),
	Vector2(-22.0, 74.0),
	Vector2(-44.0, 60.0),
	Vector2(-52.0, 36.0),
	Vector2(-46.0, 12.0),
	Vector2(-26.0, 0.0),
]


func build_track() -> void:
	for child in get_children():
		child.queue_free()

	_asphalt_tex = load("res://textures/asphalt.png")
	_grass_tex = load("res://textures/grass.png")
	_build_asphalt_detail_maps()

	var loaded_ok := _try_load_frasnelli_json(FRASNELLI_JSON_PATH)
	if not loaded_ok:
		_build_demo_centerline()
		is_real_frasnelli = false
		track_title = "Demo-Strecke aktiv — frasnelli_v3.json in data/ ablegen"
	else:
		is_real_frasnelli = true
		track_title = "Frasnelli Kart (v4 3D LiDAR-Daten geladen)"

	_compute_frames_and_curvature()
	_build_ground_and_floor_collider()
	_build_road_mesh()
	_build_edge_lines_and_kerbs()
	_build_start_finish_and_grid()
	_build_barriers_and_trees()


func _try_load_frasnelli_json(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Konnte JSON nicht oeffnen: " + path)
		return false

	var text := file.get_as_text()
	file.close()

	var parser := JSON.new()
	if parser.parse(text) != OK:
		push_warning("Ungueltiges JSON in " + path + ": " + parser.get_error_message())
		return false

	var raw_data: Variant = parser.data
	var raw_points: Array = []
	var raw_corners: Array = []
	terrain_grid.clear()
	if raw_data is Dictionary:
		var dict: Dictionary = raw_data
		var raw_terrain: Variant = dict.get("terrain_grid", [])
		if raw_terrain is Array:
			terrain_grid = raw_terrain
		terrain_grid_origin_x_m = float(dict.get("terrain_grid_origin_x_m", 0.0))
		terrain_grid_origin_z_m = float(dict.get("terrain_grid_origin_z_m", 0.0))
		terrain_grid_spacing_m = maxf(float(dict.get("terrain_grid_spacing_m", 2.0)), 0.25)
		for key in ["points", "centerline", "samples", "track_points", "polyline"]:
			if dict.has(key) and dict[key] is Array:
				raw_points = dict[key]
				break
		# Corners (T01-T18) aus JSON uebernehmen
		if dict.has("corners") and dict["corners"] is Array:
			raw_corners = dict["corners"]
	elif raw_data is Array:
		raw_points = raw_data

	if raw_points.size() < 20:
		push_warning("Zu wenige Punkte in " + path + " — nutze Demo-Strecke.")
		return false

	points.clear()
	widths.clear()
	kappas.clear()
	json_s_m.clear()
	json_corners.clear()
	tangents.clear()
	rights.clear()
	json_has_frames = false
	var valid_tan_count: int = 0
	var valid_right_count: int = 0

	for item in raw_points:
		if item is Dictionary:
			var d: Dictionary = item
			var x: float = float(d.get("x_m", d.get("x", 0.0)))
			var z: float = float(d.get("z_m", d.get("z", d.get("y", 0.0))))
			# Elevation is opt-in: legacy x/z data remains exactly at y=0.
			var elevation_y: float = float(d.get("y_m", d.get("elevation_m", d.get("altitude_m", 0.0))))
			var w: float = float(d.get("width_m", d.get("width", 8.0)))
			var k: float = float(d.get("kappa_rad_per_m", d.get("kappa", 0.0)))
			var s: float = float(d.get("s_m", 0.0))
			var tx: float = float(d.get("tx", 0.0))
			var tz: float = float(d.get("tz", 0.0))
			var nx: float = float(d.get("nx_right", d.get("nx", 0.0)))
			var nz: float = float(d.get("nz_right", d.get("nz", 0.0)))
			points.append(Vector3(x, elevation_y, z))
			widths.append(clampf(w, 4.5, 16.0))
			kappas.append(k)
			json_s_m.append(s)
			# Frames direkt aus JSON übernehmen, wenn alle Felder vorhanden & nicht Null
			if tx != 0.0 or tz != 0.0:
				tangents.append(Vector3(tx, 0.0, tz).normalized())
				valid_tan_count += 1
			else:
				tangents.append(Vector3.ZERO)
			if nx != 0.0 or nz != 0.0:
				rights.append(Vector3(nx, 0.0, nz).normalized())
				valid_right_count += 1
			else:
				rights.append(Vector3.ZERO)
		elif item is Array and item.size() >= 2:
			var arr: Array = item
			if arr.size() >= 3:
				points.append(Vector3(float(arr[0]), float(arr[1]), float(arr[2])))
			else:
				points.append(Vector3(float(arr[0]), 0.0, float(arr[1])))
			widths.append(8.0)
			kappas.append(0.0)
			json_s_m.append(0.0)
			tangents.append(Vector3.ZERO)
			rights.append(Vector3.ZERO)

	# Corners (T01-T18) aus JSON uebernehmen
	for c in raw_corners:
		if c is Dictionary:
			json_corners.append(c)

	# Falls der letzte Punkt identisch mit dem ersten ist, Duplikat entfernen
	if points.size() >= 3 and points[0].distance_to(points[points.size() - 1]) < 0.2:
		points.pop_back()
		widths.pop_back()
		kappas.pop_back()
		json_s_m.pop_back()
		if tangents.size() > 0:
			tangents.pop_back()
		if rights.size() > 0:
			rights.pop_back()

	json_has_frames = (
		points.size() >= 20
		and valid_tan_count >= points.size()
		and valid_right_count >= points.size()
		and tangents.size() == points.size()
		and rights.size() == points.size()
	)
	return points.size() >= 20


func _build_demo_centerline() -> void:
	points.clear()
	widths.clear()
	kappas.clear()

	var dense: Array[Vector2] = []
	var n := DEMO_CTRL.size()
	var samples_per_seg := 32
	for i in range(n):
		var p0 := DEMO_CTRL[posmod(i - 1, n)]
		var p1 := DEMO_CTRL[i]
		var p2 := DEMO_CTRL[posmod(i + 1, n)]
		var p3 := DEMO_CTRL[posmod(i + 2, n)]
		for j in range(samples_per_seg):
			var t := float(j) / float(samples_per_seg)
			var t2 := t * t
			var t3 := t2 * t
			var pt := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			dense.append(pt)

	# Gleichmaessiges Bogenlaengen-Resampling auf ~2 m Abstand
	var cum := PackedFloat32Array()
	cum.resize(dense.size() + 1)
	cum[0] = 0.0
	for i in range(dense.size()):
		var next_p := dense[posmod(i + 1, dense.size())]
		cum[i + 1] = cum[i] + dense[i].distance_to(next_p)

	var total := cum[dense.size()]
	var count := int(round(total / 2.0))
	var idx := 0
	for k in range(count):
		var target_s := total * float(k) / float(count)
		while idx < dense.size() - 1 and cum[idx + 1] < target_s:
			idx += 1
		var seg := maxf(cum[idx + 1] - cum[idx], 0.0001)
		var u := clampf((target_s - cum[idx]) / seg, 0.0, 1.0)
		var p_a := dense[idx]
		var p_b := dense[posmod(idx + 1, dense.size())]
		var p := p_a.lerp(p_b, u)
		points.append(Vector3(p.x, 0.0, p.y))
		widths.append(8.0)
		kappas.append(0.0)


func _compute_frames_and_curvature() -> void:
	var n := points.size()
	tangents.resize(n)
	rights.resize(n)
	ups.resize(n)
	cum_dist.resize(n)

	min_elevation_y = INF
	max_elevation_y = -INF
	for point in points:
		min_elevation_y = minf(min_elevation_y, point.y)
		max_elevation_y = maxf(max_elevation_y, point.y)
	if n == 0:
		min_elevation_y = 0.0
		max_elevation_y = 0.0
	has_elevation = n > 1 and (max_elevation_y - min_elevation_y) > 0.02

	# Existing JSON frames are planar. Recompute the complete frame when heights exist.
	var use_json_frames: bool = (not has_elevation) and json_has_frames and json_s_m.size() == n and n > 0 and json_s_m[n - 1] > 10.0
	if use_json_frames:
		for i in range(n):
			if tangents[i].length_squared() < 0.01 or rights[i].length_squared() < 0.01:
				use_json_frames = false
				break
	if use_json_frames:
		for i in range(n):
			cum_dist[i] = json_s_m[i]
			ups[i] = Vector3.UP
		total_length = json_s_m[n - 1] + points[n - 1].distance_to(points[0])
	else:
		var dist_acc := 0.0
		for i in range(n):
			cum_dist[i] = dist_acc
			var p_prev := points[posmod(i - 1, n)]
			var p_next := points[posmod(i + 1, n)]
			var tangent := p_next - p_prev
			if not has_elevation:
				tangent.y = 0.0
			if tangent.length_squared() < 0.00001:
				tangent = Vector3.RIGHT
			else:
				tangent = tangent.normalized()
			var right := tangent.cross(Vector3.UP)
			if right.length_squared() < 0.00001:
				right = Vector3(-tangent.z, 0.0, tangent.x)
			right = right.normalized()
			var up := right.cross(tangent).normalized()
			if up.dot(Vector3.UP) < 0.0:
				right = -right
				up = -up
			tangents[i] = tangent
			rights[i] = right
			ups[i] = up
			dist_acc += points[i].distance_to(p_next)
		total_length = dist_acc

	# Falls JSON keine Kruemmung enthielt, automatisch berechnen & leicht glaetten
	var max_k := 0.0
	for val in kappas:
		max_k = maxf(max_k, absf(val))
	if max_k < 0.001:
		var raw_k := PackedFloat32Array()
		raw_k.resize(n)
		for i in range(n):
			var t_a := tangents[posmod(i - 1, n)]
			var t_b := tangents[posmod(i + 1, n)]
			var cross_y := t_a.x * t_b.z - t_a.z * t_b.x
			var dot_v := clampf(t_a.dot(t_b), -1.0, 1.0)
			var d_ang := atan2(cross_y, dot_v)
			var ds := maxf(points[posmod(i - 1, n)].distance_to(points[i]) + points[i].distance_to(points[posmod(i + 1, n)]), 0.1)
			raw_k[i] = d_ang / ds
		for i in range(n):
			var s := 0.0
			for off in range(-2, 3):
				s += raw_k[posmod(i + off, n)]
			kappas[i] = s / 5.0


func _build_asphalt_detail_maps() -> void:
	# Derive subtle tangent-space detail from the project's actual asphalt albedo.
	# This avoids inventing a separate surface pattern and keeps the map tile-aligned.
	if _asphalt_tex == null:
		return
	var source: Image = _asphalt_tex.get_image()
	if source == null or source.is_empty():
		return
	if source.is_compressed():
		if source.decompress() != OK:
			return
	source.convert(Image.FORMAT_RGBA8)
	var w: int = source.get_width()
	var h: int = source.get_height()
	if w < 4 or h < 4:
		return
	var normal_image: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var roughness_image: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var gx: float = _asphalt_luminance(source, x + 1, y) - _asphalt_luminance(source, x - 1, y)
			var gy: float = _asphalt_luminance(source, x, y + 1) - _asphalt_luminance(source, x, y - 1)
			var normal: Vector3 = Vector3(-gx * 3.2, -gy * 3.2, 1.0).normalized()
			normal_image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
			var micro_variation: float = clampf((absf(gx) + absf(gy)) * 0.7, 0.0, 0.18)
			var roughness: float = clampf(0.88 - micro_variation, 0.70, 0.94)
			roughness_image.set_pixel(x, y, Color(roughness, roughness, roughness, 1.0))
	normal_image.generate_mipmaps()
	roughness_image.generate_mipmaps()
	_asphalt_normal_tex = ImageTexture.create_from_image(normal_image)
	_asphalt_roughness_tex = ImageTexture.create_from_image(roughness_image)


func _asphalt_luminance(source: Image, x: int, y: int) -> float:
	var wrapped_x: int = posmod(x, source.get_width())
	var wrapped_y: int = posmod(y, source.get_height())
	return source.get_pixel(wrapped_x, wrapped_y).get_luminance()


func _build_ground_and_floor_collider() -> void:
	var center := Vector3.ZERO
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for p in points:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
	var ground_y: float = min_elevation_y - 4.0 if has_elevation else 0.0
	center = Vector3((min_x + max_x) * 0.5, ground_y, (min_z + max_z) * 0.5)
	var span := maxf(max_x - min_x, max_z - min_z) + 500.0

	if terrain_grid.size() > 1:
		_build_terrain_mesh()
	else:
		var ground_mesh := PlaneMesh.new()
		ground_mesh.size = Vector2(span, span)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _grass_tex
		mat.albedo_color = Color(0.88, 0.94, 0.84)
		mat.uv1_scale = Vector3(span / 10.0, span / 10.0, 1.0)
		mat.roughness = 1.0
		var ground := MeshInstance3D.new()
		ground.name = "Ground"
		ground.mesh = ground_mesh
		ground.material_override = mat
		ground.position = center
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ground)

	# Deep fallback plane stays below the terrain and road; it is not the visible ground.
	# Unendlicher, glatter Physik-Boden (kein Haengenbleiben an Dreieckskanten)
	var floor_body := StaticBody3D.new()
	floor_body.name = "FloorCollider"
	var col := CollisionShape3D.new()
	var shape := WorldBoundaryShape3D.new()
	shape.plane = Plane(Vector3.UP, ground_y)
	col.shape = shape
	floor_body.add_child(col)
	add_child(floor_body)


func _build_terrain_mesh() -> void:
	var grid_h: int = terrain_grid.size()
	if grid_h < 2 or not (terrain_grid[0] is Array):
		return
	var grid_w: int = terrain_grid[0].size()
	if grid_w < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(grid_h - 1):
		var row0: Array = terrain_grid[z]
		var row1: Array = terrain_grid[z + 1]
		if row0.size() != grid_w or row1.size() != grid_w:
			push_warning("Ungueltige DTM-Terrain-Grid-Zeile; Terrain-Mesh wird abgebrochen.")
			return
		for x in range(grid_w - 1):
			var x0: float = terrain_grid_origin_x_m + float(x) * terrain_grid_spacing_m
			var x1: float = x0 + terrain_grid_spacing_m
			var z0: float = terrain_grid_origin_z_m + float(z) * terrain_grid_spacing_m
			var z1: float = z0 + terrain_grid_spacing_m
			var p00 := Vector3(x0, float(row0[x]), z0)
			var p10 := Vector3(x1, float(row0[x + 1]), z0)
			var p01 := Vector3(x0, float(row1[x]), z1)
			var p11 := Vector3(x1, float(row1[x + 1]), z1)
			var normal00: Vector3 = _terrain_normal_at(x, z, grid_w, grid_h)
			var normal10: Vector3 = _terrain_normal_at(x + 1, z, grid_w, grid_h)
			var normal01: Vector3 = _terrain_normal_at(x, z + 1, grid_w, grid_h)
			var normal11: Vector3 = _terrain_normal_at(x + 1, z + 1, grid_w, grid_h)
			var uv00 := Vector2(float(x) * terrain_grid_spacing_m / 12.0, float(z) * terrain_grid_spacing_m / 12.0)
			var uv10 := uv00 + Vector2(terrain_grid_spacing_m / 12.0, 0.0)
			var uv01 := uv00 + Vector2(0.0, terrain_grid_spacing_m / 12.0)
			var uv11 := uv00 + Vector2(
				terrain_grid_spacing_m / 12.0,
				terrain_grid_spacing_m / 12.0
			)
			st.set_normal(normal00); st.set_uv(uv00); st.add_vertex(p00)
			st.set_normal(normal01); st.set_uv(uv01); st.add_vertex(p01)
			st.set_normal(normal11); st.set_uv(uv11); st.add_vertex(p11)
			st.set_normal(normal00); st.set_uv(uv00); st.add_vertex(p00)
			st.set_normal(normal11); st.set_uv(uv11); st.add_vertex(p11)
			st.set_normal(normal10); st.set_uv(uv10); st.add_vertex(p10)
	var terrain_mesh: ArrayMesh = st.commit()
	if terrain_mesh == null:
		push_warning("DTM-Terrain-Mesh konnte nicht erstellt werden.")
		return
	var terrain_mat := StandardMaterial3D.new()
	terrain_mat.albedo_texture = _grass_tex
	terrain_mat.albedo_color = Color(0.88, 0.94, 0.84)
	terrain_mat.roughness = 1.0
	terrain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var terrain_instance := MeshInstance3D.new()
	terrain_instance.name = "LiDAR_Terrain_2m"
	terrain_instance.mesh = terrain_mesh
	terrain_instance.material_override = terrain_mat
	terrain_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain_instance)
	var terrain_body := StaticBody3D.new()
	terain_body.name = "LiDAR_Terrain_Collider"
	var terrain_collision := CollisionShape3D.new()
	terain_collision.shape = terrain_mesh.create_trimesh_shape()
	terain_body.add_child(terrain_collision)
	add_child(terrain_body)


func _terrain_normal_at(x: int, z: int, grid_w: int, grid_h: int) -> Vector3:
	var x0: int = maxi(x - 1, 0)
	var x1: int = mini(x + 1, grid_w - 1)
	var z0: int = maxi(z - 1, 0)
	var z1: int = mini(z + 1, grid_h - 1)
	var row_before: Array = terrain_grid[z0]
	var row_after: Array = terrain_grid[z1]
	var dz_span: float = maxf(float(z1 - z0) * terrain_grid_spacing_m, 0.001)
	var dx_span: float = maxf(float(x1 - x0) * terrain_grid_spacing_m, 0.001)
	var dx: float = (float(terrain_grid[z][x1]) - float(terrain_grid[z][x0])) / dx_span
	var dz: float = (float(row_after[x]) - float(row_before[x])) / dz_span
	return Vector3(-dx, 1.0, -dz).normalized()


func _build_road_mesh() -> void:
	var n := points.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var y_road := 0.08
	for i in range(n):
		var i1 := posmod(i + 1, n)
		var hw0 := widths[i] * 0.5
		var hw1 := widths[i1] * 0.5
		var l0 := points[i] - rights[i] * hw0 + ups[i] * y_road
		var r0 := points[i] + rights[i] * hw0 + ups[i] * y_road
		var l1 := points[i1] - rights[i1] * hw1 + ups[i1] * y_road
		var r1 := points[i1] + rights[i1] * hw1 + ups[i1] * y_road

		var v0 := cum_dist[i] / 8.0
		var v1: float = (total_length if i == n - 1 else cum_dist[i1]) / 8.0

		# CW-Reihenfolge von oben (+Y)
		st.set_normal(ups[i]); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(ups[i1]); st.set_uv(Vector2(0.0, v1)); st.add_vertex(l1)
		st.set_normal(ups[i1]); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)

		st.set_normal(ups[i]); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(ups[i1]); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)
		st.set_normal(ups[i]); st.set_uv(Vector2(1.0, v0)); st.add_vertex(r0)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _asphalt_tex
	mat.albedo_color = Color(0.86, 0.88, 0.90)
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	mat.roughness = 0.86
	mat.metallic = 0.0
	if _asphalt_normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = _asphalt_normal_tex
		mat.normal_scale = 0.14
	if _asphalt_roughness_tex != null:
		mat.roughness_texture = _asphalt_roughness_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var road_mesh: ArrayMesh = st.commit()
	var road := MeshInstance3D.new()
	road.name = "Asphalt"
	road.mesh = road_mesh
	road.material_override = mat
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)

	# The asphalt mesh is also the drivable collision surface; the broad fallback
	# floor remains several metres below the track to avoid fighting this collider.
	var road_body := StaticBody3D.new()
	road_body.name = "AsphaltCollision"
	var road_collision := CollisionShape3D.new()
	road_collision.shape = road_mesh.create_trimesh_shape()
	road_body.add_child(road_collision)
	add_child(road_body)


func _add_quad(st: SurfaceTool, l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3) -> void:
	var normal: Vector3 = (r0 - l0).cross(l1 - l0).normalized()
	if normal.dot(Vector3.UP) < 0.0:
		normal = -normal
	st.set_normal(normal); st.add_vertex(l0)
	st.set_normal(normal); st.add_vertex(l1)
	st.set_normal(normal); st.add_vertex(r1)
	st.set_normal(normal); st.add_vertex(l0)
	st.set_normal(normal); st.add_vertex(r1)
	st.set_normal(normal); st.add_vertex(r0)


func _build_edge_lines_and_kerbs() -> void:
	var n := points.size()
	var st_white_lines := SurfaceTool.new()
	var st_kerb_red := SurfaceTool.new()
	var st_kerb_white := SurfaceTool.new()
	st_white_lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_kerb_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_kerb_white.begin(Mesh.PRIMITIVE_TRIANGLES)

	var kerb_w := 0.65
	var line_w := 0.14
	var y_line := 0.09
	var y_kerb := 0.105
	var has_red := false
	var has_white_kerb := false

	for i in range(n):
		var i1 := posmod(i + 1, n)
		var hw0 := widths[i] * 0.5
		var hw1 := widths[i1] * 0.5
		var p0 := points[i]
		var p1 := points[i1]
		var r0 := rights[i]
		var r1 := rights[i1]

		# Weisse Randlinien links & rechts
		_add_quad(
			st_white_lines,
			p0 - r0 * (hw0 - 0.08) + ups[i] * y_line,
			p0 - r0 * (hw0 - 0.08 - line_w) + ups[i] * y_line,
			p1 - r1 * (hw1 - 0.08) + ups[i1] * y_line,
			p1 - r1 * (hw1 - 0.08 - line_w) + ups[i1] * y_line
		)
		_add_quad(
			st_white_lines,
			p0 + r0 * (hw0 - 0.08 - line_w) + ups[i] * y_line,
			p0 + r0 * (hw0 - 0.08) + ups[i] * y_line,
			p1 + r1 * (hw1 - 0.08 - line_w) + ups[i1] * y_line,
			p1 + r1 * (hw1 - 0.08) + ups[i1] * y_line
		)

		# Rot-weisse Kerbs in Kurven (automatisch ueber Kruemmung!)
		if absf(kappas[i]) > 0.028:
			var is_red: bool = (int(floor(cum_dist[i] / 1.5)) % 2) == 0
			var target_st: SurfaceTool = st_kerb_red if is_red else st_kerb_white
			if is_red:
				has_red = true
			else:
				has_white_kerb = true

			# Linker & rechter Kerb
			_add_quad(
				target_st,
				p0 - r0 * (hw0 + kerb_w) + ups[i] * y_kerb,
				p0 - r0 * (hw0 - 0.05) + ups[i] * y_kerb,
				p1 - r1 * (hw1 + kerb_w) + ups[i1] * y_kerb,
				p1 - r1 * (hw1 - 0.05) + ups[i1] * y_kerb
			)
			_add_quad(
				target_st,
				p0 + r0 * (hw0 - 0.05) + ups[i] * y_kerb,
				p0 + r0 * (hw0 + kerb_w) + ups[i] * y_kerb,
				p1 + r1 * (hw1 - 0.05) + ups[i1] * y_kerb,
				p1 + r1 * (hw1 + kerb_w) + ups[i1] * y_kerb
			)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.93, 0.93, 0.91)
	white_mat.roughness = 0.75
	white_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var lines := MeshInstance3D.new()
	lines.name = "EdgeLines"
	lines.mesh = st_white_lines.commit()
	lines.material_override = white_mat
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)

	if has_red:
		var red_mat := StandardMaterial3D.new()
		red_mat.albedo_color = Color(0.84, 0.14, 0.14)
		red_mat.roughness = 0.72
		red_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var km_r := MeshInstance3D.new()
		km_r.name = "KerbsRed"
		km_r.mesh = st_kerb_red.commit()
		km_r.material_override = red_mat
		km_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(km_r)

	if has_white_kerb:
		var km_w := MeshInstance3D.new()
		km_w.name = "KerbsWhite"
		km_w.mesh = st_kerb_white.commit()
		km_w.material_override = white_mat
		km_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(km_w)


func _build_start_finish_and_grid() -> void:
	var p0 := points[0]
	var t0 := tangents[0]
	var r0 := rights[0]
	var hw := widths[0] * 0.5
	var start_basis := Basis(r0, ups[0], -t0).orthonormalized()

	# Karierte Start-/Ziellinie
	var line_root := Node3D.new()
	line_root.name = "StartFinish"
	line_root.transform = Transform3D(start_basis, p0 + ups[0] * 0.035)
	add_child(line_root)

	var cols := 12
	var rows := 2
	var cell_w := (widths[0] - 0.3) / float(cols)
	var cell_l := 0.7
	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.95, 0.95, 0.95)
	w_mat.roughness = 0.7
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.08, 0.08, 0.1)
	b_mat.roughness = 0.75

	var cell_mesh := BoxMesh.new()
	cell_mesh.size = Vector3(cell_w, 0.015, cell_l)
	for row in range(rows):
		for col in range(cols):
			var sq := MeshInstance3D.new()
			sq.mesh = cell_mesh
			sq.material_override = w_mat if ((row + col) % 2 == 0) else b_mat
			sq.position = Vector3(
				-hw + 0.15 + cell_w * (float(col) + 0.5),
				0.0,
				(float(row) - 0.5) * cell_l
			)
			sq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			line_root.add_child(sq)

	# Startbogen (Pfeiler + rotes Banner)
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.42, 4.4, 0.42)
	var left_p := MeshInstance3D.new()
	left_p.mesh = pillar_mesh
	left_p.material_override = w_mat
	left_p.position = Vector3(-(hw + 1.0), 2.2, 0.0)
	line_root.add_child(left_p)

	var right_p := MeshInstance3D.new()
	right_p.mesh = pillar_mesh
	right_p.material_override = w_mat
	right_p.position = Vector3(hw + 1.0, 2.2, 0.0)
	line_root.add_child(right_p)

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.84, 0.14, 0.14)
	banner_mat.roughness = 0.55
	var banner_mesh := BoxMesh.new()
	banner_mesh.size = Vector3(widths[0] + 2.4, 0.9, 0.35)
	var banner := MeshInstance3D.new()
	banner.mesh = banner_mesh
	banner.material_override = banner_mat
	banner.position = Vector3(0.0, 4.2, 0.0)
	line_root.add_child(banner)

	# Aufgemalte Startboxen hinter der Startlinie
	var box_bar_front := BoxMesh.new()
	box_bar_front.size = Vector3(1.5, 0.012, 0.12)
	var box_bar_side := BoxMesh.new()
	box_bar_side.size = Vector3(0.12, 0.012, 1.35)
	for s_idx in range(6):
		var back_dist := 3.5 + float(s_idx) * 2.8
		var lat_off: float = -1.8 if (s_idx % 2 == 0) else 1.8
		var slot := Node3D.new()
		slot.transform = Transform3D(start_basis, p0 - t0 * back_dist + r0 * lat_off + ups[0] * 0.025)
		add_child(slot)

		var f_bar := MeshInstance3D.new()
		f_bar.mesh = box_bar_front
		f_bar.material_override = w_mat
		f_bar.position = Vector3(0.0, 0.0, -0.65)
		f_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(f_bar)

		var l_bar := MeshInstance3D.new()
		l_bar.mesh = box_bar_side
		l_bar.material_override = w_mat
		l_bar.position = Vector3(-0.7, 0.0, 0.0)
		l_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(l_bar)

		var r_bar := MeshInstance3D.new()
		r_bar.mesh = box_bar_side
		r_bar.material_override = w_mat
		r_bar.position = Vector3(0.7, 0.0, 0.0)
		r_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(r_bar)


func _is_clear_of_track(pos: Vector3, ignore_idx: int, min_extra_clearance: float) -> bool:
	var n := points.size()
	var step: int = 2 if n > 400 else 1
	for j in range(0, n, step):
		var d_idx := absi(j - ignore_idx)
		d_idx = mini(d_idx, n - d_idx)
		# Benachbarte Punkte derselben Gerade/Kurve nicht blockieren
		if cum_dist.size() > 0:
			var arc := absf(cum_dist[j] - cum_dist[ignore_idx])
			arc = minf(arc, total_length - arc)
			if arc < 12.0:
				continue
		var min_d := widths[j] * 0.5 + min_extra_clearance
		if pos.distance_squared_to(points[j]) < min_d * min_d:
			return false
	return true


func _build_barriers_and_trees() -> void:
	var n := points.size()
	var barrier_body := StaticBody3D.new()
	barrier_body.name = "RunoffBarriers"
	add_child(barrier_body)

	var wall_transforms: Array[Transform3D] = []
	var tree_transforms: Array[Transform3D] = []

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var wall_dist_step := 4.5
	var next_wall_s := 0.0
	var next_tree_s := 0.0

	for i in range(n):
		var s := cum_dist[i]
		var hw := widths[i] * 0.5
		var p := points[i]
		var r := rights[i]
		var t := tangents[i]

		# Unsichtbare Leitplanken + rot-weisse Reifenbloecke in Kurven
		if s >= next_wall_s:
			next_wall_s = s + wall_dist_step
			for side_v in [-1.0, 1.0]:
				var side: float = float(side_v)
				var bp: Vector3 = p + r * (side * (hw + 3.6))
				if _is_clear_of_track(bp, i, 2.2):
					var col := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(0.6, 1.6, wall_dist_step + 0.8)
					col.shape = box
					col.transform = Transform3D(Basis(r, ups[i], -t).orthonormalized(), bp + ups[i] * 0.8)
					barrier_body.add_child(col)

					# Sichtbare Schutzbande in scharfen Kurven (oder jede 2. Sektion)
					if absf(kappas[i]) > 0.035 or (int(s / wall_dist_step) % 2 == 0):
						var b_xf := Transform3D(Basis(r, ups[i], -t).orthonormalized(), bp + ups[i] * 0.42)
						wall_transforms.append(b_xf)

		# Dekorative Low-Poly Baeume (weit ausserhalb der Strecke, extrem leicht fuer Flex 5)
		if s >= next_tree_s:
			next_tree_s = s + 14.0
			for side_v in [-1.0, 1.0]:
				var side: float = float(side_v)
				if rng.randf() < 0.65:
					var offset_d: float = hw + rng.randf_range(9.5, 22.0)
					var tp: Vector3 = p + r * (side * offset_d)
					if _is_clear_of_track(tp, i, 7.0):
						var sc := rng.randf_range(0.85, 1.45)
						var basis := Basis.IDENTITY.scaled(Vector3(sc, sc, sc)).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
						tree_transforms.append(Transform3D(basis, tp))

	# MultiMesh fuer Schutzbanden (minimaler GPU-Aufwand)
	if wall_transforms.size() > 0:
		var mm_w := MultiMesh.new()
		mm_w.transform_format = MultiMesh.TRANSFORM_3D
		mm_w.use_colors = true
		mm_w.instance_count = wall_transforms.size()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(0.45, 0.82, 3.1)
		mm_w.mesh = b_mesh
		for idx in range(wall_transforms.size()):
			mm_w.set_instance_transform(idx, wall_transforms[idx])
			mm_w.set_instance_color(idx, Color(0.86, 0.16, 0.16) if (idx % 2 == 0) else Color(0.95, 0.95, 0.94))
		var w_mat := StandardMaterial3D.new()
		w_mat.vertex_color_use_as_albedo = true
		w_mat.roughness = 0.42
		var mmi_w := MultiMeshInstance3D.new()
		mmi_w.name = "SafetyBarriers"
		mmi_w.multimesh = mm_w
		mmi_w.material_override = w_mat
		add_child(mmi_w)

	# MultiMesh fuer Baeume (Stamm + Krone = nur 2 Draw Calls!)
	if tree_transforms.size() > 0:
		var mm_trunk := MultiMesh.new()
		mm_trunk.transform_format = MultiMesh.TRANSFORM_3D
		mm_trunk.instance_count = tree_transforms.size()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.22
		trunk_mesh.bottom_radius = 0.34
		trunk_mesh.height = 2.6
		trunk_mesh.radial_segments = 12
		mm_trunk.mesh = trunk_mesh

		var mm_leaf := MultiMesh.new()
		mm_leaf.transform_format = MultiMesh.TRANSFORM_3D
		mm_leaf.instance_count = tree_transforms.size()
		# Rounded, layered canopy silhouette instead of a low-poly cone.
		var leaf_mesh := SphereMesh.new()
		leaf_mesh.radius = 2.0
		leaf_mesh.height = 4.6
		leaf_mesh.radial_segments = 16
		leaf_mesh.rings = 10
		mm_leaf.mesh = leaf_mesh

		for idx in range(tree_transforms.size()):
			var xf := tree_transforms[idx]
			var sc_y := xf.basis.y.length()
			mm_trunk.set_instance_transform(idx, Transform3D(xf.basis, xf.origin + Vector3.UP * (1.3 * sc_y)))
			mm_leaf.set_instance_transform(idx, Transform3D(xf.basis, xf.origin + Vector3.UP * (4.3 * sc_y)))

		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.36, 0.24, 0.14)
		trunk_mat.roughness = 0.95
		var mmi_t := MultiMeshInstance3D.new()
		mmi_t.name = "TreeTrunks"
		mmi_t.multimesh = mm_trunk
		mmi_t.material_override = trunk_mat
		add_child(mmi_t)

		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color(0.14, 0.34, 0.16)
		leaf_mat.roughness = 0.88
		leaf_mat.metallic = 0.0
		var mmi_l := MultiMeshInstance3D.new()
		mmi_l.name = "TreeCrowns"
		mmi_l.multimesh = mm_leaf
		mmi_l.material_override = leaf_mat
		add_child(mmi_l)


func find_closest_index(world_pos: Vector3, hint_idx: int) -> Dictionary:
	var n := points.size()
	if n == 0:
		return {"idx": 0, "dist": 0.0}

	var best_idx := posmod(hint_idx, n)
	var best_d2 := INF
	if hint_idx >= 0:
		var window := mini(35, n / 2)
		for off in range(-window, window + 1):
			var idx := posmod(hint_idx + off, n)
			var delta_pos: Vector3 = world_pos - points[idx]
			if not has_elevation:
				delta_pos.y = 0.0
			var d2: float = delta_pos.length_squared()
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx

	# Falls sehr weit entfernt, einmal komplett suchen
	if best_d2 > 225.0:
		for idx in range(n):
			var delta_pos: Vector3 = world_pos - points[idx]
			if not has_elevation:
				delta_pos.y = 0.0
			var d2: float = delta_pos.length_squared()
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx

	return {"idx": best_idx, "dist": sqrt(best_d2)}
