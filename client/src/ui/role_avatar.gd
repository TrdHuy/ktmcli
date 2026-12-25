extends RefCounted

# A portrait slot keeps its loaded sprite when a new ID is absent from
# the table. Recycling the slot for another role must not leak that sprite.
var role := -1
var portrait := -1
var sprite := ""

func bind(id:int,picture:int,table:Dictionary):
	if role!=id:
		role = id
		sprite = ""
	portrait = picture
	var entry:Dictionary = table.get(str(picture),{})
	if entry.has("SpriteName"):
		sprite = entry.SpriteName

func texture(textures:Dictionary) -> Texture2D:
	return textures.get(sprite)
