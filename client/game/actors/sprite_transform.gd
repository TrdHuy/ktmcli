extends RefCounted

# Each coroutine starts at the first endpoint and yields once at the
# final endpoint. Delta time is not clamped on the last intermediate frame.
enum Kind { MOVE, ZOOM, SWING }
var kind := Kind.MOVE
var duration := 0.0
var velocity := 0.0
var acceleration := 0.0
var playing := false
var completed := false
var origin := Vector2.ZERO
var target := Vector2.ZERO
var value := Vector2.ZERO
var first := Vector3.ZERO
var last := Vector3.ZERO
var rotation := Quaternion.IDENTITY
var elapsed := 0.0
var endpoint := false
var forward := true

static func angles(degrees:Vector3) -> Quaternion:
	# Apply Z, then X, then Y, in the original local coordinate system.
	var radians := degrees*(PI/180.0)
	return Quaternion(Vector3.UP,radians.y)*Quaternion(Vector3.RIGHT,radians.x)*Quaternion(Vector3.BACK,radians.z)

static func fixed_depth(position:Vector3,z:float) -> Vector3:
	return Vector3(position.x,position.y,z)

func start(autoplay:bool):
	if autoplay:
		play()

func play():
	playing = true
	completed = false
	forward = true
	begin_leg()
	if kind==Kind.MOVE:
		var distance := origin.distance_to(target)
		if acceleration!=0.0:
			var squared := velocity*velocity+2.0*acceleration*distance
			duration = (sqrt(squared)-velocity)/acceleration if squared>=0 else NAN
		elif velocity==0.0:
			duration = INF if distance>0 else 0.0
		else:
			duration = distance/velocity

func begin_leg():
	elapsed = 0.0
	endpoint = false
	if kind==Kind.SWING:
		rotation = angles(first if forward else last)
	else:
		value = origin

func stop():
	playing = false

func advance(delta:float):
	if not playing:
		return
	if endpoint:
		if kind==Kind.SWING:
			forward = not forward
			begin_leg()
		else:
			playing = false
			completed = kind==Kind.MOVE
		return
	var length := duration/2 if kind==Kind.SWING else duration
	if not elapsed<length:
		endpoint = true
		if kind==Kind.SWING:
			rotation = angles(last if forward else first)
		else:
			value = target
		return
	elapsed += delta
	match kind:
		Kind.MOVE:
			var delta_distance := velocity*elapsed+0.5*acceleration*elapsed*elapsed
			value = origin+origin.direction_to(target)*delta_distance
		Kind.ZOOM:
			value = origin.lerp(target,elapsed/length)
		Kind.SWING:
			var t := elapsed/length
			rotation = angles(first.lerp(last,t) if forward else last.lerp(first,t))
