extends RefCounted

static var spatial_core := KtmSpatial.new()

var point := Vector2.ZERO
var velocity := Vector2.ZERO
var tracking := false

func reset():
	tracking = false
	velocity = Vector2.ZERO

func advance(target:Vector2,dt:float,smooth:bool=true) -> Vector2:
	var state:Array = spatial_core.camera(point,velocity,tracking,target,dt,smooth)
	point = state[0]
	velocity = state[1]
	tracking = state[2]
	return point
