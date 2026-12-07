class_name UIControlUtils
extends RefCounted
## Shared plumbing for HUD panels: mouse-transparent subtrees and neutral
## placeholder art for empty item slots.


## Makes node's Control descendants ignore the mouse, so the owning panel stays
## the only drag source and drop target.
static func ignore_mouse(node: Node) -> void:
	for child in node.get_children(true):
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			ignore_mouse(child)


## Translucent placeholder texture matching source's size, or fallback_size when
## source is null.
static func neutral_texture(source: Texture2D, fallback_size: Vector2i) -> Texture2D:
	var dimensions := fallback_size
	if source != null:
		dimensions = Vector2i(source.get_size())
	dimensions.x = maxi(dimensions.x, 1)
	dimensions.y = maxi(dimensions.y, 1)
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.08))
	return ImageTexture.create_from_image(image)
