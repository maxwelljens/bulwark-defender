@icon("res://addons/at-icons/node3d/person_body.svg")
class_name PlayerModel
extends Node3D
## Visual wrapper around an imported character model.
##
## Encapsulation rule: parent scenes reference this root node and talk to it
## through this script's API. They never reach into the packed scene's
## internals — exported node references cannot be assigned across a
## packed-scene boundary in the editor anyway. The internal references live
## here, where that structure is this scene's own business.

const ARM_RIGHT_BONE := &"arm-right"
const AIM_POSE_YAW_DEGREES := 60.0

@export_category("Nodes")
## The imported model's AnimationPlayer. This reference is declared in
## player_model.tscn via the node_paths marker, since the Inspector picker
## will not offer nodes inside the instance.
@export var anim: AnimationPlayer
## Imported character skeleton, used to blend the one-handed aim pose.
@export var skeleton: Skeleton3D
## Hand attachment point; set_weapon() instantiates weapon models below it.
@export var weapon_socket: Node3D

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

var _weapon_data: WeaponData
var _weapon_model: Node3D
var _weapon_visual: WeaponVisual
var _arm_bone := -1


func _ready() -> void:
	# Run after the AnimationPlayer so the aim pose can override this frame's bone pose.
	process_priority = 1
	if anim == null:
		push_error("PlayerModel: assign the anim node export (see player_model.tscn).")
		return
	for clip: StringName in [&"idle", &"walk", &"sprint"]:
		var a := anim.get_animation(clip)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
	anim.play(&"idle")


func _process(_delta: float) -> void:
	if _weapon_data == null or _arm_bone < 0 or skeleton == null:
		return
	# Animation rewrites the bone each frame; apply the fixed one-handed aim pose.
	var aim := Quaternion(Vector3.UP, deg_to_rad(AIM_POSE_YAW_DEGREES))
	skeleton.set_bone_pose_rotation(_arm_bone, aim)


## Shows the weapon model in the hand socket, or clears it when data is null.
func set_weapon(data: WeaponData) -> void:
	if data == _weapon_data:
		return
	_weapon_data = data
	_restore_arm_pose()
	if _weapon_model != null:
		_weapon_model.queue_free()
		_weapon_model = null
	_weapon_visual = null
	if data == null or data.model_scene == null or weapon_socket == null:
		return
	var model := data.model_scene.instantiate() as Node3D
	if model == null:
		return
	_weapon_model = model
	weapon_socket.add_child(model)
	model.position = data.attachment_position
	model.rotation_degrees = data.attachment_rotation_degrees
	model.scale = data.attachment_scale
	_weapon_visual = model as WeaponVisual
	if _weapon_visual != null:
		_weapon_visual.configure_fire_audio(data)
	else:
		push_warning("PlayerModel: weapon model scene is not a WeaponVisual; fire effects are disabled.")
	if skeleton != null:
		_arm_bone = skeleton.find_bone(ARM_RIGHT_BONE)


## Delegates the mounted weapon's shot presentation. This is the single hook
## future firing code should call.
func play_fire_effects() -> void:
	if _weapon_visual != null:
		_weapon_visual.play_fire_effects()


func _restore_arm_pose() -> void:
	if _arm_bone >= 0 and skeleton != null:
		skeleton.set_bone_pose_rotation(_arm_bone, Quaternion.IDENTITY)
	_arm_bone = -1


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
