extends Panel

var heading := Label.new()
var close := Button.new()
var scroll := ScrollContainer.new()
var list := HBoxContainer.new()

func _ready():
	hide()
	size = Vector2(600,220)
	add_child(heading)
	heading.position = Vector2(26,22)
	heading.size = Vector2(491,50)
	heading.clip_text = true
	heading.add_theme_font_size_override("font_size",30)
	heading.add_theme_color_override("font_color",Color("ffdf3d"))
	add_child(close)
	close.position = Vector2(517,-20)
	close.size = Vector2(100,100)
	close.flat = true
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.pressed.connect(hide)
	add_child(scroll)
	scroll.position = Vector2(26,100)
	scroll.size = Vector2(547.51,100)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(list)
	list.add_theme_constant_override("separation",10)

# Bộ Thủy Mặc, xem kit.gd. Thiếu một món thì giữ nguyên hộp cũ.
const ART := ["chung/khung_hop_thoai","chung/nut_dong","chung/o_thuong"]
var kit = null

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",kit.box("chung/khung_hop_thoai",0.45))
	kit.write(heading,kit.TITLE,36)
	kit.symbol(close,"chung/nut_dong",68)

func layout(view:Vector2):
	scale = Vector2.ONE*minf(view.x/2230.0,view.y/1080.0)
	position = (view-size*scale)/2

static func region(sheet:Texture2D,area:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = area
	image.filter_clip = true
	return image

func open(caption:String,entries:Array,textures:Dictionary):
	heading.text = caption
	if kit:
		pass
	elif textures.get("hand_skill"):
		var style := StyleBoxTexture.new()
		style.texture = textures.hand_skill
		style.region_rect = Rect2(823,953,450,380)
		add_theme_stylebox_override("panel",style)
		close.icon = region(textures.hand_skill,Rect2(648,953,42,50))
		close.text = ""
	else:
		remove_theme_stylebox_override("panel")
		close.icon = null
		close.text = "×"
	for node in list.get_children():
		node.free()
	for entry in entries:
		var button := Button.new()
		button.custom_minimum_size = Vector2(100,100)
		button.clip_text = true
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width",80)
		if kit:
			kit.write(button,kit.TEXT,20,kit.CREAM)
			for state in ["normal","hover","pressed","focus"]:
				button.add_theme_stylebox_override(state,kit.box("chung/o_thuong",0.36))
		elif textures.get("bag_effects"):
			var tile := StyleBoxTexture.new()
			tile.texture = textures.bag_effects
			tile.region_rect = Rect2(0,0,80,80)
			for state in ["normal","hover","pressed","focus"]:
				button.add_theme_stylebox_override(state,tile)
		button.tooltip_text = entry.name
		button.icon = preload("token_shelf.gd").atlas(entry.icon,textures)
		if not button.icon:
			button.text = entry.name
		list.add_child(button)
	scroll.scroll_horizontal = 0
	show()
