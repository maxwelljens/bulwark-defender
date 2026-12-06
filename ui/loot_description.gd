@icon("res://addons/at-icons/control/pouch.svg")
class_name LootDescription
extends PanelContainer
## Cursor-following item tooltip. Never intercepts the mouse.

const RARITY_COLORS := {
	ItemData.Rarity.COMMON: Color(0.75, 0.75, 0.75),
	ItemData.Rarity.AVERAGE: Color(0.4, 0.85, 0.4),
	ItemData.Rarity.RARE: Color(0.35, 0.6, 1.0),
	ItemData.Rarity.SPEC_OPS: Color(0.75, 0.45, 1.0),
	ItemData.Rarity.LEGENDARY: Color(1.0, 0.65, 0.2),
}

@export_category("Nodes")
@export var name_label: RichTextLabel
@export var icon: TextureRect
@export var rarity_label: RichTextLabel
@export var type_label: RichTextLabel
@export var description_label: RichTextLabel

@export_group("Follow")
## Exponential damping rate per second; higher follows the cursor more tightly.
@export var follow_speed: float = 16.0
## The panel's bottom-left lands at the cursor plus this offset (above/right).
@export var cursor_offset := Vector2(24.0, -24.0)
@export var viewport_margin: float = 8.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(self)
	icon.set_meta(&"empty_texture", _neutral_texture(icon.texture))
	_lock_size()
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	position = position.lerp(_target_position(), 1.0 - exp(-follow_speed * delta))


func show_item(data: ItemData) -> void:
	if data == null:
		clear()
		return
	name_label.text = data.display_name
	if data.icon != null:
		icon.texture = data.icon
	else:
		icon.texture = icon.get_meta(&"empty_texture") as Texture2D
	var color: Color = RARITY_COLORS.get(data.rarity, Color.WHITE)
	rarity_label.text = "[color=#%s]%s[/color]" % [color.to_html(false), data.rarity_label()]
	type_label.text = "[color=gray]%s[/color]" % data.type_label()
	description_label.text = "%s\n[i]Weight: %.1f kg[/i]" % [data.description, data.weight]
	if not visible:
		position = _target_position()
	show()


func clear() -> void:
	hide()


func _target_position() -> Vector2:
	var viewport := get_viewport_rect().size
	var target := get_global_mouse_position() + cursor_offset - Vector2(0.0, size.y)
	target.x = clampf(target.x, viewport_margin, maxf(viewport_margin, viewport.x - size.x - viewport_margin))
	target.y = clampf(target.y, viewport_margin, maxf(viewport_margin, viewport.y - size.y - viewport_margin))
	return target


func _lock_size() -> void:
	# Keep the authored panel size but drop the bottom-left editor anchors so the
	# tooltip can be positioned at the cursor.
	var authored_size := size
	custom_minimum_size = authored_size
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = authored_size.x
	offset_bottom = authored_size.y


func _ignore_mouse(node: Node) -> void:
	for child in node.get_children(true):
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ignore_mouse(child)


func _neutral_texture(source: Texture2D) -> Texture2D:
	var dimensions := Vector2i(64, 64)
	if source != null:
		dimensions = Vector2i(source.get_size())
	dimensions.x = maxi(dimensions.x, 1)
	dimensions.y = maxi(dimensions.y, 1)
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.08))
	return ImageTexture.create_from_image(image)
