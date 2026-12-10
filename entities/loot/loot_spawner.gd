@tool
@icon("res://addons/at-icons/node3d/pouch.svg")
class_name LootSpawner
extends Node3D
## Rolls items from a weighted LootTable at its own position. Spawns once at
## startup; spawn() is the future wave-trigger API.
##
## In the editor it draws its scatter footprint: a disc of spawn_radius at the
## origin and the release point at spawn_height. The marker node is owner = null
## so it is never saved, and spawn() is guarded against the editor.

signal spawned(item: Node)

const ITEM_SCENE := preload("res://entities/loot/item.tscn")
const MARKER_SEGMENTS := 12
const MARKER_COLOR := Color(1.0, 0.85, 0.2)

@export var loot_table: LootTable
@export var spawn_count: int = 1
## Radius of the random XZ offset per item, so rolled items do not stack.
@export var spawn_radius: float = 0.5:
	set(value):
		spawn_radius = value
		_refresh_preview()
## Metres above the spawner origin that items are released from, so they drop and
## settle instead of spawning inside the floor.
@export var spawn_height: float = 0.2:
	set(value):
		spawn_height = value
		_refresh_preview()

var _marker: MeshInstance3D


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	# Deferred one idle frame: during the scene setup cascade the level root
	# still blocks add_child(), so a synchronous spawn() here fails to place
	# items. Runtime callers (the future wave trigger) call spawn() directly.
	spawn.call_deferred()


## Editor-only; rebuilds the footprint after an export change.
func _refresh_preview() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_build_preview()


## Draws the XZ scatter disc and the release line. Exposed unguarded so probes
## can call it; only _refresh_preview (editor) reaches it in normal use.
func _build_preview() -> void:
	if _marker == null or not is_instance_valid(_marker):
		_marker = MeshInstance3D.new()
		_marker.name = "EditorMarker"
		_marker.mesh = ImmediateMesh.new()
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = true
		material.albedo_color = MARKER_COLOR
		_marker.material_override = material
		# owner stays null: a script-made child is never serialized.
		add_child(_marker)
	var mesh := _marker.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for _i in MARKER_SEGMENTS:
		var a := TAU * float(_i) / MARKER_SEGMENTS
		var b := TAU * float(_i + 1) / MARKER_SEGMENTS
		mesh.surface_add_vertex(Vector3(cos(a), 0.0, sin(a)) * spawn_radius)
		mesh.surface_add_vertex(Vector3(cos(b), 0.0, sin(b)) * spawn_radius)
	var release := Vector3.UP * spawn_height
	const TICK := 0.1
	mesh.surface_add_vertex(Vector3.ZERO)
	mesh.surface_add_vertex(release)
	mesh.surface_add_vertex(release - Vector3.RIGHT * TICK)
	mesh.surface_add_vertex(release + Vector3.RIGHT * TICK)
	mesh.surface_add_vertex(release - Vector3.FORWARD * TICK)
	mesh.surface_add_vertex(release + Vector3.FORWARD * TICK)
	mesh.surface_end()


func spawn() -> void:
	# @tool: _ready also runs on editor scene load; spawning there would inject
	# real items into the open level and into anything saved from it.
	if Engine.is_editor_hint():
		return
	if loot_table == null:
		return
	for _i in spawn_count:
		var data := loot_table.roll()
		if data == null:
			continue
		var item := ITEM_SCENE.instantiate() as Item
		# Set before entering the tree so Item builds the right model.
		item.data = data
		var parent: Node = get_tree().current_scene
		if parent == null:
			parent = get_tree().root
		parent.add_child(item)
		var offset := Vector2.RIGHT.rotated(randf() * TAU) * randf() * spawn_radius
		item.global_position = global_position + Vector3(offset.x, spawn_height, offset.y)
		# Full-range Euler on every axis: no two drops land the same way up.
		item.basis = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
		spawned.emit(item)
