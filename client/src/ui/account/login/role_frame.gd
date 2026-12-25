extends Node2D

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

func display(skins:Dictionary,phase:String):
	scene.texture = skins.get("scene")
	logo.texture = skins.get("logo")
	back.texture_normal = skins.get("back")
	exit_game.texture_normal = skins.get("exit")
	enter.texture_normal = skins.get("enter")
	back.visible = back.texture_normal!=null and phase in ["roster","creation"]
	exit_game.visible = exit_game.texture_normal!=null and phase=="roster"
	enter.visible = enter.texture_normal!=null and phase=="roster"
	visible = phase in ["roster","creation","loading_villages"]
	layout()

func layout():
	if not visible:
		return
	var view := get_viewport_rect().size
	var scale_factor := preload("res://ui/account/login/controls.gd").canvas_ratio(view)
	backdrop.global_position = Vector2.ZERO
	backdrop.size = view
	scene.global_position = Vector2.ZERO
	scene.size = view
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
