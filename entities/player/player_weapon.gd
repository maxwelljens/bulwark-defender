@icon("res://addons/at-icons/node/gun.svg")
class_name PlayerWeapon
extends Node
## Hold-to-fire weapon controller: spends magazine rounds and launches physical
## projectiles from an offset above the body centre toward the cursor point.
##
## Also owns the reload state machine: a timed reload with one active-reload
## attempt. Landing the second press inside the weapon's notch finishes the
## reload at once and marks the loaded rounds as gold (Item.bonus_rounds); a
## miss slows the remaining tail by failed_reload_penalty. Firing is blocked
## while reloading, and switching weapons cancels it.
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
## Player event sounds for reload feedback; optional.
@export var sfx: PlayerSFX

@export_category("Input")
## Input action held to fire.
@export var trigger_action: StringName = &"fire"

@export_category("Tuning")
## Height above the body origin that the cursor aims at. The orthographic
## cursor ray would otherwise send centre-of-mass shots sideways.
@export var aim_height_offset: float = 0.5

## --- Reload state (read by the HUD; the reload state machine drives these) ---
## Emitted when a reload begins; carries the timing the UI needs to place the
## active-reload notch: total seconds, window start and window length.
signal reload_started(reload_time: float, window_start: float, window_length: float)
## Emitted when a reload finishes on its own (normal or post-failure tail).
signal reload_completed
## Emitted when a reload is aborted (weapon switch or death).
signal reload_cancelled
## Second press landed inside the notch: reload finished instantly, newly
## loaded rounds carry the active-reload damage bonus.
signal active_reload_succeeded
## Second press landed outside the notch: the reload continues at the failed
## pace (remaining time multiplied by the weapon's failed_reload_penalty).
signal active_reload_failed

## True while a reload is running.
var is_reloading := false
## Pointer position along the reload bar: 0..1, monotonic — it slows after a
## failed active reload but never jumps back.
var reload_progress := 0.0

var _cooldown := 0.0

## Seconds on the reload clock, including the failed tail. Never rewinds.
var _reload_elapsed := 0.0
var _reload_item: Item
var _reload_data: WeaponData
## True once the reload's single active-reload attempt has been spent.
var _attempted := false
## Reload-clock time of the failed attempt; -1 until an attempt fails.
var _fail_time := -1.0
## Progress frozen at the failure; -1 until an attempt fails.
var _fail_progress := -1.0


func _ready() -> void:
	if sfx == null and get_parent() != null:
		# short-cut: the scene may not assign it yet; drop this when it does.
		sfx = get_parent().get_node_or_null("SFX") as PlayerSFX
	if body == null or camera == null or model == null or inventory == null or hud == null:
		push_error("PlayerWeapon: assign the body, camera, model, inventory and hud exports.")
		set_physics_process(false)
		return
	inventory.changed.connect(_on_inventory_changed)


func _exit_tree() -> void:
	if sfx != null:
		sfx.stop_reload_fail_loop()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"reload") or inventory == null:
		return
	if is_reloading:
		_attempt_active_reload()
	else:
		_begin_reload()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_crosshair_lock()
	if is_reloading:
		_tick_reload(delta)
		return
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
	# Gold rounds sit on top of the stack and fire first, at bonus damage.
	var gold := item.bonus_rounds > 0
	if gold:
		item.bonus_rounds -= 1
	var damage := data.damage + (data.active_reload_damage_bonus if gold else 0.0)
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
		damage,
		data.critical_multiplier,
	)


## --- Reload -------------------------------------------------------------


## Starts a reload when the magazine has a deficit and the reserve can fill it.
func _begin_reload() -> void:
	var item := inventory.get_active_weapon()
	if item == null:
		return
	var data := item.data as WeaponData
	if data == null or data.reload_time <= 0.0:
		return
	if item.rounds_in_magazine < 0 or item.rounds_in_magazine >= data.magazine_size:
		return
	if inventory.reserve_rounds(data.caliber) <= 0:
		return

	is_reloading = true
	reload_progress = 0.0
	_reload_elapsed = 0.0
	_reload_item = item
	_reload_data = data
	_attempted = false
	_fail_time = -1.0
	_fail_progress = -1.0
	reload_started.emit(
		data.reload_time, data.active_reload_window_start, data.active_reload_window_length
	)
	model.play_reload_sound(data.reload_start_sound)
	model.play_magazine_eject()


## Advances the reload clock and the bar. Pre-failure the bar is
## elapsed/reload_time; after a failure it freezes at p_f and then runs the
## extended tail, so it slows but never jumps back.
func _tick_reload(delta: float) -> void:
	var data := _reload_data
	if data == null:
		_cancel_reload()
		return
	_reload_elapsed += delta
	if _fail_time < 0.0:
		reload_progress = minf(_reload_elapsed / data.reload_time, 1.0)
		if _reload_elapsed >= data.reload_time:
			_finish_reload(false)
		return

	var tail := (data.reload_time - _fail_time) * maxf(data.failed_reload_penalty, 1.0)
	if tail <= 0.0:
		reload_progress = 1.0
		_finish_reload(false)
		return
	var ran := clampf((_reload_elapsed - _fail_time) / tail, 0.0, 1.0)
	reload_progress = _fail_progress + (1.0 - _fail_progress) * ran
	if ran >= 1.0:
		_finish_reload(false)


## The reload's single active-reload attempt: inside the notch the reload
## finishes now, outside it the remaining time is extended.
func _attempt_active_reload() -> void:
	var data := _reload_data
	if data == null or _attempted:
		return
	_attempted = true
	var window_end := data.active_reload_window_start + data.active_reload_window_length
	if _reload_elapsed >= data.active_reload_window_start and _reload_elapsed <= window_end:
		_finish_reload(true)
		return

	_fail_time = _reload_elapsed
	_fail_progress = minf(_reload_elapsed / data.reload_time, 1.0)
	reload_progress = _fail_progress
	active_reload_failed.emit()
	if sfx != null:
		sfx.play_active_reload_fail()
		sfx.start_reload_fail_loop()


## Fills the magazine from the reserve (most depleted first, top-up style).
## Active rounds only are gold: the extra damage rides on newly loaded rounds.
func _finish_reload(active: bool) -> void:
	var item := _reload_item
	var data := _reload_data
	var drawn := 0
	_stop_reload()
	is_reloading = false
	reload_progress = 1.0
	if is_instance_valid(item) and data != null:
		drawn = inventory.draw_reserve_rounds(
			data.caliber, maxi(data.magazine_size - item.rounds_in_magazine, 0)
		)
		if active:
			item.bonus_rounds += drawn
		item.set_rounds(item.rounds_in_magazine + drawn)
	if active:
		active_reload_succeeded.emit()
	if sfx != null and active:
		sfx.play_active_reload_success()
	if data != null:
		model.play_reload_sound(data.reload_complete_sound)
	reload_completed.emit()


## Aborts the reload without moving ammo.
func _cancel_reload() -> void:
	if not is_reloading:
		return
	_stop_reload()
	is_reloading = false
	reload_progress = 0.0
	reload_cancelled.emit()


## Clears the running reload's bookkeeping and its fail loop.
func _stop_reload() -> void:
	if sfx != null:
		sfx.stop_reload_fail_loop()
	_reload_item = null
	_reload_data = null
	_reload_elapsed = 0.0
	_attempted = false
	_fail_time = -1.0
	_fail_progress = -1.0


## Switching the active weapon mid-reload aborts it.
func _on_inventory_changed() -> void:
	if is_reloading and inventory.get_active_weapon() != _reload_item:
		_cancel_reload()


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
