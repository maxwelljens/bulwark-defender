@icon("res://addons/at-icons/node3d/troll.svg")
class_name Zombie
extends CharacterBody3D
## First-pass zombie: senses the player, navigates to them, and plays a melee
## attack that deals attack_damage through the player's take_damage entry
## point. Future bleeding will be inflicted from that same strike through
## PlayerStats.inflict_status.
##
## Movement is routed through the NavigationAgent3D avoidance simulation while
## avoidance is enabled: agent.velocity carries the desired velocity and the
## velocity_computed safe velocity is what moves the body. No state may call
## move_and_slide() directly in that mode, or the safe velocity is fought.

signal player_spotted
signal attack_performed
signal died

enum Variant { STRAGGLER, HUNTER }

const GRAVITY := 9.8
## world | vehicle: only these obstruct the sight ray.
const SIGHT_BLOCKER_MASK := 1 | 2
const SIGHT_INTERVAL := 0.25
## Player root to player head; the models are roughly 0.7 m tall.
const PLAYER_HEAD_HEIGHT := 0.4
const ATTACK_CLIP := &"attack-melee-right"
const DEATH_CLEANUP_DELAY := 3.0

@export_category("Behaviour")
@export var variant: Variant = Variant.STRAGGLER

@export_category("Nodes")
@export var agent: NavigationAgent3D
@export var anim: AnimationPlayer
@export var vision_area: Area3D
## Hearing sensor area: notify_noise() accepts at the larger of the weapon
## radius and this area's shape radius.
@export var hearing_area: Area3D
## Shape inside hearing_area whose cylinder/sphere radius is the hearing radius.
@export var hearing_shape: CollisionShape3D
@export var footsteps: ZombieFootsteps3D
@export var speech: ZombieSpeech3D
@export var sound_effects: ZombieSoundEffects3D
@export var head_hitbox: ZombieHitbox
@export var hit_indicator: ZombieHitIndicator
## Dissolves the corpse before the free. Null keeps the plain delayed free.
@export var glow_dissolve: GlowDissolve
## Damage feedback overlay pulsed from take_damage().
@export var hit_flash: HitFlash

@export_category("Tuning")
@export var max_health: float = 100.0
@export var move_speed: float = 2.2
@export var turn_speed: float = 8.0
@export var attack_range: float = 0.8
@export var attack_interval: float = 1.1
## Damage per melee strike, applied through the player's combat entry point.
@export var attack_damage: float = 12.0
## Radius around the spawn point a straggler wanders within.
@export var straggler_pace_radius: float = 2.0
@export var straggler_pace_interval: float = 6.0

var health: float = 0.0
var aware: bool = false
var dead: bool = false

var _player: Node3D
var _spawn_position: Vector3
var _attack_cooldown := 0.0
var _attacking := false
var _sense_timer := 0.0
var _pace_target := Vector3.ZERO
var _pace_timer := 0.0
var _pace_pause := 0.0
var _has_pace_target := false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	health = max_health
	_spawn_position = global_position
	_configure_loops()
	_play_clip(&"idle")
	_pace_pause = randf_range(0.5, 2.0)
	aware = variant == Variant.HUNTER
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)
	if agent == null or anim == null or vision_area == null:
		push_error("Zombie: assign the agent, anim and vision_area exports.")
		set_physics_process(false)
		return
	agent.velocity_computed.connect(_on_velocity_computed)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if not aware:
		if variant == Variant.STRAGGLER:
			_sense_timer -= delta
			if _sense_timer <= 0.0:
				_sense_timer = SIGHT_INTERVAL
				if _can_see_player():
					_spot()
		_wander(delta)
		return

	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	if _player == null:
		_stop(delta)
		return
	if _attacking:
		_halt(delta)
		return
	if _horizontal_distance_to(_player.global_position) <= attack_range \
			and _has_attack_line():
		_stop(delta)
		_turn_toward(_player.global_position, delta)
		if _attack_cooldown <= 0.0:
			_attack()
		return
	agent.target_position = _player.global_position
	_move_along_path(move_speed, delta)


## Called by PlayerWeapon through the zombies group.
func notify_noise(noise_position: Vector3, radius: float) -> void:
	if dead or aware:
		return
	if global_position.distance_to(noise_position) <= maxf(radius, _hearing_radius()):
		_spot()


## Authored hearing sensor radius, or 0 when no round shape is assigned.
func _hearing_radius() -> float:
	if hearing_shape == null or hearing_shape.shape == null:
		return 0.0
	if hearing_shape.shape is CylinderShape3D:
		return (hearing_shape.shape as CylinderShape3D).radius
	if hearing_shape.shape is SphereShape3D:
		return (hearing_shape.shape as SphereShape3D).radius
	return 0.0


func take_damage(amount: float, critical: bool = false) -> void:
	if dead:
		return
	health -= amount
	_spot()
	if hit_flash != null:
		hit_flash.pulse()
	if sound_effects != null:
		sound_effects.play_hit()
	if speech != null:
		speech.play_event(ZombieSpeech3D.Event.DAMAGE)
	if hit_indicator != null:
		hit_indicator.show_damage(amount, critical)
	if health <= 0.0:
		_die()


func _spot() -> void:
	if aware:
		return
	aware = true
	player_spotted.emit()
	if speech != null:
		speech.play_event(ZombieSpeech3D.Event.SPOTTED)


func _attack() -> void:
	_attack_cooldown = attack_interval
	_attacking = anim.has_animation(ATTACK_CLIP)
	if _attacking:
		anim.stop()
		anim.play(ATTACK_CLIP)
	if sound_effects != null:
		sound_effects.play_attack()
	if speech != null:
		speech.play_event(ZombieSpeech3D.Event.ATTACK)
	# Route the strike through the shared combat protocol so the player applies
	# real damage (health, hit feedback, future bleeding).
	if _player != null and _player.has_method(CombatContract.TAKE_DAMAGE):
		_player.call(CombatContract.TAKE_DAMAGE, attack_damage, false)
	attack_performed.emit()


func _die() -> void:
	dead = true
	health = 0.0
	died.emit()
	set_deferred(&"collision_layer", 0)
	set_deferred(&"collision_mask", 0)
	if head_hitbox != null:
		head_hitbox.set_deferred(&"collision_layer", 0)
	if vision_area != null:
		vision_area.set_deferred(&"monitoring", false)
	if hearing_area != null:
		hearing_area.set_deferred(&"monitoring", false)
	if agent != null:
		# Leave the avoidance simulation: an inert corpse must not be dodged as
		# if it were still chasing. Deferred so the server is not touched from
		# inside a damage call; the callback is dead-gated until it lands.
		agent.set_deferred(&"avoidance_enabled", false)
	velocity = Vector3.ZERO
	# The body stops calling move_and_slide, so get_real_velocity() keeps its
	# last value and the stride tracker would keep emitting steps forever.
	if footsteps != null:
		footsteps.deactivate()
	if anim != null:
		anim.stop()
		if anim.has_animation(&"die"):
			anim.play(&"die")
	if sound_effects != null:
		sound_effects.play_death()
	if speech != null:
		speech.play_event(ZombieSpeech3D.Event.DEATH)
	get_tree().create_timer(DEATH_CLEANUP_DELAY).timeout.connect(_begin_cleanup)


func _begin_cleanup() -> void:
	if glow_dissolve == null:
		queue_free()
		return
	glow_dissolve.finished.connect(queue_free, CONNECT_ONE_SHOT)
	glow_dissolve.start()


func _wander(delta: float) -> void:
	if _pace_pause > 0.0:
		_pace_pause -= delta
		_stop(delta)
		return
	var reached := _has_pace_target \
		and _horizontal_distance_to(_pace_target) <= 0.35
	if not _has_pace_target or reached or _pace_timer <= 0.0:
		if _has_pace_target:
			_pace_pause = randf_range(1.5, 3.5)
		_pace_target = _spawn_position + Vector3(
			randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)
		).normalized() * randf_range(0.0, straggler_pace_radius)
		_pace_timer = straggler_pace_interval
		_has_pace_target = true
		_stop(delta)
		return
	_pace_timer -= delta
	agent.target_position = _pace_target
	_move_along_path(move_speed * 0.5, delta)


func _can_see_player() -> bool:
	if _player == null or not vision_area.overlaps_body(_player):
		return false
	return _has_attack_line()


## Unobstructed line from the zombie head to the player head through world and
## vehicle geometry only, so an aware zombie cannot melee through a wall.
func _has_attack_line() -> bool:
	if _player == null:
		return false
	var from := head_hitbox.global_position if head_hitbox != null else global_position
	var query := PhysicsRayQueryParameters3D.create(
		from,
		_player.global_position + Vector3.UP * PLAYER_HEAD_HEIGHT,
		SIGHT_BLOCKER_MASK,
		[get_rid()],
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _move_along_path(speed: float, delta: float) -> void:
	var direction := agent.get_next_path_position() - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		# The authored navmesh sits above the body, so the first 3D waypoint is
		# never "reached"; skip to the first waypoint with horizontal distance.
		for point: Vector3 in agent.get_current_navigation_path():
			var offset := point - global_position
			offset.y = 0.0
			if offset.length_squared() > 0.01:
				direction = offset
				break
	var desired := Vector3.ZERO
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()
		desired = direction * speed
		rotation.y = lerp_angle(
			rotation.y,
			atan2(-direction.x, -direction.z),
			1.0 - exp(-turn_speed * delta),
		)
	_apply_horizontal_velocity(desired, delta)


## Applies the desired horizontal velocity. With avoidance enabled the agent is
## the only mover: the intent goes into agent.velocity and _on_velocity_computed
## performs the move, so nothing else calls move_and_slide() in that mode.
func _apply_horizontal_velocity(desired: Vector3, delta: float) -> void:
	_fall(delta)
	if agent.avoidance_enabled:
		agent.velocity = Vector3(desired.x, velocity.y, desired.z)
	else:
		velocity.x = desired.x
		velocity.z = desired.z
		move_and_slide()
		_update_locomotion_clip()


## Safe velocity from the avoidance simulation. The 2D avoidance used by ground
## units solves XZ only, so vertical velocity stays owned by _fall().
func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if dead:
		return
	velocity.x = safe_velocity.x
	velocity.z = safe_velocity.z
	move_and_slide()
	_update_locomotion_clip()


## Walk or idle from the motion the body actually achieved, never from the
## steering intent: a zombie whose safe velocity is zeroed against a neighbour
## would otherwise march on the spot. The threshold is
## SurfaceFootstepTracker.MIN_SPEED so the clip and the footstep cadence agree
## on what counts as moving.
func _update_locomotion_clip() -> void:
	if _attacking or dead:
		return
	var real := get_real_velocity()
	if Vector2(real.x, real.z).length() >= SurfaceFootstepTracker.MIN_SPEED:
		_play_clip(&"walk")
	else:
		_play_clip(&"idle")


func _stop(delta: float) -> void:
	_halt(delta)
	_play_clip(&"idle")


func _halt(delta: float) -> void:
	_apply_horizontal_velocity(Vector3.ZERO, delta)


func _fall(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta


func _turn_toward(point: Vector3, delta: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() <= 0.0001:
		return
	rotation.y = lerp_angle(
		rotation.y,
		atan2(-direction.x, -direction.z),
		1.0 - exp(-turn_speed * delta),
	)


func _horizontal_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func _play_clip(clip: StringName) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	if anim.current_animation != clip:
		anim.play(clip)


func _configure_loops() -> void:
	if anim == null:
		return
	for clip: StringName in [&"idle", &"walk"]:
		var animation := anim.get_animation(clip)
		if animation != null:
			animation.loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [ATTACK_CLIP, &"die"]:
		var animation := anim.get_animation(clip)
		if animation != null:
			animation.loop_mode = Animation.LOOP_NONE


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == ATTACK_CLIP:
		_attacking = false
