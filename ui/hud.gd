@icon("res://addons/at-icons/control/info.svg")
class_name PlayerHUD
extends Control
## Player HUD: current equipment, inventory panel, loot tooltip, crosshair and
## the health/stamina bars with the damage vignette.

@export_category("Nodes")
@export var current_equipment_name: RichTextLabel
@export var current_equipment_icon: TextureRect
@export var current_equipment_ammo: RichTextLabel
@export var inventory_window: InventoryWindow
## HUD event sounds; the inventory toggle plays open/close.
@export var sfx: HudSFX
@export var loot_description: LootDescription
@export var crosshair: TextureRect
## Damage vignette; flashed on every damage event at the current health ratio.
@export var hurt_overlay: HurtOverlay
@export var health_bar: ProgressBar
@export var stamina_bar: ProgressBar

@export_group("Crosshair")
## Texture shown while the cursor is on a critical (head) hitbox.
@export var crosshair_locked_texture: Texture2D
@export var hover_color: Color = Color(1.0, 1.0, 0.0)
@export var idle_color: Color = Color.WHITE
## Crosshair alpha when there is no active weapon or its magazine is empty.
@export_range(0.0, 1.0) var empty_alpha: float = 0.4

var _inventory: PlayerInventory
var _stats: PlayerStats
var _world_hovered: Item
## A hovered crate or other interactable: tints the crosshair, never a tooltip.
var _world_interactable := false
var _ui_hovered: Item
var _loot_item: Item
var _equipment_placeholder: Texture2D
var _crosshair_texture: Texture2D
var _crosshair_locked := false


func _ready() -> void:
	if inventory_window == null or loot_description == null or crosshair == null:
		push_error("PlayerHUD: assign the inventory window, loot description and crosshair exports.")
		set_process(false)
		return
	_equipment_placeholder = current_equipment_icon.texture
	_crosshair_texture = crosshair.texture
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_window.hide()
	inventory_window.item_hovered.connect(_on_inventory_item_hovered)
	loot_description.clear()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_refresh_equipment()
	_update_crosshair()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"inventory"):
		return
	inventory_window.visible = not inventory_window.visible
	if sfx != null:
		if inventory_window.visible:
			sfx.play_open()
		else:
			sfx.play_close()
	set_world_hovered(null)
	if not inventory_window.visible:
		_on_inventory_item_hovered(null)
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	crosshair.global_position = get_global_mouse_position() - crosshair.size * 0.5


func bind_inventory(inventory: PlayerInventory) -> void:
	if _inventory != null and _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.disconnect(_on_inventory_changed)
	_inventory = inventory
	if _inventory != null:
		_inventory.changed.connect(_on_inventory_changed)
	inventory_window.bind_inventory(inventory)
	_refresh_equipment()
	_update_crosshair()


## Binds the player's vitals. The player controller calls this once on load;
## probes may call it directly. Re-binding disconnects the previous stats.
func bind_stats(stats: PlayerStats) -> void:
	if _stats != null:
		if _stats.health_changed.is_connected(_on_health_changed):
			_stats.health_changed.disconnect(_on_health_changed)
		if _stats.stamina_changed.is_connected(_on_stamina_changed):
			_stats.stamina_changed.disconnect(_on_stamina_changed)
		if _stats.damaged.is_connected(_on_damaged):
			_stats.damaged.disconnect(_on_damaged)
	_stats = stats
	if _stats == null:
		return
	_stats.health_changed.connect(_on_health_changed)
	_stats.stamina_changed.connect(_on_stamina_changed)
	_stats.damaged.connect(_on_damaged)
	_on_health_changed(_stats.health, _stats.max_health)
	_on_stamina_changed(_stats.stamina, _stats.max_stamina)


func _on_health_changed(current: float, max_value: float) -> void:
	if health_bar == null:
		return
	health_bar.max_value = max_value
	health_bar.value = current


func _on_stamina_changed(current: float, max_value: float) -> void:
	if stamina_bar == null:
		return
	stamina_bar.max_value = max_value
	stamina_bar.value = current


func _on_damaged(_amount: float, _critical: bool, _source: StringName) -> void:
	if hurt_overlay != null and _stats != null:
		hurt_overlay.flash(_stats.health_ratio())


## Sets the world hover: an item shows its tooltip, an interactable (crate) only
## tints the crosshair, so it is passed alongside a null item.
func set_world_hovered(item: Item, interactable := false) -> void:
	if inventory_window.visible:
		item = null
		interactable = false
	_world_hovered = item
	_world_interactable = interactable
	_sync_loot()
	_update_crosshair()


func is_inventory_open() -> bool:
	return inventory_window.visible


## Swaps the crosshair texture while a critical hitbox is under the cursor.
func set_crosshair_locked(locked: bool) -> void:
	if crosshair == null or locked == _crosshair_locked:
		return
	_crosshair_locked = locked
	var texture := crosshair_locked_texture if locked else _crosshair_texture
	if texture != null:
		crosshair.texture = texture


func _on_inventory_changed() -> void:
	_refresh_equipment()
	_update_crosshair()


func _on_inventory_item_hovered(item: Item) -> void:
	_ui_hovered = item
	_sync_loot()
	_update_crosshair()


func _sync_loot() -> void:
	var item: Item = _ui_hovered if _ui_hovered != null else _world_hovered
	if item == _loot_item:
		return
	_loot_item = item
	if item != null and item.data != null:
		loot_description.show_item(item.data)
	else:
		loot_description.clear()


func _refresh_equipment() -> void:
	var weapon: Item = _inventory.get_active_weapon() if _inventory != null else null
	var data: ItemData = weapon.data if weapon != null else null
	if data == null:
		current_equipment_name.text = "---"
		current_equipment_icon.texture = _equipment_placeholder
		current_equipment_ammo.text = ""
		return
	current_equipment_name.text = data.name_text()
	current_equipment_icon.texture = data.icon if data.icon != null else _equipment_placeholder
	if data is WeaponData:
		current_equipment_ammo.text = "%d / %d" % [maxi(weapon.rounds_in_magazine, 0), data.magazine_size]
	else:
		current_equipment_ammo.text = ""


func _update_crosshair() -> void:
	if _ui_hovered != null or _world_hovered != null or _world_interactable:
		crosshair.modulate = hover_color
		return
	var weapon: Item = _inventory.get_active_weapon() if _inventory != null else null
	crosshair.modulate = idle_color
	if weapon == null or weapon.rounds_in_magazine <= 0:
		crosshair.modulate.a = empty_alpha
