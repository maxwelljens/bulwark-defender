@icon("res://addons/at-icons/node3d/glass_pane.svg")
class_name GleamOverlay
extends Node3D
## Persistent interactable gleam: overlays shaders/highlight.tres on a visual root.
##
## Rendering only. The shader animates from TIME, so there is no per-frame code
## here. The overlay is composed with MaterialChain, so it stacks in front of the
## occluded outline instead of replacing it. Application is deferred one idle
## frame so a parent that builds its visual subtree in its own _ready (Item)
## still gets covered, and so OccludedOutline has already appended its outline.
## Meshes added under the target later trigger one more deferred rescan.
##
## OccludedOutline's chain rewrite can replace the inserted copies, so
## set_enabled resolves the live tagged links instead of the objects returned.

const TAG := &"gleam"

@export_category("References")
## Visual root containing the entity's MeshInstance3D nodes.
@export var target: Node3D
## Animated gleam preset; it is duplicated once per surface.
@export var gleam_material: ShaderMaterial = preload("res://shaders/highlight.tres")

var _installed: Array = []
## Authored shine_color alpha of gleam_material, restored by set_enabled(true).
var _base_alpha := 1.0
var _enabled := true
var _dirty := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		MaterialChain.clear_installed(_installed)


func _ready() -> void:
	if target == null or gleam_material == null:
		push_error("GleamOverlay: assign the target and gleam material.")
		return
	var color: Variant = gleam_material.get_shader_parameter(&"shine_color")
	if color is Color:
		_base_alpha = (color as Color).a
	get_tree().node_added.connect(_on_node_added)
	_apply.call_deferred()


func _on_node_added(node: Node) -> void:
	if _dirty or not MaterialChain.is_mesh_under(target, node):
		return
	_dirty = true
	_apply.call_deferred()


func _apply() -> void:
	_dirty = false
	MaterialChain.insert_overlay(target, gleam_material, _installed, TAG)
	if not _enabled:
		set_enabled(false)


## Persistent on/off state: zeroes or restores the shine_color alpha (the
## shader's ALPHA multiplies by it) on every live tagged link. OccludedOutline's
## chain rewrite can replace the inserted copies, so the rendered chain is
## resolved per installed entry; animating the cached copies would miss it.
## Rendering only, and it unlinks no materials, so the occluded outline chain
## survives.
func set_enabled(value: bool) -> void:
	_enabled = value
	for entry in _installed:
		for link in MaterialChain.live_tagged(entry, TAG):
			var material := link as ShaderMaterial
			if material == null:
				continue
			var color: Variant = material.get_shader_parameter(&"shine_color")
			if not (color is Color):
				continue
			var shade := color as Color
			shade.a = _base_alpha if value else 0.0
			material.set_shader_parameter(&"shine_color", shade)
