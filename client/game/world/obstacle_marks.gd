extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")
var scene_core := Core.scene()

# Disabled on the original leader prefab. Keep the indexed slots relative
# to the leader so skipped cells outside the map stay attached to the root.
const RADIUS := 15
var enabled := false
var local := true
var retry := 0.0
var slots := {}

func enable(value:bool):
	if scene_core:
		scene_core.enable_marks(value)
	enabled = value
	retry = 0.0

func update(dt:float,leader:Vector2,server:Vector2i,extent:Vector2i,cell:Vector2i,grid:PackedByteArray):
	if not enabled:
		return
	if scene_core:
		var result:Dictionary = scene_core.update_marks(local,dt,leader,server,extent,cell,grid)
		if Core.mode=="native":
			slots.assign(result)
			return
		script_update(dt,leader,server,extent,cell,grid)
		Core.check("obstacle slots",result,slots)
		return
	script_update(dt,leader,server,extent,cell,grid)

func script_update(dt:float,leader:Vector2,server:Vector2i,extent:Vector2i,cell:Vector2i,grid:PackedByteArray):
	retry -= dt
	if retry>0:
		return
	if cell.x<=0 or cell.y<=0 or extent.x<=0 or extent.y<=0 or grid.size()!=extent.x*extent.y:
		retry = 1.0
		return
	# Local space uses X spacing on both axes. The server path uses integer
	# grid coordinates with independent horizontal and vertical spacing.
	var point := leader/cell.x if local else Vector2(server/cell)
	var center := Vector2i(point)
	for y in range(maxi(0,center.y-RADIUS),mini(extent.y-1,floori(point.y+RADIUS)+1)):
		for x in range(maxi(0,center.x-RADIUS),mini(extent.x-1,floori(point.x+RADIUS)+1)):
			var tile := Vector2i(x,y)
			var index := tile-center
			if grid[y*extent.x+x]==1:
				slots.erase(index)
			else:
				slots[index] = {"offset":Vector2(tile*cell)-leader,"size":Vector2(cell)}

func rectangles(leader:Vector2,origin:Vector2) -> Array[Rect2]:
	var result:Array[Rect2] = []
	for entry in slots.values():
		var point:Vector2 = origin+(leader+entry.offset)*Vector2(1,-1)
		result.append(Rect2(point-entry.size*0.5,entry.size))
	return result
