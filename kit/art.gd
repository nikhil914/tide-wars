class_name Art
extends RefCounted
## Pictures from art/, by file name. They are decoration: the text next to them says the same.


static func texture(name: String) -> Texture2D:
	return load("res://art/%s.webp" % name)


## A picture fitted into a square of side px.
static func pic(name: String, px: float) -> TextureRect:
	var p: TextureRect = TextureRect.new()
	p.texture = texture(name)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.custom_minimum_size = Vector2(px, px)
	p.size = Vector2(px, px)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
