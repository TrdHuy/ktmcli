extends RefCounted

# Each window receives its resolved atlas from the content layer. A slot
# keeps the selected texture, without holding the rest of the archive.
var texture:Texture2D
var pixel_perfect := false
var pixel_on_enable := false
var factor := 1.0

func _init(native_size:=false,multiplier:=1.0):
	pixel_on_enable = native_size
	factor = multiplier

func enable(atlas:Dictionary,sprite:String):
	pixel_perfect = pixel_on_enable
	select(atlas,sprite)

func select(atlas:Dictionary,sprite:String):
	if sprite.is_empty():
		return
	texture = atlas.get(sprite)

func extent(fallback:Vector2) -> Vector2:
	return texture.get_size()*factor if texture and pixel_perfect else fallback

func disable():
	texture = null
