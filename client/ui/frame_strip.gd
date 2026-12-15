extends TextureRect

var region := AtlasTexture.new()
var frames := 0
var duration := 1.0
var loop := true
var autoplay := true
var playing := false
var index := 0
var elapsed := 0.0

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
	if not is_visible_in_tree() or not region.atlas or frames<=0 or duration<=0:
		return
	index = 0
	elapsed = 0
	playing = true
	var cell := Vector2(region.atlas.get_width()/float(frames),region.atlas.get_height())
	region.region = Rect2(Vector2.ZERO,cell)
	self_modulate.a = 1
	set_process(true)

func stop():
	playing = false
	self_modulate.a = 0
	set_process(false)

func _process(delta:float):
	if not playing:
		return
	elapsed += delta
	if elapsed<duration/frames:
		return
	# WaitForSeconds resumes the coroutine once, even after a long frame.
	elapsed = 0
	index += 1
	if index>=frames:
		if not loop:
			stop()
			return
		index = 0
	region.region.position.x = index*region.region.size.x
