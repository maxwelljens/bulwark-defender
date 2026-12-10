@icon("res://addons/at-icons/node/backpack.svg")
class_name PlayerInventory
extends Node
## Retains carried Item nodes as children and tracks a compact grid,
## equipment slots and the active weapon.
##
## Items are never duplicated: pickup reparents the existing node so ammo and
## other state survive, and drop hands it back to the world. The two documented
## exceptions are consuming an item and an emptied magazine drawn by
## draw_reserve_rounds.
## The typed can_move_to_*/move_to_* methods are the drag/drop interface; the
## UI keeps no knowledge of grid or slot internals.

signal changed

const WEIGHT_EPSILON := 0.001

@export_category("Capacity")
## Number of compact grid tiles. Authoritative for both storage and the
## InventoryWindow tile count.
@export var grid_capacity: int = 20
## Maximum carried weight in kilograms, grid plus equipment.
@export var max_weight: float = 25.0

@export_group("Nodes")
## Player body, used as the world-drop parent fallback.
@export var body: CharacterBody3D
## Release point for thrown drops; items leave it with throw velocity.
@export var drop_origin: Node3D
## Visual model, the throw direction source (twin-stick facing).
@export var model: PlayerModel

@export_category("Tuning")

@export_group("Throw")
## Initial speed along the player's facing, in m/s; tune by feel.
@export var throw_speed: float = 5.0
## Upward launch speed added to a throw, in m/s; tune by feel.
@export var throw_up_speed: float = 2.0
## Spin magnitude of a dropped item, in rad/s; tune by feel.
@export var throw_spin: float = 6.0

var _grid: Array[Item] = []
var _primary: Item
var _secondary: Item
var _vest: Item
var _backpack: Item
var _active_slot: int = ItemData.EquipmentSlot.NONE


func contains(item: Item) -> bool:
	return _grid.has(item) or _equipped_slot_of(item) != ItemData.EquipmentSlot.NONE


func get_stored_items() -> Array[Item]:
	var items: Array[Item] = []
	items.assign(_grid)
	return items


func get_equipped(slot: ItemData.EquipmentSlot) -> Item:
	return _get_equipped(int(slot))


func get_active_weapon() -> Item:
	if not _is_weapon_slot(_active_slot):
		return null
	return _get_equipped(_active_slot)


func get_active_weapon_data() -> WeaponData:
	var weapon := get_active_weapon()
	if weapon == null:
		return null
	return weapon.data as WeaponData


func get_total_weight() -> float:
	var total := _weight_of(_primary) + _weight_of(_secondary)
	total += _weight_of(_vest) + _weight_of(_backpack)
	for item in _grid:
		total += _weight_of(item)
	return total


func can_pickup(item: Item) -> bool:
	if item == null or contains(item):
		return false
	if get_total_weight() + _weight_of(item) > max_weight + WEIGHT_EPSILON:
		return false
	return _grid.size() < grid_capacity or _free_weapon_slot(item) != ItemData.EquipmentSlot.NONE


func pickup(item: Item) -> bool:
	if not can_pickup(item):
		return false

	if item.get_parent() != null:
		item.reparent(self)
	else:
		add_child(item)
	item.set_carried(true)
	if not item.changed.is_connected(changed.emit):
		item.changed.connect(changed.emit)

	var slot := _free_weapon_slot(item)
	if slot != ItemData.EquipmentSlot.NONE:
		_set_equipped(slot, item)
		if _active_slot == ItemData.EquipmentSlot.NONE:
			_active_slot = slot
	else:
		_grid.append(item)

	changed.emit()
	return true


func set_active_slot(slot: ItemData.EquipmentSlot) -> bool:
	if not _is_weapon_slot(int(slot)) or _get_equipped(int(slot)) == null:
		return false
	if _active_slot == slot:
		return true
	_active_slot = int(slot)
	changed.emit()
	return true


## Typed drag/drop interface used by InventoryWindow. Whether item can be
## dropped on grid tile index.
func can_move_to_grid(item: Item, index: int) -> bool:
	if item == null or not contains(item):
		return false
	if index < 0 or index >= grid_capacity:
		return false
	if _grid.has(item):
		return true
	return _grid.size() < grid_capacity


## Whether item can be equipped in slot; its data must belong to that slot.
func can_move_to_equipment(item: Item, slot: ItemData.EquipmentSlot) -> bool:
	if item == null or not contains(item) or not _is_equipment_slot(int(slot)):
		return false
	if item.data == null or int(item.data.equipment_slot) != int(slot):
		return false
	return true


## Moves item to grid tile index. Returns whether anything actually moved.
func move_to_grid(item: Item, index: int) -> bool:
	if not can_move_to_grid(item, index):
		return false
	var did_change := _move_to_grid(item, index)
	if did_change:
		changed.emit()
	return did_change


## Equips item in slot, displacing the occupant. Returns whether anything moved.
func move_to_equipment(item: Item, slot: ItemData.EquipmentSlot) -> bool:
	if not can_move_to_equipment(item, slot):
		return false
	var did_change := _move_to_equipment(item, int(slot))
	if did_change:
		changed.emit()
	return did_change


func drop_item(item: Item) -> bool:
	if item == null or not contains(item):
		return false

	var index := _grid.find(item)
	if index >= 0:
		_grid.remove_at(index)
	else:
		_set_equipped(_equipped_slot_of(item), null)
		_ensure_active_weapon()

	if item.changed.is_connected(changed.emit):
		item.changed.disconnect(changed.emit)
	_release_to_world(item)
	changed.emit()
	return true


## Stops tracking item without touching the world: the caller owns disposal.
## Returns whether the item was tracked.
func remove_item(item: Item) -> bool:
	if not _untrack(item):
		return false
	changed.emit()
	return true


## Sum of live rounds in carried magazines of that calibre (grid + equipment).
func reserve_rounds(caliber: String) -> int:
	var total := 0
	for item in _tracked_items():
		if _is_magazine(item, caliber):
			total += item.rounds_in_magazine
	return total


## Draws up to amount rounds, most depleted magazine first. A magazine emptied
## by the draw is removed and freed — the second documented exception to the
## retained-node rule, alongside consume. Returns the rounds actually drawn.
func draw_reserve_rounds(caliber: String, amount: int) -> int:
	var magazines: Array[Item] = []
	for item in _tracked_items():
		if _is_magazine(item, caliber):
			magazines.append(item)
	magazines.sort_custom(
		func(a: Item, b: Item) -> bool: return a.rounds_in_magazine < b.rounds_in_magazine
	)
	var drawn := 0
	for magazine in magazines:
		if drawn >= amount:
			break
		var take := mini(magazine.rounds_in_magazine, amount - drawn)
		if take <= 0:
			continue
		# Written directly so the single changed at the end covers the whole draw.
		magazine.rounds_in_magazine -= take
		drawn += take
		if magazine.rounds_in_magazine <= 0:
			_untrack(magazine)
			magazine.queue_free()
	if drawn > 0:
		changed.emit()
	return drawn


## Stops tracking item without emitting changed; false when untracked already.
func _untrack(item: Item) -> bool:
	if item == null or not contains(item):
		return false

	var index := _grid.find(item)
	if index >= 0:
		_grid.remove_at(index)
	else:
		_set_equipped(_equipped_slot_of(item), null)
		_ensure_active_weapon()

	if item.changed.is_connected(changed.emit):
		item.changed.disconnect(changed.emit)
	return true


## Every tracked item: grid first, then the four equipment slots.
func _tracked_items() -> Array[Item]:
	var items: Array[Item] = []
	items.assign(_grid)
	for item: Item in [_primary, _secondary, _vest, _backpack]:
		if item != null:
			items.append(item)
	return items


func _is_magazine(item: Item, caliber: String) -> bool:
	var magazine := item.data as MagazineData
	return magazine != null and magazine.caliber == caliber


func _move_to_grid(item: Item, index: int) -> bool:
	var source_slot := _equipped_slot_of(item)
	if source_slot == ItemData.EquipmentSlot.NONE:
		var from := _grid.find(item)
		if from < 0:
			return false
		var to := clampi(index, 0, _grid.size() - 1)
		if from == to:
			return false
		_grid.remove_at(from)
		_grid.insert(clampi(index, 0, _grid.size()), item)
		return true

	_set_equipped(source_slot, null)
	_grid.insert(clampi(index, 0, _grid.size()), item)
	_ensure_active_weapon()
	return true


func _move_to_equipment(item: Item, slot: int) -> bool:
	var source_slot := _equipped_slot_of(item)
	if source_slot == slot:
		return false

	var from := _grid.find(item)
	if from >= 0:
		var displaced := _get_equipped(slot)
		_grid.remove_at(from)
		if displaced != null:
			_grid.insert(mini(from, _grid.size()), displaced)
		_set_equipped(slot, item)
	else:
		_set_equipped(source_slot, null)
		_set_equipped(slot, item)

	if _is_weapon_slot(slot):
		_active_slot = slot
	_ensure_active_weapon()
	return true


func _release_to_world(item: Item) -> void:
	var tree := get_tree()
	var parent: Node = tree.current_scene if tree != null else null
	if parent == null and body != null:
		parent = body.get_parent()
	if parent == null:
		parent = get_parent()

	var origin := Transform3D.IDENTITY
	if drop_origin != null:
		origin = drop_origin.global_transform
	elif body != null:
		origin = body.global_transform

	# Uncarry before writing transform/velocity: restored physics would
	# otherwise reset them.
	item.reparent(parent)
	item.set_carried(false)
	item.global_position = origin.origin
	item.linear_velocity = _throw_facing(origin) * throw_speed + Vector3.UP * throw_up_speed
	var spin := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if spin.length_squared() > 0.0:
		item.angular_velocity = spin.normalized() * throw_spin


## Throw direction: the visual's facing, else the release point's flattened -Z.
func _throw_facing(origin: Transform3D) -> Vector3:
	if model != null:
		return model.facing_direction()
	var fallback := -origin.basis.z
	fallback.y = 0.0
	return fallback.normalized() if fallback.length_squared() > 1e-6 else Vector3.FORWARD


func _get_equipped(slot: int) -> Item:
	match slot:
		ItemData.EquipmentSlot.PRIMARY:
			return _primary
		ItemData.EquipmentSlot.SECONDARY:
			return _secondary
		ItemData.EquipmentSlot.VEST:
			return _vest
		ItemData.EquipmentSlot.BACKPACK:
			return _backpack
	return null


func _set_equipped(slot: int, item: Item) -> void:
	match slot:
		ItemData.EquipmentSlot.PRIMARY:
			_primary = item
		ItemData.EquipmentSlot.SECONDARY:
			_secondary = item
		ItemData.EquipmentSlot.VEST:
			_vest = item
		ItemData.EquipmentSlot.BACKPACK:
			_backpack = item


func _equipped_slot_of(item: Item) -> int:
	if item == null:
		return ItemData.EquipmentSlot.NONE
	if _primary == item:
		return ItemData.EquipmentSlot.PRIMARY
	if _secondary == item:
		return ItemData.EquipmentSlot.SECONDARY
	if _vest == item:
		return ItemData.EquipmentSlot.VEST
	if _backpack == item:
		return ItemData.EquipmentSlot.BACKPACK
	return ItemData.EquipmentSlot.NONE


func _free_weapon_slot(item: Item) -> int:
	if item == null or item.data == null:
		return ItemData.EquipmentSlot.NONE
	var slot := int(item.data.equipment_slot)
	if not _is_weapon_slot(slot) or _get_equipped(slot) != null:
		return ItemData.EquipmentSlot.NONE
	return slot


func _ensure_active_weapon() -> void:
	if get_active_weapon() != null:
		return
	if _primary != null:
		_active_slot = ItemData.EquipmentSlot.PRIMARY
	elif _secondary != null:
		_active_slot = ItemData.EquipmentSlot.SECONDARY
	else:
		_active_slot = ItemData.EquipmentSlot.NONE


func _is_weapon_slot(slot: int) -> bool:
	return slot == ItemData.EquipmentSlot.PRIMARY or slot == ItemData.EquipmentSlot.SECONDARY


func _is_equipment_slot(slot: int) -> bool:
	return _is_weapon_slot(slot) or slot == ItemData.EquipmentSlot.VEST or slot == ItemData.EquipmentSlot.BACKPACK


func _weight_of(item: Item) -> float:
	if item == null:
		return 0.0
	return item.get_weight()
