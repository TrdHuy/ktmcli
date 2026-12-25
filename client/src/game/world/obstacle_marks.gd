extends RefCounted

var scene_core := KtmSceneMotion.new()

var enabled := false
var local := true
var retry := 0.0
var slots := {}

func enable(value:bool):
	scene_core.enable_marks(value)
	enabled = value
	retry = 0.0

func update(dt:float,leader:Vector2,server:Vector2i,extent:Vector2i,cell:Vector2i,grid:PackedByteArray):
	if not enabled:
		return
	var result:Dictionary = scene_core.update_marks(local,dt,leader,server,extent,cell,grid)
	slots.assign(result)

func rectangles(leader:Vector2,origin:Vector2) -> Array[Rect2]:
	var result:Array[Rect2] = []
	for entry in slots.values():
		var point:Vector2 = origin+(leader+entry.offset)*Vector2(1,-1)
		result.append(Rect2(point-entry.size*0.5,entry.size))
	return result
