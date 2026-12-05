extends SceneTree

const Lib := preload("res://addons/collision_generator/collision_lib.gd")


func _init() -> void:
	var profiles := Lib.load_profiles()
	var files := Lib.list_model_files()
	var total := 0
	var ok_count := 0
	var per_profile: Dictionary = {}
	var failures: Array[String] = []
	var load_errors: Array[String] = []

	for path: String in files:
		var packed := load(path) as PackedScene
		if packed == null:
			load_errors.append(path)
			continue
		var inst := packed.instantiate()
		var result := Lib.audit_scene(inst, path, profiles)
		inst.free()
		total += 1
		var profile := String(result["profile"])
		per_profile[profile] = int(per_profile.get(profile, 0)) + 1
		if result["ok"]:
			ok_count += 1
		else:
			failures.append("%s: %s" % [path, ", ".join(PackedStringArray(result["missing"]))])

	print("Collision Generator validation")
	print("Assets: %d, OK: %d, failed: %d, load errors: %d" % [total, ok_count, failures.size(), load_errors.size()])
	for profile: String in per_profile:
		print("  %s: %d" % [profile, per_profile[profile]])
	for failure in failures:
		print("  FAIL " + failure)
	for error in load_errors:
		print("  LOAD ERROR " + error)

	quit(0 if failures.is_empty() and load_errors.is_empty() else 1)
