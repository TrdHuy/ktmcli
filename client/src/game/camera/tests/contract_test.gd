extends RefCounted

const Camera = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

class FakeCamera extends Camera.Camera:
	var quality := 0
	var layer := CanvasLayer.new()
	func _init():
		add_child(layer)
	func world() -> CanvasLayer: return layer
	func configure(value: int) -> void: quality = value

func run():
	var camera := FakeCamera.new()
	var scene := Node2D.new()
	camera.world().add_child(scene)
	camera.configure(2)
	check(camera.world()==camera.world() and camera.quality==2 and camera.is_ancestor_of(scene),"cảnh nằm dưới camera, đổi mức không gỡ cảnh ra")
	camera.free()
	return problems
