@tool
extends NinePatchRect

# Separate sprite textures, unlike a strip split into equal atlas regions.
@export var frames:Array[Texture2D] = []
@export var duration := 0.0
@export var pixel_perfect := false
var paused := false
@export var play_now := false
var index := -1
var remaining := 0.0
var interval := 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	visibility_changed.connect(activation)
	activation()

func activation():
	set_process(is_visible_in_tree())
	if is_processing():
		restart()

func restart():
	interval = duration/frames.size() if frames else 0.0
	remaining = 0.0
	advance()

func advance():
	if paused or frames.is_empty():
		return
	index += 1
	if index>=frames.size():
		index = 0
	texture = frames[index]
	if pixel_perfect and texture:
		size = texture.get_size()
	remaining = interval

func pause():
	paused = true

func resume():
	paused = false

func _process(delta:float):
	if frames.is_empty():
		paused = true
		index = -1
	if play_now:
		play_now = false
		restart()
		return
	# Pausing suppresses the next frame, but does not stop a pending wait.
	remaining -= delta
	if remaining<=0.0:
		advance()
