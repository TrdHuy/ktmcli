extends HBoxContainer

const REFERENCE := Vector2(2230,1080)
const UP := Vector2(0,-200)
const END := Vector2(586,600)
const HOLD := 0.5
const ZOOM_IN := 0.5
const ZOOM_OUT := 1.0
const PEAK := 1.5

# Hình của bộ Thủy Mặc cần cho dòng này, xem kit.gd. TOAST là phần dải mực rộng hơn dòng chữ ở mỗi phía.
const ART := ["chung/toast","chung/o_thuong"]
const TOAST := [150.0,14.0,170.0,14.0]
var kit = null

enum Phase { WAIT, RISE, TURN, FLY, DONE }
var phase := Phase.WAIT
var elapsed := 0.0
var offset := Vector2.ZERO
var turn := Vector2.ZERO
var zoom := 1.0
var box := TextureRect.new()
var icon := TextureRect.new()

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation",30)
	add_child(box)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(100,100)
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(icon)
	icon.mouse_filter = MOUSE_FILTER_IGNORE

static func image(box:Array,textures:Dictionary) -> AtlasTexture:
	if box.size()!=5:
		return null
	var sheet:Texture2D = textures.get("items%d"%int(box[0]))
	var area := Rect2(box[1],box[2],box[3],box[4])
	if not sheet or not area.has_area() or not Rect2(Vector2.ZERO,sheet.get_size()).encloses(area):
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = area
	return result

func present(item:Dictionary,textures:Dictionary,view:Vector2):
	box.texture = kit.image("chung/o_thuong") if kit else textures.get("Background_bg_thongtin")
	if kit:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = image(item.icon,textures)
	if not icon.texture:
		icon.texture = image(item.get("fallback",[]),textures)
	icon.reset_size()
	icon.position = (box.custom_minimum_size-icon.size)/2
	caption(item.name,30,item.color)
	caption("-",36,Color.WHITE)
	caption("SL: %d"%item.count,30,Color.WHITE)
	size = get_combined_minimum_size()
	pivot_offset = size/2
	layout(view)

func caption(value:String,points:int,tint:Color):
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = value
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_color",tint)
	if kit:
		kit.write(label,kit.TEXT,roundi(points*1.2),tint if tint!=Color.WHITE else kit.CREAM)
		label.add_theme_constant_override("outline_size",0)
	add_child(label)

func _draw():
	if kit:
		draw_style_box(kit.box("chung/toast"),Rect2(Vector2.ZERO,size).grow_individual(TOAST[0],TOAST[1],TOAST[2],TOAST[3]))

func layout(view:Vector2):
	# The only GroupScale member in this prefab is the common root.
	var factor := minf(view.x/REFERENCE.x,view.y/REFERENCE.y)
	scale = Vector2.ONE*factor*zoom
	position = (view-size)/2+offset*factor

func advance(delta:float,view:Vector2):
	elapsed += delta
	match phase:
		Phase.WAIT:
			if elapsed>=HOLD:
				phase = Phase.RISE
				elapsed = 0.0
		Phase.RISE:
			# Both moves last one second. The second begins as soon as
			# the shorter opening zoom finishes, from the actual position.
			offset = UP*minf(1.0,elapsed/ZOOM_OUT)
			zoom = lerpf(1.0,PEAK,minf(1.0,elapsed/ZOOM_IN))
			if elapsed>=ZOOM_IN:
				phase = Phase.TURN
		Phase.TURN:
			turn = offset
			elapsed = 0.0
			phase = Phase.FLY
		Phase.FLY:
			var ratio := minf(1.0,elapsed/ZOOM_OUT)
			offset = turn.lerp(END,ratio)
			zoom = PEAK*(1.0-ratio)
			if elapsed>=ZOOM_OUT:
				phase = Phase.DONE
		Phase.DONE:
			queue_free()
			return
	layout(view)
