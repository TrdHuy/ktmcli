extends Control

# Logical canvas for the six-character holder. Keep the marks independent
# of the transforms on the glyphs. No image or user input is written to disk.
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const ATLAS_SIZE := Vector2(864,720)
var sheet:Texture2D
var caption := TextureRect.new()
const EXTENT := Vector2i(760,220)
const BOX := Vector2(100,100)
var slots := Control.new()
var noise := TextureRect.new()
var prompt := Label.new()

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(-314,-154)
	scale = Vector2.ONE*628.0/EXTENT.x
	size = EXTENT
	slots.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(slots)
	prompt.text = "Chọn các ký tự được khoanh tròn!"
	prompt.add_theme_font_size_override("font_size",39)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(0,151)
	prompt.size = Vector2(EXTENT.x,58)
	prompt.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(prompt)
	caption.position = Vector2(0,140)
	caption.size = Vector2(EXTENT.x,80)
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	caption.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(caption)
	noise.mouse_filter = MOUSE_FILTER_IGNORE
	noise.z_index = 1
	noise.size = EXTENT
	add_child(noise)
	hide()

func region(area:Rect2) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = area
	tile.filter_clip = true
	return tile

func make_glyph(ch:String) -> Control:
	var index := ALPHABET.find(ch)
	if sheet and index>=0:
		var tile := TextureRect.new()
		var slot := index+randi_range(0,1)*ALPHABET.length()
		tile.texture = region(Rect2((slot%9)*96,(slot/9)*80,96,80))
		tile.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		return tile
	var label := Label.new()
	label.text = ch
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",50)
	return label

func clear():
	hide()
	noise.texture = null
	caption.texture = null
	for node in slots.get_children():
		node.free()

func draw_code(data:Dictionary):
	clear()
	if sheet and sheet.get_size()!=ATLAS_SIZE:
		sheet = null
	prompt.visible = not sheet
	if sheet:
		caption.texture = region(Rect2(52,640,760,80))
	for index in data.text.length():
		var holder := Panel.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		holder.position = Vector2(20+120*index,31)
		holder.size = BOX
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		if index in data.marked:
			ring.set_corner_radius_all(50)
			ring.set_border_width_all(4)
			ring.border_color = Color(randf(),randf(),randf())
		holder.add_theme_stylebox_override("panel",ring)
		var glyph := make_glyph(data.text[index])
		glyph.size = BOX
		glyph.pivot_offset = BOX/2
		glyph.rotation_degrees = randf_range(-30,30)
		glyph.scale = Vector2(randf_range(0.8,1.2),randf_range(0.8,2.3))
		holder.add_child(glyph)
		slots.add_child(holder)
	var layer := Image.create(EXTENT.x,EXTENT.y,false,Image.FORMAT_RGBA8)
	for i in 500:
		layer.set_pixel(randi_range(0,EXTENT.x-1),randi_range(0,EXTENT.y-1),Color(randf(),randf(),randf()))
	for y in range(EXTENT.y-1,-1,-20):
		for x in EXTENT.x:
			var delta := maxf(0,randf_range(-0.1,0.1))
			layer.set_pixel(x,y,Color(1,delta,delta))
	noise.texture = ImageTexture.create_from_image(layer)
	show()
