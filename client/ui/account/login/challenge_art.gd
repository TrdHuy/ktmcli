extends Control

# Logical canvas for the six-character holder. Keep the marks independent
# of the transforms on the glyphs. No image or user input is written to disk.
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
	noise.mouse_filter = MOUSE_FILTER_IGNORE
	noise.z_index = 1
	noise.size = EXTENT
	add_child(noise)
	hide()

func clear():
	hide()
	noise.texture = null
	for node in slots.get_children():
		node.free()

func draw_code(data:Dictionary):
	clear()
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
		var glyph := Label.new()
		glyph.text = data.text[index]
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.size = BOX
		glyph.pivot_offset = BOX/2
		glyph.rotation_degrees = randf_range(-30,30)
		glyph.scale = Vector2(randf_range(0.8,1.2),randf_range(0.8,2.3))
		glyph.add_theme_font_size_override("font_size",50)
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
