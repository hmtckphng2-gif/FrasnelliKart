extends Control

var _track_pts: PackedVector2Array = PackedVector2Array()
var _kart_pos: Vector2 = Vector2.ZERO
var _min_pt: Vector2 = Vector2.ZERO
var _scale_f: float = 1.0
var _offset: Vector2 = Vector2.ZERO


func setup(points_3d: Array[Vector3]) -> void:
	_track_pts.clear()
	if points_3d.size() < 2:
		return

	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	for p in points_3d:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
		_track_pts.append(Vector2(p.x, p.z))

	_min_pt = Vector2(min_x, min_z)
	_recalc_transform(max_x - min_x, max_z - min_z)


func _recalc_transform(raw_span_x: float = -1.0, raw_span_z: float = -1.0) -> void:
	if _track_pts.size() < 2:
		return
	var min_x: float = _track_pts[0].x
	var max_x: float = _track_pts[0].x
	var min_z: float = _track_pts[0].y
	var max_z: float = _track_pts[0].y
	if raw_span_x < 0.0 or raw_span_z < 0.0:
		for p in _track_pts:
			min_x = minf(min_x, p.x)
			max_x = maxf(max_x, p.x)
			min_z = minf(min_z, p.y)
			max_z = maxf(max_z, p.y)
		_min_pt = Vector2(min_x, min_z)
		raw_span_x = max_x - min_x
		raw_span_z = max_z - min_z
	var span_x: float = maxf(raw_span_x, 1.0)
	var span_z: float = maxf(raw_span_z, 1.0)
	var pad: float = 16.0
	var avail: Vector2 = size - Vector2(pad * 2.0, pad * 2.0)
	_scale_f = maxf(minf(avail.x / span_x, avail.y / span_z), 0.01)
	var drawn_sz: Vector2 = Vector2(span_x, span_z) * _scale_f
	_offset = (size - drawn_sz) * 0.5
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _track_pts.size() >= 2:
		_recalc_transform()


func update_kart(world_pos: Vector3) -> void:
	_kart_pos = Vector2(world_pos.x, world_pos.z)
	queue_redraw()


func _map_pt(p: Vector2) -> Vector2:
	return (p - _min_pt) * _scale_f + _offset


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.11, 0.72), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.18), false, 1.5)

	if _track_pts.size() < 2:
		return

	var poly: PackedVector2Array = PackedVector2Array()
	for p in _track_pts:
		poly.append(_map_pt(p))
	poly.append(poly[0])
	draw_polyline(poly, Color(0.86, 0.88, 0.92, 0.92), 3.0, true)

	# Start/Ziel-Markierung (weiss)
	draw_circle(poly[0], 4.5, Color(1.0, 1.0, 1.0, 1.0))
	# Kart-Position (rot)
	draw_circle(_map_pt(_kart_pos), 5.0, Color(0.95, 0.22, 0.20, 1.0))
