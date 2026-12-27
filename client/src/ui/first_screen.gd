extends Control

const Bar = preload("loading_bar.gd")
var art := {}
var backdrop := TextureRect.new()
var logo := TextureRect.new()
var ink := {}                                                # hình Thủy Mặc nằm sẵn trong app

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
	if visible or not (images.has("nen_tai") or images.has_all(["role_intro_first.png","role_intro_logo.png"])):
		return
	art = images
	if not images.has("nen_tai"):
		backdrop.texture = images["role_intro_first.png"]
		logo.texture = images["role_intro_logo.png"]
	if art.has("nen_tai"):
		ink = art
	show()

func layout(view:Vector2):
	if not visible:
		return
	size = view
	queue_redraw()
	backdrop.size = view
	var area := Bar.intro_logo(view)
	logo.size = area.size
	logo.position = area.position

func _draw():
	if ink:
		Bar.draw_scene(self,ink.nen_tai)
		Bar.draw_logo(self,ink.logo)

func dismiss():
	ink = {}
	art = {}
	hide()
	backdrop.texture = null
	logo.texture = null
