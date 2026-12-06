@icon("res://addons/at-icons/control/backpack.svg")
class_name InventoryWindow
extends PanelContainer
## Inventory grid, equipment slots and native drag/drop.
##
## Descendants ignore the mouse so this panel is the only drag source and drop
## target; it resolves the hovered or dropped slot from the cursor position.

signal item_hovered(item: Item)

const TILE_COUNT := 16
const PREVIEW_ALPHA := 0.8

@export_category("Nodes")
@export var grid: GridContainer
@export var item_template: TextureRect
@export var primary_row: Control
@export var primary_icon: TextureRect
@export var primary_name: RichTextLabel
@export var primary_type: RichTextLabel
@export var secondary_row: Control
@export var secondary_icon: TextureRect
@export var secondary_name: RichTextLabel
@export var secondary_type: RichTextLabel
@export var vest_icon: TextureRect
@export var backpack_icon: TextureRect
@export var weight_label: Label
@export var weight_meter: ProgressBar

var _inventory: PlayerInventory
var _grid_items: Array[Item] = []
var _tiles: Array[TextureRect] = []
var _dragged_item: Item
var _hovered_item: Item


func _ready() -> void:
	if grid == null or item_template == null:
		push_error("InventoryWindow: assign the grid and item template exports.")
		set_process(false)
		return
	for icon: TextureRect in [primary_icon, secondary_icon, vest_icon, backpack_icon, item_template]:
		icon.set_meta(&"empty_texture", _neutral_texture(icon.texture))
	_tiles.append(item_template)
	for i in range(1, TILE_COUNT):
		var tile := item_template.duplicate() as TextureRect
		grid.add_child(tile)
		_tiles.append(tile)
	_ignore_mouse(self)
	_refresh()


func _process(_delta: float) -> void:
	if _dragged_item != null or not is_visible_in_tree():
		_emit_hover(null)
		return
	var mouse := get_global_mouse_position()
	_emit_hover(_item_at(mouse) if get_global_rect().has_point(mouse) else null)


func bind_inventory(inventory: PlayerInventory) -> void:
	if _inventory != null and _inventory.changed.is_connected(_refresh):
		_inventory.changed.disconnect(_refresh)
	_inventory = inventory
	if _inventory != null:
		_inventory.changed.connect(_refresh)
	_refresh()


func _get_drag_data(at_position: Vector2) -> Variant:
	var item := _item_at(global_position + at_position)
	if item == null or item.data == null:
		return null
	var preview := TextureRect.new()
	preview.texture = item.data.icon
	if preview.texture == null:
		preview.texture = item_template.get_meta(&"empty_texture") as Texture2D
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.modulate.a = PREVIEW_ALPHA
	set_drag_preview(preview)
	_dragged_item = item
	return item


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is Item:
		return false
	var item := data as Item
	if _inventory == null or item == null:
		return false
	var target := _target_at(global_position + at_position)
	return not target.is_empty() and _inventory.can_move_item(item, target)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not data is Item:
		return
	var item := data as Item
	if _inventory == null or item == null:
		return
	var target := _target_at(global_position + at_position)
	if not target.is_empty():
		_inventory.move_item(item, target)


func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END:
		return
	var item := _dragged_item
	_dragged_item = null
	if item == null:
		return
	_emit_hover(null)
	if is_drag_successful():
		return
	# Rejected inside the panel keeps the item; only an outside release drops it.
	if get_global_rect().has_point(get_global_mouse_position()):
		return
	if _inventory != null and _inventory.contains(item):
		_inventory.drop_item(item)


func _refresh() -> void:
	_grid_items.clear()
	if _inventory != null:
		_grid_items = _inventory.get_stored_items()
	for i in _tiles.size():
		var data := _data_of(_item_in_grid(i))
		_set_icon(_tiles[i], data.icon if data != null else null)
	_refresh_equipped(ItemData.EquipmentSlot.PRIMARY, primary_icon, primary_name, primary_type)
	_refresh_equipped(ItemData.EquipmentSlot.SECONDARY, secondary_icon, secondary_name, secondary_type)
	_refresh_gear(ItemData.EquipmentSlot.VEST, vest_icon)
	_refresh_gear(ItemData.EquipmentSlot.BACKPACK, backpack_icon)
	var total := _inventory.get_total_weight() if _inventory != null else 0.0
	var capacity := _inventory.max_weight if _inventory != null else 0.0
	weight_label.text = "%.1f / %.1f kg" % [total, capacity]
	weight_meter.max_value = capacity
	weight_meter.value = total


func _refresh_equipped(slot: ItemData.EquipmentSlot, icon: TextureRect, name_label: RichTextLabel, type_label: RichTextLabel) -> void:
	var data := _equipped_data(slot)
	_set_icon(icon, data.icon if data != null else null)
	name_label.text = data.display_name if data != null else ""
	type_label.text = data.type_label() if data != null else ""


func _refresh_gear(slot: ItemData.EquipmentSlot, icon: TextureRect) -> void:
	var data := _equipped_data(slot)
	_set_icon(icon, data.icon if data != null else null)


func _set_icon(icon: TextureRect, texture: Texture2D) -> void:
	icon.texture = texture if texture != null else icon.get_meta(&"empty_texture") as Texture2D


func _item_at(point: Vector2) -> Item:
	var target := _target_at(point)
	match target.get("kind"):
		"grid":
			return _item_in_grid(int(target["index"]))
		"equipment":
			return _equipped(int(target["slot"]))
	return null


func _target_at(point: Vector2) -> Dictionary:
	for i in _tiles.size():
		if _tiles[i].get_global_rect().has_point(point):
			return {"kind": "grid", "index": i}
	var slot := _equipment_slot_at(point)
	if slot != ItemData.EquipmentSlot.NONE:
		return {"kind": "equipment", "slot": slot}
	return {}


func _equipment_slot_at(point: Vector2) -> ItemData.EquipmentSlot:
	if primary_row.get_global_rect().has_point(point):
		return ItemData.EquipmentSlot.PRIMARY
	if secondary_row.get_global_rect().has_point(point):
		return ItemData.EquipmentSlot.SECONDARY
	if vest_icon.get_global_rect().has_point(point):
		return ItemData.EquipmentSlot.VEST
	if backpack_icon.get_global_rect().has_point(point):
		return ItemData.EquipmentSlot.BACKPACK
	return ItemData.EquipmentSlot.NONE


func _item_in_grid(index: int) -> Item:
	return _grid_items[index] if index < _grid_items.size() else null


func _equipped(slot: ItemData.EquipmentSlot) -> Item:
	return _inventory.get_equipped(slot) if _inventory != null else null


func _equipped_data(slot: ItemData.EquipmentSlot) -> ItemData:
	return _data_of(_equipped(slot))


func _data_of(item: Item) -> ItemData:
	return item.data if item != null else null


func _emit_hover(item: Item) -> void:
	if item == _hovered_item:
		return
	_hovered_item = item
	item_hovered.emit(item)


func _ignore_mouse(node: Node) -> void:
	for child in node.get_children(true):
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ignore_mouse(child)


func _neutral_texture(source: Texture2D) -> Texture2D:
	var dimensions := Vector2i(48, 48)
	if source != null:
		dimensions = Vector2i(source.get_size())
	dimensions.x = maxi(dimensions.x, 1)
	dimensions.y = maxi(dimensions.y, 1)
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.08))
	return ImageTexture.create_from_image(image)
