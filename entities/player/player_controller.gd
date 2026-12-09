@icon("res://addons/at-icons/node3d/chess_king.svg")
extends CharacterBody3D
## CRPG / twin-stick style controller.
## - WASD moves relative to the fixed aerial camera (screen-relative).
## - The mouse aim point is the intersection of the cursor ray with the XZ
##   plane at the player's height — pure math, ignoring all scene geometry.
## - Only PlayerModel yaws to face the cursor; the root (and thus the camera)
##   keeps a fixed orientation.

@export_category("References")
## The character's model scene root (PlayerModel). It owns its own visuals —
## animations and facing — and is driven through its script API, so nothing
## outside the model scene reaches into the packed scene's internals.
@export var model: PlayerModel
@export var camera: Camera3D
@export var sfx: PlayerSFX

@export_category("Movement")
@export var walk_speed: float = 2.0
@export var sprint_speed: float = 4.0
@export var acceleration: float = 24.0
@export var gravity: float = 20.0

@export_category("Tuning")

@export_group("Movement Feel")
## Horizontal speed below which the character counts as idle.
@export var moving_threshold: float = 0.15

## World-space cursor point on the player's XZ plane. Useful for aiming weapons later.
var aim_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	if model == null or camera == null:
		push_error("PlayerController: assign the model and camera node exports in the Inspector.")
		set_physics_process(false)
		return
	aim_point = global_position + Vector3(0, 0, -1)


func _physics_process(delta: float) -> void:
	_move(delta)
	_update_aim()
	_face_aim(delta)
	_update_animation()


func _move(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	# Screen-relative directions from the camera basis, flattened onto XZ.
	var fwd := -camera.global_basis.z
	fwd.y = 0.0
	var right := camera.global_basis.x
	right.y = 0.0
	if fwd.length_squared() < 1e-8 or right.length_squared() < 1e-8:
		return
	fwd = fwd.normalized()
	right = right.normalized()
	var dir := right * input.x + fwd * -input.y
	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	var sprinting := Input.is_action_pressed(&"sprint") and dir.length_squared() > 0.0
	var speed := sprint_speed if sprinting else walk_speed
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()


func _update_aim() -> void:
	# Pure math on the cursor ray, deliberately not a raycast: visual obstacles
	# never block the aim point.
	aim_point = PlayerAim.plane_point(
		camera, global_position.y, get_viewport().get_mouse_position()
	)


func _face_aim(delta: float) -> void:
	model.face_toward(aim_point, delta)


func _update_animation() -> void:
	var horiz := Vector2(velocity.x, velocity.z).length()
	var desired: StringName
	if horiz < moving_threshold:
		desired = &"idle"
	elif Input.is_action_pressed(&"sprint"):
		desired = &"sprint"
	else:
		desired = &"walk"
	# Scale playback with actual speed to reduce foot sliding.
	var speed_scale := 1.0
	if desired == &"walk":
		speed_scale = clampf(horiz / walk_speed, 0.6, 1.4)
	elif desired == &"sprint":
		speed_scale = clampf(horiz / sprint_speed, 0.6, 1.4)
	model.play_clip(desired, speed_scale)


## Duck-typed CombatContract damage entry point. Health is not implemented
## yet, so damage is ignored and only hit-flash feedback plays; zombies call
## this when a melee strike lands. Future health plugs in here.
func take_damage(_amount: float, _critical: bool = false) -> void:
	model.pulse_hit_flash()
	if sfx != null:
		sfx.play_hurt()
