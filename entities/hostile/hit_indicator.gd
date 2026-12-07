@icon("res://addons/at-icons/node3d/scoreboard.svg")
class_name ZombieHitIndicator
extends GPUParticles3D
## One-shot floating damage number above a zombie.
##
## Duplicates its TextMesh and material so each zombie owns its own text and
## colour instead of sharing the scene resources between instances.

@export var normal_color: Color = Color(1.0, 0.85, 0.3, 1.0)
@export var critical_color: Color = Color(1.0, 0.2, 0.15, 1.0)

var _text_mesh: TextMesh
var _material: StandardMaterial3D


func _ready() -> void:
	emitting = false
	_text_mesh = draw_pass_1 as TextMesh
	if _text_mesh != null:
		_text_mesh = _text_mesh.duplicate() as TextMesh
		draw_pass_1 = _text_mesh
	_material = material_override as StandardMaterial3D
	if _material != null:
		_material = _material.duplicate() as StandardMaterial3D
		# Particles draw the TextMesh per instance, so only the material can aim it at the camera.
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material_override = _material


## Pops the number for one hit, tinted by critical or not.
func show_damage(amount: float, critical: bool = false) -> void:
	if _text_mesh == null:
		return
	_text_mesh.text = str(roundi(amount))
	var color := critical_color if critical else normal_color
	if _material != null:
		_material.albedo_color = color
		_material.emission = color
	emitting = false
	restart()
	emitting = true
