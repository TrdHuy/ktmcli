extends RefCounted

# World coordinates, with depth computed from the world Y coordinate.
var live := []
var incoming := []

func clear():
	live.clear()
	incoming.clear()

func receive(rows:Array):
	incoming.append_array(rows)

func advance(delta:float) -> Array:
	for i in range(live.size()-1,-1,-1):
		var mark:Dictionary = live[i]
		mark.remaining -= delta
		if mark.remaining<=0.0:
			live.remove_at(i)
	# A zero-second wait still yields a frame after activation.
	for row in incoming:
		var span:Vector2 = Vector2.ONE*row.size
		live.append({"point":row.point,"depth":row.point.y,"size":span,"remaining":row.seconds,"scene_mark":true})
	incoming.clear()
	return live
