extends Node2D

const Ink = preload("ink.gd")
var ink:Theme
var backdrop := ColorRect.new()
var scene := TextureRect.new()
var logo := TextureRect.new()
var back := TextureButton.new()
var exit_game := TextureButton.new()
var enter := TextureButton.new()

func _ready():
	hide()
	backdrop.color = Color.BLACK
	add_child(backdrop)
	for rect in [scene,logo]:
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
	for button in [back,exit_game,enter]:
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		add_child(button)
	set_notify_transform(true)
	get_viewport().size_changed.connect(layout)

func dress(theme:Theme):
	ink = theme
	back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	Ink.plate(exit_game,theme,"nut_nguy_hiem","Thoát Game")
	Ink.plate(enter,theme,"nut_chinh","Chơi Ngay")

func display(skins:Dictionary,phase:String):
	scene.texture = skins.get("scene")
	logo.texture = skins.get("logo")
	back.texture_normal = skins.get("back")
	exit_game.texture_normal = skins.get("exit")
	enter.texture_normal = skins.get("enter")
	back.visible = back.texture_normal!=null and phase in ["roster","creation"]
	exit_game.visible = exit_game.texture_normal!=null and phase=="roster"
	enter.visible = enter.texture_normal!=null and phase=="roster"
	if ink:
		logo.texture = Ink.image(ink,"logo") if logo.texture else null
		back.texture_normal = Ink.image(ink,"nut_quay_lai")
		exit_game.texture_normal = null
		enter.texture_normal = null
	visible = phase in ["roster","creation","loading_villages"]
	layout()

func layout():
	if not visible:
		return
	var view := get_viewport_rect().size
	var scale_factor := preload("controls.gd").canvas_ratio(view)
	backdrop.global_position = Vector2.ZERO
	backdrop.size = view
	scene.global_position = Vector2.ZERO
	scene.size = view
	if ink:
		place(logo,Vector2(view.x,0),Vector2(-300,96),Vector2(540,138),scale_factor)
	else:
		place(logo,Vector2(view.x,0),Vector2(-167,138),Vector2(331,278),scale_factor)
	place(back,Vector2.ZERO,Vector2(86,86),Vector2(168,168),scale_factor)
	place(exit_game,Vector2(0,view.y),Vector2(130,-52),Vector2(209,61),scale_factor)
	place(enter,view,Vector2(-130,-52),Vector2(209,61),scale_factor)

func place(control:Control,anchor:Vector2,offset:Vector2,dimensions:Vector2,ratio:float):
	control.size = dimensions*ratio
	control.global_position = anchor+offset*ratio-control.size/2

func _notification(what:int):
	if what==NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		layout()
