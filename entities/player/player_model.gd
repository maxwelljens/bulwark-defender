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
## Bones the full-body fire clip must not take from locomotion.
const FIRE_OVERLAY_EXCLUDED_BONES := ["root", "leg-left", "leg-right"]
## Animation process order: higher priority runs later in the frame, so the aim
## pose overrides locomotion and the fire overlay overrides the aim pose.
const LOCOMOTION_PRIORITY := 0
const AIM_PRIORITY := 1
const FIRE_OVERLAY_PRIORITY := 2

@export_category("Nodes")
## The imported model's AnimationPlayer. This reference is declared in
## player_model.tscn via the node_paths marker, since the Inspector picker
## will not offer nodes inside the instance.
@export var anim: AnimationPlayer
## Imported character skeleton, used to blend the one-handed aim pose.
@export var skeleton: Skeleton3D
## Hand attachment point; set_weapon() instantiates weapon models below it.
@export var weapon_socket: Node3D
## Damage feedback overlay on the character meshes.
@export var hit_flash: HitFlash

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
## One-shot upper-body clip played per shot; it also animates the right arm.
@export var fire_clip: StringName = &"holding-right-shoot"
## Crossfade into and out of the fire overlay.
@export var fire_blend: float = 0.05
## Playback speed of the fire overlay.
@export var fire_clip_speed: float = 1.0
## One-shot death clip; the corpse pose holds after it ends.
@export var death_clip: StringName = &"die"

var _weapon_data: WeaponData
var _weapon_model: Node3D
var _weapon_visual: WeaponVisual
var _arm_bone := -1
## Upper-body-only fire player; runs after the imported locomotion player.
var _fire_player: AnimationPlayer
## Seconds left before the fixed aim pose may take the right arm back.
var _fire_time_left := 0.0
## Set by play_death(); makes locomotion and aim-pose updates no-ops.
var _dead := false


func _ready() -> void:
	# Run after the AnimationPlayer so the aim pose can override this frame's bone pose.
	process_priority = AIM_PRIORITY
	if anim == null:
		push_error("PlayerModel: assign the anim node export (see player_model.tscn).")
		return
	anim.process_priority = LOCOMOTION_PRIORITY
	for clip: StringName in [&"idle", &"walk", &"sprint"]:
		var a := anim.get_animation(clip)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
	anim.play(&"idle")
	var death := anim.get_animation(death_clip)
	if death != null:
		death.loop_mode = Animation.LOOP_NONE
	_setup_fire_overlay()


## The imported GLB ships a single full-body AnimationPlayer, so playing the fire
## clip on it would stop the legs mid-stride. This second runtime player holds a
## torso/head/arm-only copy and processes after the locomotion player, so it
## overrides just the upper body while idle/walk/sprint keep running underneath.
func _setup_fire_overlay() -> void:
	var source := anim.get_animation(fire_clip)
	if source == null:
		push_warning("PlayerModel: fire_clip is missing from the imported animations.")
		return
	var filtered := source.duplicate(true) as Animation
	filtered.loop_mode = Animation.LOOP_NONE
	for i in range(filtered.get_track_count() - 1, -1, -1):
		var bone := str(filtered.track_get_path(i)).get_slice(":", 1)
		if bone in FIRE_OVERLAY_EXCLUDED_BONES:
			filtered.remove_track(i)
	_fire_player = AnimationPlayer.new()
	_fire_player.name = "FireOverlay"
	# Higher priority = later internal process = the overlay pose wins.
	_fire_player.process_priority = FIRE_OVERLAY_PRIORITY
	add_child(_fire_player)
	_fire_player.root_node = NodePath("..")
	var library := AnimationLibrary.new()
	library.add_animation(fire_clip, filtered)
	_fire_player.add_animation_library(&"", library)
	_fire_player.animation_finished.connect(_on_fire_animation_finished)


func _process(delta: float) -> void:
	if _dead:
		return
	if _fire_time_left > 0.0:
		_fire_time_left -= delta
		return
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
		_weapon_visual.configure(data)
	else:
		push_warning("PlayerModel: weapon model scene is not a WeaponVisual; fire effects are disabled.")
	if skeleton != null:
		_arm_bone = skeleton.find_bone(ARM_RIGHT_BONE)


## Delegates the mounted weapon's shot presentation. This is the single hook
## future firing code should call.
func play_fire_effects() -> void:
	if _weapon_visual != null:
		_weapon_visual.play_fire_effects()


## Delegates the mounted weapon's reload voices and spent-magazine drop.
func play_reload_sound(stream: AudioStream) -> void:
	if _weapon_visual != null:
		_weapon_visual.play_reload_sound(stream)


func play_magazine_eject() -> void:
	if _weapon_visual != null:
		_weapon_visual.play_magazine_eject()


## Plays the character's damage feedback. The controller calls this instead of
## reaching into this packed scene's HitFlash node.
func pulse_hit_flash() -> void:
	if hit_flash != null:
		hit_flash.pulse()


## Plays the death clip once on the main player. Locomotion and the aim pose are
## locked out afterwards so the corpse pose is final; the fire overlay stops.
func play_death() -> void:
	if anim == null or _dead:
		return
	_dead = true
	_fire_time_left = 0.0
	if _fire_player != null:
		_fire_player.stop()
	anim.speed_scale = 1.0
	if anim.has_animation(death_clip):
		anim.play(death_clip, blend)


## Restarts the upper-body fire overlay. Locomotion keeps running underneath.
func play_fire_animation() -> void:
	if _fire_player == null or _dead:
		return
	_fire_player.stop()
	_fire_player.play(fire_clip, fire_blend)
	_fire_player.speed_scale = fire_clip_speed
	_fire_time_left = maxf(_fire_player.current_animation_length / fire_clip_speed, fire_blend)


## Ends the aim-pose suppression as soon as the clip completes. _fire_time_left
## stays as a fallback for a clip that is stopped before finishing.
func _on_fire_animation_finished(_anim_name: StringName) -> void:
	_fire_time_left = 0.0
	_fire_player.stop()


func _restore_arm_pose() -> void:
	if _arm_bone >= 0 and skeleton != null:
		skeleton.set_bone_pose_rotation(_arm_bone, Quaternion.IDENTITY)
	_arm_bone = -1


## Plays a locomotion clip with a crossfade and speed scaling
## (scale playback with movement speed to reduce foot sliding).
func play_clip(clip: StringName, speed_scale: float = 1.0) -> void:
	if anim == null or _dead:
		return
	if anim.current_animation != clip:
		anim.play(clip, blend)
	anim.speed_scale = speed_scale


## World-space unit XZ direction the visual currently faces (toward the cursor).
## Subtracts forward_yaw_offset: rotation.y targets the model's native facing,
## which is offset from Godot's forward (-Z).
func facing_direction() -> Vector3:
	var dir := Basis(Vector3.UP, global_rotation.y - forward_yaw_offset) * Vector3.FORWARD
	dir.y = 0.0
	return dir.normalized()


## Smoothly turns the model to face a world-space point (yaw only).
func face_toward(world_point: Vector3, delta: float) -> void:
	var d := world_point - global_position
	d.y = 0.0
	if d.length_squared() < 1e-6:
		return
	var target_yaw := atan2(-d.x, -d.z) + forward_yaw_offset
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))
