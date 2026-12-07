@icon("res://addons/at-icons/node3d/carnival_mask.svg")
class_name VisionMask
extends Node3D
## Presenter for the player vision cone.
##
## Owns the triangulated fan, the top-down mask SubViewport and the world-XZ
## dimming quad. Callers calculate visibility (VisibilityPolygon/PlayerVision)
## and hand over ordered world endpoints; this node only builds geometry, keeps
## the mask camera over the observer, sizes the mask to the fan and pushes
## material uniforms.
##
## The mask's world→UV mapping has one owner: this script derives the mask axes
## from the mask camera basis and pushes them as uniforms, so the shader never
## hard-codes an orientation.

## Mask coverage margin over the fan extent, so edge fragments never land
## outside the mask and read as unseen.
const MASK_MARGIN := 2.2

@export_category("Nodes")
@export var sub_viewport: SubViewport
@export var mask_camera: Camera3D
@export var fan_mesh: MeshInstance3D
@export var debug_fan: MeshInstance3D
@export var dim_quad: MeshInstance3D

@export_category("Dimming")
@export_range(0.0, 1.0, 0.01) var dim_strength: float = 0.75
@export_range(0.0, 1.0, 0.01) var desaturation: float = 0.6
## Radius around the observer that is never dimmed, so the player and its
## immediate surroundings stay lit regardless of cone heading.
@export var always_visible_radius: float = 2.5

@export_category("Mask")
## Minimum world units covered by the square mask. The mask auto-expands past
## this to fit the fan, so the cone never clips at the mask edge.
@export var mask_world_size: float = 32.0

@export_category("Debug")
@export var show_debug_fan: bool = false
@export var show_mask_preview: bool = false

var _configured := false
var _fan: ImmediateMesh
var _dim_material: ShaderMaterial


func _ready() -> void:
	if not visible:
		visible = true
	if sub_viewport == null or mask_camera == null or fan_mesh == null \
			or debug_fan == null or dim_quad == null:
		push_error("VisionMask: assign the viewport, camera, fan, debug fan and dim quad node exports in the Inspector.")
		return
	_fan = fan_mesh.mesh as ImmediateMesh
	_dim_material = dim_quad.material_override as ShaderMaterial
	if _fan == null or _dim_material == null:
		push_error("VisionMask: FanMesh needs an ImmediateMesh and DimQuad a ShaderMaterial.")
		return
	if sub_viewport.size.x != sub_viewport.size.y:
		# One mask size drives both UV axes, so a non-square target would skew it.
		push_error("VisionMask: the mask SubViewport must be square, got %s." % sub_viewport.size)
	# Runtime assignment: a serialized ViewportTexture does not survive reloads.
	_dim_material.set_shader_parameter(&"mask_texture", sub_viewport.get_texture())
	# World→UV axes from the mask camera basis: uv.u runs along camera right and
	# uv.v along down-the-target, both projected onto XZ. For the authored
	# top-down basis that is world +X and +Z; deriving it keeps the mapping true
	# if the basis ever changes.
	var camera_basis := mask_camera.global_basis
	_dim_material.set_shader_parameter(&"mask_axis_u", Vector2(camera_basis.x.x, camera_basis.x.z))
	_dim_material.set_shader_parameter(&"mask_axis_v", Vector2(-camera_basis.y.x, -camera_basis.y.z))
	_push_dim_uniforms(Vector2.ZERO, mask_world_size)
	debug_fan.visible = show_debug_fan
	_configured = true
	if show_mask_preview:
		_build_mask_preview()


func update_visibility(points: PackedVector3Array, observer: Vector3) -> void:
	# Single failure mode: unusable input or an unconfigured node leaves the
	# previous fan untouched, so a degenerate tick never blanks the screen.
	if not _configured or points.size() < 2:
		return
	var observer_xz := Vector2(observer.x, observer.z)
	# Endpoints already include the sight margin past their hits, so the wall
	# footprint itself lands inside the lit region.
	var extent := 0.0
	for point in points:
		extent = maxf(extent, Vector2(point.x, point.z).distance_to(observer_xz))
	var world_size := maxf(mask_world_size, extent * MASK_MARGIN)
	# The fan datablock is rebuilt in place: no nodes, textures or arrays are
	# created here. VisibilityPolygon's query and result array are the
	# per-physics-tick allocations, on the caller side.
	_fan.clear_surfaces()
	_fan.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size() - 1:
		_fan.surface_add_vertex(observer)
		_fan.surface_add_vertex(points[i])
		_fan.surface_add_vertex(points[i + 1])
	_fan.surface_end()
	# Only X/Z follow: the scene owns the camera's height and basis, which the
	# UV axes above were derived from.
	mask_camera.position = Vector3(observer.x, mask_camera.position.y, observer.z)
	mask_camera.size = world_size
	_push_dim_uniforms(observer_xz, world_size)
	debug_fan.visible = show_debug_fan


func _push_dim_uniforms(center: Vector2, world_size: float) -> void:
	_dim_material.set_shader_parameter(&"mask_center", center)
	_dim_material.set_shader_parameter(&"mask_world_size", world_size)
	_dim_material.set_shader_parameter(&"dim_strength", dim_strength)
	_dim_material.set_shader_parameter(&"desaturation", desaturation)
	_dim_material.set_shader_parameter(&"min_visible_radius", always_visible_radius)


func _build_mask_preview() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := TextureRect.new()
	rect.texture = sub_viewport.get_texture()
	rect.position = Vector2.ZERO
	rect.size = Vector2(256, 256)
	layer.add_child(rect)
	add_child(layer)
