extends Node2D
# Vẽ nhân vật bằng lưới dựng sẵn cho từng frame. Dùng lại cách xếp lớp và điểm neo của renderer production.
const Sprites = preload("res://src/game/stage/sprites.gd")
var state := {}

func render(data:Dictionary):
	state = data
	queue_redraw()

func _draw():
	if state.is_empty():
		return
	var units := []
	for entry in state.players:
		units.append([entry.pos,entry])
	Sprites.order(units,state.origin,{})
	for unit in units:
		var entry:Dictionary = unit[1]
		draw_mesh(entry.mesh,entry.sheet,Transform2D(0,unit[0]+Sprites.MODEL_OFFSET),entry.get("tint",Color.WHITE))
