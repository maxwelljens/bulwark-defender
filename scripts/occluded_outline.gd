@icon("res://addons/at-icons/node/boolean_intersect.svg")
extends Node
## Renders an inverted-hull outline only where the target's meshes are occluded.
##
## Attach as a child of an entity and assign its visual root. Imported materials
## are duplicated before their stencil settings and next-pass chain are changed.

const STENCIL_REFERENCE := 1

@export_category("References")
## Visual root containing the entity's MeshInstance3D nodes.
@export var target: Node3D

@export_category("Appearance")
## Shared outline resource. It is duplicated once per component instance.
@export var outline_material: ShaderMaterial = preload("res://shaders/outline.tres")

var _outline_material: ShaderMaterial


func _ready() -> void:
	if target == null or outline_material == null:
		push_error("OccludedOutline: assign the target and outline material.")
		return
	_outline_material = outline_material.duplicate() as ShaderMaterial
	var meshes: Array[MeshInstance3D] = []
	if target is MeshInstance3D:
		meshes.append(target as MeshInstance3D)
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	for mesh: MeshInstance3D in meshes:
		_apply_to_mesh(mesh)


func _apply_to_mesh(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return
	if mesh.material_override != null:
		var prepared := _prepare_material(mesh.material_override)
		if prepared != null:
			mesh.material_override = prepared
		return
	for surface: int in mesh.mesh.get_surface_count():
		var original := mesh.get_active_material(surface)
		if original == null:
			continue
		var prepared := _prepare_material(original)
		if prepared != null:
			mesh.set_surface_override_material(surface, prepared)


func _prepare_material(original: Material) -> Material:
	var copy := original.duplicate() as Material
	if copy is BaseMaterial3D:
		var base := copy as BaseMaterial3D
		base.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		# Mask the interior on both depth outcomes so only the expanded contour remains.
		base.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE \
			| BaseMaterial3D.STENCIL_FLAG_WRITE_DEPTH_FAIL
		base.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
		base.stencil_reference = STENCIL_REFERENCE
	else:
		push_warning(
			"OccludedOutline: only BaseMaterial3D targets are supported; "
			+ "skipping material '%s'." % original.resource_path
		)
		return null
	copy.next_pass = _copy_chain_with_outline(copy.next_pass)
	return copy


func _copy_chain_with_outline(material: Material) -> Material:
	if material == null:
		return _outline_material
	var copy := material.duplicate() as Material
	copy.next_pass = _copy_chain_with_outline(material.next_pass)
	return copy
