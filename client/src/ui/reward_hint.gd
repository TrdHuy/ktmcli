extends HBoxContainer

const REFERENCE := Vector2(2230,1080)
const UP := Vector2(0,-200)
const END := Vector2(586,600)
# Giây. Unity là 0,5, 0,5 và 1; ở đây nhanh gấp 2,5 lần, đường bay giữ nguyên (KiemTheMobile#412).
const HOLD := 0.2
const ZOOM_IN := 0.2
const ZOOM_OUT := 0.4
const PEAK := 1.5

var kit = null

enum Phase { WAIT, RISE, TURN, FLY, DONE }
var phase := Phase.WAIT
var elapsed := 0.0
var offset := Vector2.ZERO
var turn := Vector2.ZERO
var zoom := 1.0
var icon := TextureRect.new()

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation",30)
	add_child(icon)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = SIZE_SHRINK_CENTER

static func image(box:Array,textures:Dictionary) -> Texture2D:
	if box.size()!=5:
		return null
	var sheet:Texture2D = textures.get("items%d"%int(box[0]))
	var area := Rect2(box[1],box[2],box[3],box[4])
	if not sheet or not area.has_area() or not Rect2(Vector2.ZERO,sheet.get_size()).encloses(area):
		return null
	return preload("kit.gd").item(textures,box)

func present(item:Dictionary,textures:Dictionary,view:Vector2):
	if kit:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = image(item.icon,textures)
	if not icon.texture:
		icon.texture = image(item.get("fallback",[]),textures)
	caption(item.name,30,item.color)
	if item.count>1:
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
		kit.caption(label,roundi(points*1.2),kit.lift(tint) if tint!=Color.WHITE else kit.CREAM)
		label.add_theme_constant_override("outline_size",8)  # như chữ thưởng, nằm thẳng trên cảnh
	add_child(label)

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
			# Both moves last ZOOM_OUT. The second begins as soon as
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
