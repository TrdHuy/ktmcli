extends RefCounted

# Each coroutine starts at the first endpoint and yields once at the
# final endpoint. Delta time is not clamped on the last intermediate frame.
enum Kind { MOVE, ZOOM, SWING }
var kind := Kind.MOVE
var duration := 0.0
var velocity := 0.0
var acceleration := 0.0
var started := false
var playing := false
var direction := Vector2.ZERO
var scale_delta := Vector2.ZERO
var leg_from := Vector3.ZERO
var leg_to := Vector3.ZERO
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
	# Start runs only once. Reactivation does not resume stopped coroutines.
	if started:
		return
	started = true
	if autoplay:
		play()

func play():
	playing = true
	completed = false
	forward = true
	begin_leg()
	if kind==Kind.MOVE:
		var displacement := target-origin
		var distance := displacement.length()
		direction = displacement/distance if distance>0.00001 else Vector2.ZERO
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
		# Each half-swing captures its own endpoints.
		leg_from = first if forward else last
		leg_to = last if forward else first
		rotation = angles(leg_from)
	else:
		scale_delta = target-origin
		value = origin

# Position and scale use the source Vector2-to-Vector3 conversion. Rotation
# is already local, preserving the original independent component updates.
func apply(node:Node3D):
	match kind:
		Kind.MOVE:
			node.position = Vector3(value.x,value.y,0)
		Kind.ZOOM:
			node.scale = Vector3(value.x,value.y,0)
		Kind.SWING:
			node.quaternion = rotation

func stop():
	playing = false

func take_completion() -> bool:
	var pending := completed
	completed = false
	return pending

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
			rotation = angles(leg_to)
		else:
			value = target
		return
	elapsed += delta
	match kind:
		Kind.MOVE:
			var delta_distance := velocity*elapsed+0.5*acceleration*elapsed*elapsed
			value = origin+direction*delta_distance
		Kind.ZOOM:
			value = origin+scale_delta*(elapsed/length)
		Kind.SWING:
			var t := elapsed/length
			rotation = angles(leg_from.lerp(leg_to,t))

# Local locks run after the caller's movement update on every frame.
static func lock_rotation(node:Node3D,degrees:Vector3):
	node.quaternion = angles(degrees)

static func lock_depth(node:Node3D,z:float):
	node.position = fixed_depth(node.position,z)
