extends RefCounted

# Login, server selection and role screens share the main canvas in Expand mode.
static func canvas_ratio(view:Vector2) -> float:
	return minf(view.y/1080.0,view.x/2230.0)

static func layout(canvas:Control,view:Vector2):
	var ratio := canvas_ratio(view)
	canvas.position = view/2
	canvas.scale = Vector2.ONE*ratio

static func region(sheet:Texture2D,source:Rect2) -> Texture2D:
	if not sheet or sheet.get_size()!=Vector2(1024,816):
		return null
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = source
	tile.filter_clip = true
	return tile

static func skin(node:Control,sheet:Texture2D,source:Rect2,padding:=0):
	var tile := region(sheet,source)
	if not tile:
		return
	var style := StyleBoxTexture.new()
	style.texture = tile
	style.content_margin_left = padding
	style.content_margin_right = padding
	for key in ["normal","hover","pressed","hover_pressed","disabled","read_only"]:
		node.add_theme_stylebox_override(key,style)

static func field(node:LineEdit,sheet:Texture2D):
	node.size = Vector2(628,99)
	node.add_theme_font_size_override("font_size",38)
	node.add_theme_color_override("font_color",Color.WHITE)
	node.add_theme_color_override("font_placeholder_color",Color("d6d6d6"))
	skin(node,sheet,Rect2(0,0,486,78),50)

static func action(node:Button,sheet:Texture2D):
	node.size = Vector2(410,110)
	node.add_theme_font_size_override("font_size",50)
	node.add_theme_color_override("font_color",Color.WHITE)
	node.add_theme_color_override("font_outline_color",Color.BLACK)
	node.add_theme_constant_override("outline_size",3)
	skin(node,sheet,Rect2(0,80,315,88))
