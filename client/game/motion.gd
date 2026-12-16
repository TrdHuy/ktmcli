extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")

const DIRECTIONS := [Vector2(1,0),Vector2(1,0.41),Vector2(1,1),Vector2(0.41,1),
	Vector2(0,1),Vector2(-0.41,1),Vector2(-1,1),Vector2(-1,0.41),
	Vector2(-1,0),Vector2(-1,-0.41),Vector2(-1,-1),Vector2(-0.41,-1),
	Vector2(0,-1),Vector2(0.41,-1),Vector2(1,-1),Vector2(1,-0.41)]
var last := -1000
var previous := -1
var held := false
var path := []
var marker := Vector2.INF
var navigating := false
var final_heading := -1
var walking := false
var tired := false
var exhausted := false
var origin_point := Vector2.ZERO
var waypoint := Vector2.INF
var segment_time := 0.0
var segment_span := 0.0
var segment_rate := 0.0
var facing := 0
var packet := {}
var departure := {}
var initial := false

const FOLLOW_MS := 200
var following := -1
var follow_range := 0
var next_follow := 0

static func follow_point(pos:Vector2,target:Vector2,speed:int,walk:bool) -> Vector2:
	var native := Core.bridge()
	if not native:
		return script_follow_point(pos,target,speed,walk)
	var actual = native.follow_point(pos,target,speed,walk)
	if Core.mode=="native":
		return actual
	var expected = script_follow_point(pos,target,speed,walk)
	Core.check("follow_point",actual,expected)
	return expected

static func script_follow_point(pos:Vector2,target:Vector2,speed:int,walk:bool) -> Vector2:
	var velocity := speed*15.0/(2.0 if walk else 1.0)
	return Vector2(Vector2i(pos+pos.direction_to(target)*velocity*(FOLLOW_MS/1000.0)))

# Keep the route visible to movement owners while the first pose loads.
# A newer route, map or stop must invalidate this packet before dispatch.
func defer_departure(pos:Vector2,speed:=0):
	if not initial or not path:
		return
	for node:Vector2 in path:
		if node!=pos:
			if node.distance_to(pos)>velocity(speed)*0.025:
				facing = heading(node-pos)
			departure = packet
			packet = {}
			return

func release_departure():
	packet = departure
	departure = {}
	initial = false

static func heading(step:Vector2) -> int:
	var native := Core.bridge()
	if not native:
		return script_heading(step)
	var actual = native.heading(step)
	if Core.mode=="native":
		return actual
	var expected = script_heading(step)
	Core.check("heading",actual,expected)
	return expected

static func script_heading(step:Vector2) -> int:
	return posmod(6-floori((rad_to_deg(step.angle())+22.5)/45.0),8)

static func entry_headings(points:Array,origin:Vector2) -> Array:
	var directions := []
	for i in range(1,points.size()):
		var point := Vector2(Vector2i(points[i]))
		if point!=origin:
			var direction := heading(point-origin)
			if direction not in directions:
				directions.append(direction)
				if directions.size()==2:
					break
		origin = point
	return directions

static func sector(degree:float) -> int:
	var native := Core.bridge()
	if not native:
		return script_sector(degree)
	var actual = native.motion_sector(degree)
	if Core.mode=="native":
		return actual
	var expected = script_sector(degree)
	Core.check("sector",actual,expected)
	return expected

static func script_sector(degree:float) -> int:
	# The reference leaves this interval outside both neighbouring sectors.
	if degree>=123.72 and degree<123.75:
		return 0
	return floori((degree+11.25)/22.5)%16

func sample(intent:Vector2,now:int,locked:=false) -> int:
	var native := Core.bridge()
	if not native:
		return script_sample(intent,now,locked)
	var state:Array = native.motion_sample(intent,now,locked,last,previous,held,facing)
	if Core.mode=="native":
		last = state[1]
		previous = state[2]
		held = state[3]
		facing = state[4]
		return state[0]
	var expected := script_sample(intent,now,locked)
	Core.check("move input",state,[expected,last,previous,held,facing])
	return expected

func script_sample(intent:Vector2,now:int,locked:bool) -> int:
	if intent.is_zero_approx():
		var release := held
		held = false
		return -2 if release else -1
	held = true
	var degrees := fposmod(rad_to_deg(intent.angle()),360.0)
	if locked:
		if now-last>=200:
			facing = posmod(6-floori((degrees+22.5)/45.0),8)
			previous = -1
			last = now
		return -1
	var direction := script_sector(degrees)
	if now-last < (1000 if direction==previous else 200):
		return -1
	previous = direction
	last = now
	return direction

func advance(world,pos:Vector2,intent:Vector2,speed:int,now:int,dt:float,locked:=false,allow_input:=true) -> Vector2:
	pos = drive(world,pos,intent,speed,now,locked,allow_input)
	return integrate(pos,speed,dt)

func drive(world,pos:Vector2,intent:Vector2,speed:int,now:int,locked:bool,allow_input:bool) -> Vector2:
	packet = {}
	var command := sample(intent,now,locked) if allow_input else -1
	if command==-2:
		var sent := departure.is_empty() and not path.is_empty()
		cancel()
		if sent:
			packet = {"stop":Vector2i(pos),"direction":facing}
		return pos
	if command>=0 and speed>0:
		var target:Vector2 = pos+DIRECTIONS[command].normalized()*speed*15*1.5
		var result:Dictionary = world.joystick_route(pos,target)
		if result.path:
			start(result)
			pos = Vector2(Vector2i(result.origin))
	return pos

func stamina(current:int,maximum:int):
	# Route admission uses <=5%, but crossing a waypoint checks strictly below 5%.
	tired = should_walk(current,maximum)
	exhausted = maximum>0 and current*100<5*maximum

func velocity(speed:int) -> float:
	return floorf(speed*15.0/(2 if walking else 1))

func interpolating() -> bool:
	return not path.is_empty() and waypoint==path[0]

func integrate(pos:Vector2,speed:int,dt:float) -> Vector2:
	if departure:
		return pos
	while path and dt>0 and speed>0:
		if waypoint!=path[0] and exhausted:
			walking = true
		var rate := velocity(speed)
		if waypoint!=path[0] or rate!=segment_rate:
			origin_point = pos
			waypoint = path[0]
			segment_time = 0.0
			segment_span = pos.distance_to(waypoint)/rate
			segment_rate = rate
			if segment_span>0.025:
				facing = heading(pos.direction_to(waypoint))
		# A snap has no yield. A timed segment finishes on its own frame.
		if segment_span>=0.01:
			segment_time += dt
			if segment_time+0.0000001<segment_span:
				# Interpolate from the fixed origin so subpixel steps still accumulate.
				return Vector2(Vector2i(origin_point.lerp(waypoint,segment_time/segment_span)))
			dt = 0
		pos = Vector2(Vector2i(path.pop_front()))
		waypoint = Vector2.INF
	if path.is_empty() and final_heading>=0:
		facing = final_heading
		final_heading = -1
	return pos

func cancel():
	waypoint = Vector2.INF
	following = -1
	initial = false
	departure = {}
	packet = {}
	marker = Vector2.INF
	navigating = false
	path.clear()
	final_heading = -1
	walking = false

# The endpoint overload rejects (0,0). Encoded routes may legitimately
# pass through it and skip the first field without parsing it.
static func between(world,start:Vector2,end:Vector2,pos:Vector2) -> Array:
	if start==Vector2.ZERO or end==Vector2.ZERO:
		return []
	var result:Dictionary = world.journey(start,end,pos)
	return result.path if result.path and result.path.size()>=2 else []

static func coordinate(token:String):
	var text := token.strip_edges()
	if not text.is_valid_int():
		return null
	var digits := text.substr(1) if text[0] in ["-","+"] else text
	digits = digits.lstrip("0")
	if digits.length()>10:
		return null
	var number := digits.to_int()*(-1 if text[0]=="-" else 1)
	return number if number>=-2147483648 and number<=2147483647 else null

static func decode_nodes(encoded:String,skip_first:=true) -> Array:
	var fields := encoded.split("|")
	if fields.size()<2:
		return []
	var points := []
	for i in range(1 if skip_first else 0,fields.size()):
		var pair := fields[i].split("_",true,2)
		if pair.size()<2:
			return []
		var x = coordinate(pair[0])
		var y = coordinate(pair[1])
		if x==null or y==null:
			return []
		points.append(Vector2(x,y))
	return points

func redirect(world,pos:Vector2,event:Dictionary) -> Vector2:
	cancel()
	if event.has("stop"):
		if pos.distance_to(event.stop)<=20.0:
			facing = event.direction
			return event.stop
		path = between(world,pos,event.stop,pos)
		if path:
			final_heading = event.direction
		return pos
	if pos.distance_to(event.from)>=500:
		pos = event.from
	# The initial position prepended by the remote route is already
	# consumed when movement starts at the actor's current coordinate.
	path = between(world,event.from,event.to,pos) if event.nodes.is_empty() else decode_nodes(event.nodes)
	if path:
		walking = event.walk or exhausted
	return pos

static func cycle_ms(speed:int) -> float:
	var native := Core.bridge()
	if not native:
		return script_cycle_ms(speed)
	var actual = native.cycle_ms(speed)
	if Core.mode=="native":
		return actual
	var expected = script_cycle_ms(speed)
	Core.check("cycle_ms",actual,expected)
	return expected

static func script_cycle_ms(speed:int) -> float:
	return 100.0+700.0*(1.0-clampi(speed,0,30)/30.0)

static func should_walk(stamina:int,maximum:int) -> bool:
	var native := Core.bridge()
	if not native:
		return script_should_walk(stamina,maximum)
	var actual = native.should_walk(stamina,maximum)
	if Core.mode=="native":
		return actual
	var expected = script_should_walk(stamina,maximum)
	Core.check("should_walk",actual,expected)
	return expected

static func script_should_walk(stamina:int,maximum:int) -> bool:
	return maximum>0 and int(stamina*100.0/maximum)<=5

func start(result:Dictionary) -> Dictionary:
	if not result.get("path") or result.path.size()<2:
		return {}
	var nodes := PackedStringArray()
	var starting := not path or not departure.is_empty()
	cancel()
	initial = starting
	walking = tired
	for point in result.path:
		var node := Vector2i(point)
		nodes.append("%d_%d"%[node.x,node.y])
		path.append(Vector2(node))
	packet = {"origin":Vector2i(result.origin),"target":Vector2i(result.target),"path":"|".join(nodes)}
	path.pop_front()
	return packet
