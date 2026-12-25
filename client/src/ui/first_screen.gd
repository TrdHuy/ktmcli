extends Control

const Bar = preload("res://ui/loading_bar.gd")
var art := {}
var backdrop := TextureRect.new()
var logo := TextureRect.new()

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	for picture in [backdrop,logo]:
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(picture)
	backdrop.modulate = Color("ffffe1")

func present(images:Dictionary):
	if visible or not images.has_all(["role_intro_first.png","role_intro_logo.png"]):
		return
	art = images
	backdrop.texture = images["role_intro_first.png"]
	logo.texture = images["role_intro_logo.png"]
	show()

func layout(view:Vector2):
	if not visible:
		return
	size = view
	backdrop.size = view
	var area := Bar.intro_logo(view)
	logo.size = area.size
	logo.position = area.position

func dismiss():
	art = {}
	hide()
	backdrop.texture = null
	logo.texture = null
