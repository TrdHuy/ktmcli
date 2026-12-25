extends RefCounted

# Regions follow scripts/shop_art.py. Content packed before that sheet
# existed has no "shop" texture, and the panel keeps plain controls.
const REGIONS := {
	"Background":Rect2(0,0,1588,1002),
	"Background__Show_VP":Rect2(1588,0,700,466),
	"Backgorund_show":Rect2(1588,466,320,320),
	"Btn_MuaVp":Rect2(1908,466,95,152),
	"Btn_MuaVp_Active":Rect2(2003,466,95,152),
	"Btn_MuaLai":Rect2(2098,466,95,152),
	"Btn_MuaLai_Active":Rect2(2193,466,95,152),
	"Btn_Mua":Rect2(1908,618,220,100),
	"Input_SL_VP":Rect2(2128,618,130,70),
	"Icon_plus":Rect2(1908,718,70,70),
	"Icon_plus_active":Rect2(1978,718,70,70),
	"Icon_mins":Rect2(2048,718,70,70),
	"Icon_mins_active":Rect2(2118,718,70,70),
	"Btn_Close":Rect2(2188,718,64,64),
	"Background_Show_ItemVP":Rect2(1588,790,570,170),
	"Icon_Time":Rect2(2158,790,39,43),
}

static func image(textures:Dictionary,name:String) -> Texture2D:
	var sheet:Texture2D = textures.get("shop")
	if not sheet:
		return null
	var part := AtlasTexture.new()
	part.atlas = sheet
	part.region = REGIONS[name]
	return part

static func picture(parent:Control,area:Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent,node,area)
	return node

static func place(parent:Control,node:Control,area:Rect2):
	parent.add_child(node)
	node.position = area.position
	node.size = area.size

static func caption(parent:Control,area:Rect2,color:Color,points:=26,align:=HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	place(parent,label,area)
	return label

# The sprite carries the caption, so the text shows only without artwork.
static func skin(button:Button,textures:Dictionary,name:String,text:String,blocked:=""):
	var sprite := image(textures,name)
	button.text = "" if sprite else text
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		if not sprite:
			button.remove_theme_stylebox_override(state)
			continue
		var box := StyleBoxTexture.new()
		box.texture = image(textures,blocked) if blocked and state=="disabled" else sprite
		if state=="disabled" and not blocked:
			box.modulate_color = Color(0.45,0.45,0.45)
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="focus" else box)
