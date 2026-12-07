@icon("res://addons/at-icons/node3d/skull.svg")
class_name GlowDissolve
extends Node3D
## Dissolves an entity's visual subtree with shaders/glow_dissolve.tres before
## the entity is freed.
##
## The caller owns the death timeline: this component only plays the dissolve
## once, from intact to gone, and reports `finished`. The shader is used as a
## MeshInstance3D material override, which replaces the mesh's surfaces and
## their next_pass chain, so an OccludedOutline contour does not linger on a
## dissolving body. That override carries the source surface's albedo texture,
## colour, roughness and metallic, so the body keeps its textured look while
## it burns. The shared resource is never mutated: every mesh gets its own
## duplicate.

signal finished

## Shared dissolve resource; every mesh gets a duplicate of it.
const DISSOLVE_MATERIAL: ShaderMaterial = preload("res://shaders/glow_dissolve.tres")
## The shader front spans about half the mesh extent; the margin hides the last
## sliver of geometry at dissolve_amount = 1.
const FRONT_EXTENT_SAFETY := 1.2

@export_category("References")
## Visual root containing the entity's MeshInstance3D nodes.
@export var target: Node3D

@export_category("Behaviour")
## Seconds for dissolve_amount to travel from 0 to 1.
@export var dissolve_duration: float = 1.0

var _materials: Array[ShaderMaterial] = []
var _elapsed := 0.0


func _ready() -> void:
	set_process(false)


func start() -> void:
	if target == null:
		push_error("GlowDissolve: assign the target visual root.")
		# A misconfigured component must not leave its caller waiting forever.
		finished.emit()
		return
	_materials.clear()
	var meshes: Array[MeshInstance3D] = []
	if target is MeshInstance3D:
		meshes.append(target as MeshInstance3D)
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	for mesh: MeshInstance3D in meshes:
		_apply_to_mesh(mesh)
	if _materials.is_empty():
		finished.emit()
		return
	_elapsed = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var amount := clampf(_elapsed / maxf(dissolve_duration, 0.001), 0.0, 1.0)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"dissolve_amount", amount)
	if amount >= 1.0:
		set_process(false)
		finished.emit()


func _apply_to_mesh(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return
	var material := DISSOLVE_MATERIAL.duplicate() as ShaderMaterial
	var source := mesh.material_override
	if source == null and mesh.mesh.get_surface_count() > 0:
		source = mesh.get_active_material(0)
	# OccludedOutline hands back a duplicated BaseMaterial3D, so the live
	# material still carries the imported texture.
	if source is BaseMaterial3D:
		var base := source as BaseMaterial3D
		material.set_shader_parameter(&"albedo_texture", base.albedo_texture)
		material.set_shader_parameter(&"albedo_color", base.albedo_color)
		material.set_shader_parameter(&"roughness", base.roughness)
		material.set_shader_parameter(&"metallic", base.metallic)
	var direction: Vector3 = material.get_shader_parameter(&"direction")
	material.set_shader_parameter(
		&"front_extent",
		maxf(
			mesh.get_aabb().size.dot(direction.normalized())
				* 0.5 * FRONT_EXTENT_SAFETY,
			0.05,
		),
	)
	material.set_shader_parameter(&"seed", randf_range(0.0, 100.0))
	material.set_shader_parameter(&"dissolve_amount", 0.0)
	mesh.material_override = material
	_materials.append(material)
