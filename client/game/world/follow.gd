extends RefCounted

# Main scene smoothing time, in seconds. The camera never changes simulation coordinates.
const DAMP := 0.05
var point := Vector2.ZERO
var velocity := Vector2.ZERO
var tracking := false

func reset():
	tracking = false
	velocity = Vector2.ZERO

func advance(target:Vector2,dt:float,smooth:bool=true) -> Vector2:
	if not tracking or not smooth:
		point = target
		velocity = Vector2.ZERO
		tracking = smooth
		return point
	if dt<=0:
		return point
	var rate := 2.0/DAMP
	var factor := rate*dt
	var decay := 1.0/(1.0+factor+0.48*factor*factor+0.235*factor*factor*factor)
	var error := point-target
	var delta := (velocity+rate*error)*dt
	velocity = (velocity-rate*delta)*decay
	var next := target+(error+delta)*decay
	if (target-point).dot(next-target)>0:
		velocity = Vector2.ZERO
		next = target
	point = next
	return point
