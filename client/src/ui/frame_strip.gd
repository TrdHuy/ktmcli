extends TextureRect

var region := AtlasTexture.new()
var frames := 0
var duration := 1.0
var loop := true
var autoplay := true
var timing := preload("res://ui/sprite_timing.gd").new()
var playing:bool:
	get: return timing.playing
var index:int:
	get: return timing.index

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	region.filter_clip = true
	texture = region
	visibility_changed.connect(activation)
	stop()

func setup(sheet:Texture2D,count:int,seconds:float):
	stop()
	region.atlas = sheet
	frames = count
	duration = seconds
	activation()

func activation():
	if not is_visible_in_tree():
		stop()
	elif autoplay:
		play()

func play():
	stop()
	if not is_visible_in_tree() or not region.atlas:
		return
	timing.start(frames,duration)
	if not playing:
		return
	var cell := Vector2(region.atlas.get_width()/float(frames),region.atlas.get_height())
	region.region = Rect2(Vector2.ZERO,cell)
	self_modulate.a = 1
	set_process(true)

func stop():
	timing.playing = false
	self_modulate.a = 0
	set_process(false)

func _process(delta:float):
	if timing.advance(delta,loop):
		region.region.position.x = index*region.region.size.x
	elif not playing:
		stop()
