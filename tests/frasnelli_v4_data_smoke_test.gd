extends SceneTree

const TrackGeneratorScript = preload("res://scripts/track_generator.gd")
const TRACK_PATH := "res://data/frasnelli_v4.json"


func _initialize() -> void:
	_test_lidar_track_data_loads()
	print("Frasnelli v4 LiDAR data smoke test passed.")
	quit(0)


func _test_lidar_track_data_loads() -> void:
	var track: Variant = TrackGeneratorScript.new()
	assert(track.call("_try_load_frasnelli_json", TRACK_PATH), "v4 track JSON should load.")
	assert(track.points.size() == 998, "The reconstructed centerline must keep all 998 samples.")
	assert(track.terrain_grid.size() == 106, "The DTM terrain grid must contain 106 rows.")
	assert(track.terrain_grid[0].size() == 171, "The DTM terrain grid must contain 171 columns.")
	track.call("_compute_frames_and_curvature")
	assert(track.has_elevation, "The 3D centerline must activate elevation-aware geometry.")
	assert(track.ups.size() == 998, "A surface frame must be generated for every centerline sample.")
	assert(track.total_length > 997.0, "The reconstructed 3D centerline must retain the real track scale.")
	track.free()
