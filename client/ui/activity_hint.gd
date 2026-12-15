extends TextureRect

var duration := 2.0
var auto_play := true
var elapsed := 0.0
var rising := true
var hold := 0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = Vector2(19,19)
	visibility_changed.connect(activated)
	activated()

func apply(sheet:Texture2D):
	if sheet and sheet.get_size()==Vector2(1100,110):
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
	elapsed = 0
	rising = true
	hold = 0
	self_modulate.a = 0
	set_process(true)

func stop():
	set_process(false)

func _process(delta:float):
	# Each half of the original coroutine yields at the endpoint and again
	# before the next interpolation begins.
	if hold>0:
		hold -= 1
		return
	var half := duration/2
	elapsed += delta
	var ratio := clampf(elapsed/half,0.0,1.0) if half>0 else 1.0
	self_modulate.a = ratio if rising else 1.0-ratio
	if ratio>=1:
		rising = not rising
		elapsed = 0
		hold = 2

func _draw():
	if not texture:
		draw_circle(size/2,8,Color("ffe5ac"))
		draw_circle(size/2,6,Color("d82c27"))
