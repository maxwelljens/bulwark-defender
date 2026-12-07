@icon("res://addons/at-icons/node3d/ammunition.svg")
class_name PlayerWeapon
extends Node
## Hold-to-fire weapon controller: spends magazine rounds and launches physical
## projectiles from an offset above the body centre toward the cursor point.
##
## Critical hits are authorised at impact time through the projectile's
## critical_check hook (is_critical_hit_allowed), never at spawn time.

## Hostile head hurtboxes only.
const HEAD_MASK := 32

@export_category("Nodes")
@export var body: CharacterBody3D
@export var camera: Camera3D
@export var model: PlayerModel
@export var inventory: PlayerInventory
@export var hud: PlayerHUD

@export_category("Input")
## Input action held to fire.
@export var trigger_action: StringName = &"fire"

@export_category("Tuning")
## Height above the body origin that the cursor aims at. The orthographic
## cursor ray would otherwise send centre-of-mass shots sideways.
@export var aim_height_offset: float = 0.5

var _cooldown := 0.0


func _ready() -> void:
	if body == null or camera == null or model == null or inventory == null or hud == null:
		push_error("PlayerWeapon: assign the body, camera, model, inventory and hud exports.")
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_crosshair_lock()
	if _cooldown > 0.0 or hud.is_inventory_open() or not Input.is_action_pressed(trigger_action):
		return
	var item := inventory.get_active_weapon()
	if item == null or item.rounds_in_magazine <= 0:
		return
	var data := inventory.get_active_weapon_data()
	if data == null or data.projectile_scene == null:
		return
	_fire(item, data)


func _fire(item: Item, data: WeaponData) -> void:
	var projectile := data.projectile_scene.instantiate() as Projectile
	if projectile == null:
		push_warning("PlayerWeapon: projectile scene root is not a Projectile.")
		return
	item.set_rounds(item.rounds_in_magazine - 1)
	_cooldown = data.fire_interval
	model.play_fire_animation()
	model.play_fire_effects()
	get_tree().call_group(
		CombatContract.ZOMBIE_GROUP,
		CombatContract.NOTIFY_NOISE,
		body.global_position,
		data.noise_radius,
	)

	var target := aim_target()
	# Horizontal spawn offset follows the flattened aim so the shot stays on
	# the intended XZ line while rising to aim_height_offset.
	var flat := target - body.global_position
	flat.y = 0.0
	var spawn := body.global_position + Vector3.UP * 0.5
	if flat.length_squared() > 0.0:
		spawn += flat.normalized() * 0.35
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(projectile)
	projectile.global_position = spawn
	projectile.critical_check = is_critical_hit_allowed
	projectile.launch(
		(target - spawn).normalized(),
		data.projectile_speed,
		data.damage,
		data.critical_multiplier,
	)


## World point the shot aims at: the cursor's XZ point raised to
## aim_height_offset above the body.
func aim_target() -> Vector3:
	return PlayerAim.aim_target(
		camera, body.global_position.y, get_viewport().get_mouse_position(), aim_height_offset
	)


## Locks the crosshair while the cursor ray is over a critical (head) hitbox.
## Obstacles in front of the head are ignored here; the shot itself still has to
## reach the zombie.
func _update_crosshair_lock() -> void:
	hud.set_crosshair_locked(_locks_on_head(_head_ray()))


## Head-only cursor ray, shared by the crosshair lock and the impact-time check.
func _head_ray() -> Dictionary:
	return PlayerAim.ray_query(
		camera, get_viewport().get_mouse_position(), HEAD_MASK, [body.get_rid()]
	)


## Projectile hook: the crosshair must be over this zombie's head hitbox right
## now. A wall, vehicle or other body between the camera and the head never
## invalidates it; the projectile's own collision decides whether it lands.
func is_critical_hit_allowed(hitbox: Node) -> bool:
	if hitbox == null:
		return false
	var head := _head_ray()
	if not _locks_on_head(head):
		return false
	return CombatContract.find_damage_target(head["collider"] as Node) \
		== CombatContract.find_damage_target(hitbox)


## Whether the cursor ray is over a critical hitbox.
func _locks_on_head(head: Dictionary) -> bool:
	return not head.is_empty() and CombatContract.is_critical_hitbox(head["collider"])

