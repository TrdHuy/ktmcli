extends RefCounted

var pointer := -2
var last := Vector2.ZERO

func begin(id:int,point:Vector2):
	if pointer==-2:
		pointer = id
		last = point

func finish(id:int):
	if id==pointer:
		pointer = -2

func move(id:int,point:Vector2,frame:Rect2,view:Vector2) -> Vector2:
	if pointer!=id:
		return frame.position
	var next := frame.position+point-last
	last = point
	# Unity checks all four corners with a bottom-left origin. The right
	# and top edges are exclusive. A rejected move still advances the pointer.
	if next.x<0 or next.y<=0 or next.x+frame.size.x>=view.x or next.y+frame.size.y>view.y:
		return frame.position
	return next
