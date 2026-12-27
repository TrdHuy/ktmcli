extends Sprite2D

enum Event { NONE, CIRCLE, FINISH }

var clip := {}
var elapsed := 0.0
var pose := -1
var first_pass := true
var circles := 0
var finished := false
var origin := Vector2.ZERO
var native_size := Vector2.ZERO
var live := preload("live_role.gd").new()

func _ready():
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	add_child(live)
	stop()
	visibility_changed.connect(on_visibility)

func stop():
	set_process(false)
	clip = {}
	texture = null
	pose = -1
	live.stop()
	hide()

func on_visibility():
	set_process(false)
	if live.data:
		live.set_process(false)
		if is_visible_in_tree():
			live.replay()
		return
	if is_visible_in_tree() and clip.get("auto_start",true):
		play()

# Selecting another role of the same sex keeps the same object active.
# Explicit playback, in contrast, always restarts from its first frame.
func activate(data:Dictionary,sheet:Texture2D):
	if data.has("waves"):
		if not visible or not is_same(live.data,data):
			stop()
			live.start(data)
			show()
			layout()
		return
	if visible and texture==sheet and clip==data:
		return
	live.stop()
	clip = data
	texture = sheet
	pose = -1
	region_rect = Rect2()
	native_size = data.get("size",Vector2.ZERO)
	origin = data.get("origin",Vector2.ZERO)
	if visible:
		on_visibility()
	else:
		show()

func play():
	if clip.get("frames",[]).is_empty():
		return
	first_pass = true
	circles = 0
	finished = false
	show_frame(0)
	set_process(true)

func _process(delta:float):
	advance(delta)

func advance(delta:float) -> Event:
	if not is_processing():
		return Event.NONE
	var length:int = clip.frames.size() if first_pass else int(clip.stop-clip.start)
	var duration:float = clip.first if first_pass else clip.repeat
	elapsed += delta
	# A coroutine can resume at most once per rendered frame. A long frame
	# doesn't skip poses or shorten the next WaitForSeconds.
	if elapsed*length<duration:
		return Event.NONE
	var next := pose+1
	var at_end:bool = next>=clip.frames.size()
	if at_end or (not first_pass and next>=clip.stop):
		if not clip.get("loop",true):
			finished = true
			set_process(false)
			return Event.FINISH
		first_pass = false
		show_frame(int(clip.start))
		# A shortened repeat range wraps without CircleCompleted in Unity.
		if at_end:
			circles += 1
			return Event.CIRCLE
	else:
		show_frame(next)
	return Event.NONE

func show_frame(index:int):
	elapsed = 0.0
	pose = index
	var row:Array = clip.frames[pose]
	region_rect = Rect2(row[0],row[1],row[2],row[3])
	# The two role sheets already contain native-size, cropped frames.
	var options:Dictionary = row[6] if row.size()>6 else {}
	if options.get("pixel_perfect",true):
		native_size = region_rect.size*float(options.get("scale",1.0))
	if not clip.get("use_origin",false):
		origin = Vector2(row[4],row[5])
	layout()

func layout():
	if live.data:
		scale = Vector2.ONE
		global_position = Vector2.ZERO
		var extent := get_viewport_rect().size
		live.place(extent,preload("controls.gd").canvas_ratio(extent))
		return
	if pose<0:
		return
	var view := get_viewport_rect().size
	var ratio := preload("controls.gd").canvas_ratio(view)
	scale = native_size/region_rect.size*float(clip.scale)*ratio
	global_position = Vector2(view.x/2,view.y)+origin*ratio
