extends SceneTree

const TrackGeneratorScript = preload("res://scripts/track_generator.gd")


func _initialize() -> void:
	_test_nearest_point_uses_elevation_when_available()
	print("Track geometry smoke tests passed.")
	quit(0)


func _test_nearest_point_uses_elevation_when_available() -> void:
	var track: Node = TrackGeneratorScript.new()
	track.points.append(Vector3(0.0, 0.0, 0.0))
	track.points.append(Vector3(0.0, 5.0, 0.0))
	track.points.append(Vector3(20.0, 0.0, 0.0))
	track.has_elevation = true
	var elevated_result: Dictionary = track.find_closest_index(Vector3(0.0, 4.7, 0.0), 0)
	assert(int(elevated_result["idx"]) == 1, "3D nearest-point search should select the matching elevation.")

	track.has_elevation = false
	var planar_result: Dictionary = track.find_closest_index(Vector3(0.0, 4.7, 0.0), 0)
	assert(int(planar_result["idx"]) == 0, "Legacy flat tracks should continue to ignore elevation.")
