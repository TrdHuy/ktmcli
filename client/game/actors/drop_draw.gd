extends RefCounted

static func paint(canvas:CanvasItem,drop:Dictionary,textures:Dictionary):
	if drop.icon.size()!=5:
		return
	var atlas:Texture2D = textures.get(drop.sheet)
	if not atlas:
		return
	canvas.draw_set_transform(drop.world,drop.rotation)
	canvas.draw_texture_rect_region(atlas,drop.bounds,drop.region,drop.tint)
	canvas.draw_set_transform(Vector2.ZERO)
