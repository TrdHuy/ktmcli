extends SceneTree

const Sprites = preload("res://src/game/actors/sprites.gd")
const Trail = preload("res://src/game/actors/sprite_trail.gd")

func _initialize():
	check.call_deferred()

func check():
	var scene := Sprites.new()
	scene.hide()
	root.add_child(scene)
	scene.state = {"origin":Vector2.ZERO}
	var sheet := GradientTexture2D.new()
	var layers := []
	for x in 299:
		layers.append([0,sheet,[x,0,1,1,x,0]])
	var first := Trail.new()
	var second := Trail.new()
	var unit := {"trail":first,"lift":0,"parts":layers}
	scene.sample_trail(unit,Vector2.ONE,false)
	unit.trail = second
	unit.parts = layers.slice(0,2)
	scene.sample_trail(unit,Vector2.ZERO,false)
	assert(first.frames[0].layers.size()==299)
	assert(second.frames[0].layers.size()==1)
	var saved:Array = first.frames[0].layers.front()
	var stale:Dictionary = first.frames.front()
	var spare := Trail.new()
	spare.capture(Vector2.ZERO,Color.WHITE,unit.parts,scene.trail_slots)
	assert(not spare.frames)
	first.advance(0.3)
	assert(first.frames.is_empty() and stale.layers.is_empty() and saved.is_empty())
	assert(second.frames[0].layers[0][0]==sheet)
	spare.capture(Vector2.ZERO,Color.WHITE,unit.parts,scene.trail_slots)
	assert(is_same(saved,spare.frames[0].layers.front()))
	first.clear()
	first.clear()
	assert(saved[0]==sheet and scene.trail_slots.idle.size()==297)
	second.clear()
	second.clear()
	assert(scene.trail_slots.idle.size()==298)
	spare = null
	assert(scene.trail_slots.idle.size()==300)
	assert(scene.trail_slots.idle.all(func(layer):return layer.is_empty()))
	print("PASS FIFO reuse, no stale frame reference, expiry, duplicate clear and owner release")
	scene.free()
	print("PASS shared trail slot limit")
	quit()
