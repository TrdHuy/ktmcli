extends TextureRect

var timeline := preload("flicker.gd").new()
var duration:float:
	get:
		return timeline.duration
	set(value):
		timeline.duration = value
var auto_play := true
var picture:Texture2D                                       # chấm của bộ Thủy Mặc, thay cho hình trong sheet

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = Vector2(19,19)
	visibility_changed.connect(activated)
	activated()

func apply(sheet:Texture2D):
	if picture:
		texture = picture
	elif sheet and sheet.get_size()==Vector2(1100,110):
		var image := AtlasTexture.new()
		image.atlas = sheet
		image.region = Rect2(7*110,0,32,32)
		image.filter_clip = true
		texture = image
	else:
		texture = null
	queue_redraw()

func activated():
	if is_visible_in_tree() and auto_play:
		play()
	else:
		stop()

func play():
	timeline.play()
	self_modulate.a = timeline.alpha
	set_process(true)

func stop():
	timeline.stop()
	set_process(false)

func _process(delta:float):
	self_modulate.a = timeline.advance(delta)

func _draw():
	if not texture:
		draw_circle(size/2,8,Color("ffe5ac"))
		draw_circle(size/2,6,Color("d82c27"))
