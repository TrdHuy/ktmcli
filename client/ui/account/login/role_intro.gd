extends Sprite2D

var clip := {}
var elapsed := 0.0
var pose := -1

func _ready():
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	stop()

func stop():
	set_process(false)
	clip = {}
	texture = null
	pose = -1
	hide()

func play(data:Dictionary,sheet:Texture2D):
	if texture==sheet and not clip.is_empty():
		return
	clip = data
	texture = sheet
	elapsed = 0.0
	pose = -1
	advance(0.0)
	show()
	set_process(true)

func _process(delta:float):
	advance(delta)

func advance(delta:float):
	elapsed += delta
	var index:int
	if elapsed<clip.first:
		index = floori(elapsed*clip.frames.size()/clip.first)
	else:
		# The last pose is played on the first pass only. The repeat end is exclusive.
		var phase:float = fposmod(elapsed-clip.first,clip.repeat)/clip.repeat
		index = int(clip.start)+floori(phase*(clip.stop-clip.start))
	if pose==index:
		return
	pose = index
	var row:Array = clip.frames[index]
	region_rect = Rect2(row[0],row[1],row[2],row[3])
	layout()

func layout():
	if pose<0:
		return
	var row:Array = clip.frames[pose]
	var view := get_viewport_rect().size
	var ratio := view.y/1080.0
	scale = Vector2.ONE*clip.scale*ratio
	global_position = Vector2(view.x/2,view.y)+Vector2(row[4],row[5])*ratio
