@icon("res://addons/at-icons/node3d/boxing_glove.svg")
class_name HitFlash
extends Node3D
## Hit feedback overlay: a red fresnel pulse that fades out over flash_duration.
##
## Rendering only; damage logic and its triggering stay with the caller. The
## overlay is composed with MaterialChain, so it stacks in front of the
## occluded outline instead of replacing it. Application is deferred one idle
## frame so a parent that builds its visual subtree in its own _ready (Item)
## still gets covered, and so OccludedOutline has already appended its outline.
## Meshes added under the target later trigger one more deferred rescan.
##
## OccludedOutline's chain rewrite can replace the inserted copies, so
## _write_level resolves the live tagged links instead of the returned objects.

const TAG := &"hit_flash"

@export_category("References")
## Visual root containing the entity's MeshInstance3D nodes.
@export var target: Node3D
## Overlay preset. The file ships at level 1.0; inserted copies start at 0.
@export var flash_material: ShaderMaterial = preload("res://shaders/fresnel_overlay.tres")

@export_category("Timing")
## Seconds for the level to fall from full back to invisible.
@export var flash_duration: float = 0.25

var _installed: Array = []
var _level := 0.0
var _dirty := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		MaterialChain.clear_installed(_installed)


func _ready() -> void:
	if target == null or flash_material == null:
		push_error("HitFlash: assign the target and flash material.")
		return
	set_process(false)
	get_tree().node_added.connect(_on_node_added)
	_apply.call_deferred()


## Snaps the flash to full brightness and restarts the decay, even mid-fade.
func pulse() -> void:
	_apply()
	_level = 1.0
	_write_level(_level)
	set_process(true)


func _process(delta: float) -> void:
	_level = maxf(_level - delta / maxf(flash_duration, 0.001), 0.0)
	_write_level(_level)
	if _level <= 0.0:
		set_process(false)


func _on_node_added(node: Node) -> void:
	if _dirty or not MaterialChain.is_mesh_under(target, node):
		return
	_dirty = true
	_apply.call_deferred()


func _apply() -> void:
	_dirty = false
	MaterialChain.insert_overlay(target, flash_material, _installed, TAG)
	_write_level(_level)


## Writes the fresnel level to every live tagged link. OccludedOutline's chain
## rewrite can replace the inserted copies, so the rendered chain is resolved
## per installed entry; animating cached copies would miss it.
func _write_level(level: float) -> void:
	for entry in _installed:
		for link in MaterialChain.live_tagged(entry, TAG):
			var material := link as ShaderMaterial
			if material != null:
				material.set_shader_parameter(&"level", level)
