@icon("res://addons/at-icons/node3d/person_body.svg")
class_name PlayerModel
extends Node3D
## Visual wrapper around an imported character model.
##
## Encapsulation rule: parent scenes reference this root node and talk to it
## through this script's API. They never reach into the packed scene's
## internals — exported node references cannot be assigned across a
## packed-scene boundary in the editor anyway. The one internal reference
## (the AnimationPlayer) lives here, where that structure is this scene's
## own business.

@export_category("Nodes")
## The imported model's AnimationPlayer. This reference is declared in
## player_model.tscn via the node_paths marker, since the Inspector picker
## will not offer nodes inside the instance.
@export var anim: AnimationPlayer

@export_category("Character")
## Yaw offset from the model's native facing to Godot's forward (-Z).
## The soldier mesh natively faces +Z and its transform bakes a 180° yaw,
## so PI keeps the rest pose facing -Z. Set 0.0 if the character renders
## facing away from its aim point.
@export var forward_yaw_offset: float = PI

@export_category("Tuning")

@export_group("Turning")
## Exponential turn rate toward the aim point (higher = snappier).
@export var turn_speed: float = 20.0

@export_group("Animation")
## Crossfade duration between clips.
@export var blend: float = 0.15


func _ready() -> void:
	if anim == null:
		push_error("PlayerModel: assign the anim node export (see player_model.tscn).")
		return
	for clip: StringName in [&"idle", &"walk", &"sprint"]:
		var a := anim.get_animation(clip)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
	anim.play(&"idle")


## Plays a locomotion clip with a crossfade and speed scaling
## (scale playback with movement speed to reduce foot sliding).
func play_clip(clip: StringName, speed_scale: float = 1.0) -> void:
	if anim == null:
		return
	if anim.current_animation != clip:
		anim.play(clip, blend)
	anim.speed_scale = speed_scale


## Smoothly turns the model to face a world-space point (yaw only).
func face_toward(world_point: Vector3, delta: float) -> void:
	var d := world_point - global_position
	d.y = 0.0
	if d.length_squared() < 1e-6:
		return
	var target_yaw := atan2(-d.x, -d.z) + forward_yaw_offset
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))
