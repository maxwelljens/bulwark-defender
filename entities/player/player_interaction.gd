@icon("res://addons/at-icons/node3d/click.svg")
class_name PlayerInteraction
extends Node
## Player-facing glue for loot: binds the HUD to the inventory, syncs the
## active weapon visual, tracks the item or crate under the cursor, and handles
## pickup, crate opening and weapon-slot switching. No firing or reloading.

@export_category("References")
@export var body: CharacterBody3D
@export var camera: Camera3D
@export var model: PlayerModel
@export var inventory: PlayerInventory
@export var hud: PlayerHUD
@export var sfx: PlayerSFX

@export_category("Interaction")
## Maximum 3D distance from the player to a hovered or nearby item or crate.
@export var interaction_range: float = 2.5
## Window for the second E press that picks up the nearest item.
@export var double_press_interval: float = 0.3

## Item layer only: occluded loot remains hoverable behind world geometry.
const HOVER_MASK := 0b1000
## World and vehicles block player-to-item pickup, but not camera hover.
const PICKUP_OBSTACLE_MASK := 0b0011
## The orthographic camera's ray starts on the near plane, far from the player,
## so range is gated by the body-to-hit distance instead of the ray length.
const RAY_DISTANCE := 100.0

var _hovered: Item
## Crates share the item hover layer; they open instead of being picked up.
var _hovered_crate: Crate
## Last accepted cursor hit on the hovered target; sight is checked to that point.
var _hover_point: Vector3
## Start (msec) of an E sequence begun without a hover; -1 when not armed.
var _press_started: int = -1


func _ready() -> void:
	if body == null or camera == null or model == null or inventory == null or hud == null:
		push_error("PlayerInteraction: assign the body, camera, model, inventory and hud exports in the Inspector.")
		set_physics_process(false)
		return
	hud.bind_inventory(inventory)
	inventory.changed.connect(_sync_active_weapon)
	_sync_active_weapon()


func _physics_process(_delta: float) -> void:
	_update_hover()
	if Input.is_action_just_pressed(&"interact"):
		_interact()
	if Input.is_action_just_pressed(&"equip_primary"):
		inventory.set_active_slot(ItemData.EquipmentSlot.PRIMARY)
	elif Input.is_action_just_pressed(&"equip_secondary"):
		inventory.set_active_slot(ItemData.EquipmentSlot.SECONDARY)


func _sync_active_weapon() -> void:
	model.set_weapon(inventory.get_active_weapon_data())


func _update_hover() -> void:
	var target: CollisionObject3D
	if not hud.is_inventory_open():
		target = _raycast_interactable()
	var item := target as Item
	var crate := target as Crate
	if item == _hovered and crate == _hovered_crate:
		return
	_hovered = item
	_hovered_crate = crate
	# Crates stay tooltip-free, but still tint the crosshair.
	hud.set_world_hovered(item, crate != null)


func _raycast_interactable() -> CollisionObject3D:
	var exclude: Array[RID] = [body.get_rid()]
	var hit := PlayerAim.ray_query(
		camera,
		camera.get_viewport().get_mouse_position(),
		HOVER_MASK,
		exclude,
		RAY_DISTANCE,
	)
	if hit.is_empty():
		return null
	var target := hit["collider"] as CollisionObject3D
	if target is Item and (target as Item).carried:
		return null
	if not (target is Item or target.has_method(&"interact")):
		return null
	if (hit["position"] as Vector3).distance_to(body.global_position) > interaction_range:
		return null
	if not _has_line_of_sight(target, hit["position"]):
		return null
	_hover_point = hit["position"]
	return target


func _interact() -> void:
	if hud.is_inventory_open():
		return
	if _hovered_crate != null:
		if _has_line_of_sight(_hovered_crate, _hover_point):
			_hovered_crate.interact()
		_press_started = -1
		return
	if _hovered != null:
		if _has_line_of_sight(_hovered, _hover_point) and inventory.pickup(_hovered):
			_hovered = null
			hud.set_world_hovered(null)
			if sfx != null:
				sfx.play_pickup()
		# A sequence that began with a hover never double-taps.
		_press_started = -1
		return
	var now := Time.get_ticks_msec()
	if _press_started >= 0 and now - _press_started <= int(double_press_interval * 1000.0):
		_press_started = -1
		var nearest := _nearest_item()
		if nearest != null and inventory.pickup(nearest):
			if sfx != null:
				sfx.play_pickup()
		return
	_press_started = now


func _nearest_item() -> Item:
	var nearest: Item
	var best := interaction_range * interaction_range
	for node in get_tree().get_nodes_in_group(&"items"):
		var item := node as Item
		if item == null or item.carried:
			continue
		var distance := item.global_position.distance_squared_to(body.global_position)
		if distance > best or not _has_line_of_sight(item, item.global_position):
			continue
		best = distance
		nearest = item
	return nearest


## Sight is checked to a point on the target rather than its root: a crate root
## rests on the floor, so a ray to it ends on the floor and reports a block.
func _has_line_of_sight(target: CollisionObject3D, point: Vector3) -> bool:
	var from := body.global_position + Vector3.UP * 0.4
	# The target's own body is excluded so a crate on the world layer cannot block itself.
	var exclude: Array[RID] = [body.get_rid(), target.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(
		from,
		point,
		PICKUP_OBSTACLE_MASK,
		exclude,
	)
	return body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
