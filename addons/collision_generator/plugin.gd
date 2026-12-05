@tool
extends EditorPlugin

const Lib := preload("res://addons/collision_generator/collision_lib.gd")

const ASSIGN_ITEM := "Collision Generator: Assign Import Script to All Models"
const REIMPORT_ITEM := "Collision Generator: Reimport All Models"
const VALIDATE_ITEM := "Collision Generator: Validate Collisions"


func _enter_tree() -> void:
	add_tool_menu_item(ASSIGN_ITEM, _on_assign)
	add_tool_menu_item(REIMPORT_ITEM, _on_reimport)
	add_tool_menu_item(VALIDATE_ITEM, _on_validate)


func _exit_tree() -> void:
	remove_tool_menu_item(ASSIGN_ITEM)
	remove_tool_menu_item(REIMPORT_ITEM)
	remove_tool_menu_item(VALIDATE_ITEM)


func _on_assign() -> void:
	var changed := PackedStringArray()
	var target := "import_script/path=\"%s\"" % Lib.IMPORT_SCRIPT_PATH
	for path: String in Lib.list_model_files():
		var import_file := path + ".import"
		var text := FileAccess.get_file_as_string(import_file)
		if text.is_empty():
			push_warning("Collision Generator: cannot read " + import_file)
			continue
		var lines := text.split("\n")
		var script_idx := -1
		var params_idx := -1
		for i in lines.size():
			if lines[i].begins_with("import_script/path="):
				script_idx = i
				break
			if lines[i] == "[params]":
				params_idx = i
		if script_idx != -1:
			if lines[script_idx] == target:
				continue
			lines[script_idx] = target
		elif params_idx != -1:
			lines.insert(params_idx + 1, target)
		else:
			push_warning("Collision Generator: no [params] section in " + import_file)
			continue
		var file := FileAccess.open(import_file, FileAccess.WRITE)
		if file == null:
			push_warning("Collision Generator: cannot write " + import_file)
			continue
		file.store_string("\n".join(lines))
		file.close()
		changed.append(path)

	print("Collision Generator: assigned import script to %d model(s)." % changed.size())
	if not changed.is_empty():
		EditorInterface.get_resource_filesystem().reimport_files(changed)


func _on_reimport() -> void:
	var files := Lib.list_model_files()
	print("Collision Generator: reimporting %d model(s)." % files.size())
	EditorInterface.get_resource_filesystem().reimport_files(files)


func _on_validate() -> void:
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

	var report := PackedStringArray()
	report.append("Collision Generator validation")
	report.append("Assets: %d, OK: %d, failed: %d, load errors: %d" % [total, ok_count, failures.size(), load_errors.size()])
	for profile: String in per_profile:
		report.append("  %s: %d" % [profile, per_profile[profile]])
	for failure in failures:
		report.append("  FAIL " + failure)
	for error in load_errors:
		report.append("  LOAD ERROR " + error)
	for line in report:
		print(line)

	var summary := PackedStringArray()
	summary.append("%d assets, %d OK, %d failed, %d load errors" % [total, ok_count, failures.size(), load_errors.size()])
	for profile: String in per_profile:
		summary.append("%s: %d" % [profile, per_profile[profile]])
	for i in mini(failures.size(), 15):
		summary.append(failures[i])
	if failures.size() > 15:
		summary.append("... and %d more (see Output)" % (failures.size() - 15))

	var dialog := AcceptDialog.new()
	dialog.title = "Collision Validation"
	dialog.dialog_text = "\n".join(summary)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(800, 500))
