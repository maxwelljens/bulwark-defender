@tool
extends EditorScenePostImport

const Lib := preload("res://addons/collision_generator/collision_lib.gd")


func _post_import(scene: Node) -> Node:
	var profiles := Lib.load_profiles()
	Lib.process_scene(scene, get_source_file(), profiles)
	return scene
