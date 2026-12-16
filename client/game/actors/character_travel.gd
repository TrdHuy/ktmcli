extends RefCounted

const Core = preload("res://game/world/core_spatial.gd")
var scene_core := Core.scene()

const WALK := 2
const RUN := 3
const SIT := 8
const SIT_DELAY := 0.2
const SIT_TIME := 1.0

const Trail = preload("res://game/actors/sprite_trail.gd")
var trail:Trail
var sampled_pose := ""
var waiting := false
var sampled_slot := -1
var sampled_layer := ""
var next_frame := 0.0
var playback := 0
var finished := false
var seated := false
var flying := false
var blink := false
var dragged := false
var lift := 0.0
var pending := []
var start := Vector2.ZERO
var destination := Vector2.ZERO
var duration := 1.0
var elapsed := 0.0
var frames := 0
var age := 0.0

func stop_trail():
	if trail:
		trail.clear()
		trail = null

func reset_view():
	waiting = false
	sampled_slot = -1
	sampled_layer = ""
	sampled_pose = ""
	next_frame = 0.0
	finished = false

func cancel():
	reset_view()
	stop_trail()
	seated = false
	flying = false
	blink = false
	dragged = false
	pending.clear()
	lift = 0.0
	elapsed = 0.0
	frames = 0
	age = 0.0

func receive(event:Dictionary,point:Vector2,motion,show_trail:=false) -> bool:
	if event.has("flight"):
		if not event.point.is_finite() or not is_finite(event.duration):
			return false
		if flying:
			cancel()
		if event.point==point:
			return false
		cancel()
		start = point
		destination = event.point
		duration = maxf(0,event.duration)
		flying = true
		blink = event.get("blink",false)
		dragged = event.get("dragged",false)
		if show_trail:
			trail = Trail.new()
		# Unity recalculates the facing from the flight vector after reading the packet.
		motion.facing = posmod(6-floori((rad_to_deg(point.direction_to(destination).angle())+22.5)/45.0),8)
	elif event.posture==SIT:
		pending.append({"time":SIT_DELAY,"point":event.point,"direction":event.direction})
	else:
		if event.posture in [WALK,RUN] and motion.path:
			motion.walking = event.posture==WALK
		return false
	motion.cancel()
	motion.packet = {}
	motion.held = false
	return true

func advance(point:Vector2,motion,dt:float,paused:bool) -> Vector2:
	if flying:
		elapsed += dt
		frames += 1
		if elapsed>=duration or is_equal_approx(elapsed,duration):
			cancel()
			return destination
		if trail:
			trail.advance(dt)
		# The flight coroutine keeps moving while only the animation is paused.
		if (blink or frames>3) and not paused:
			age += dt
		var fraction := elapsed/duration
		lift = 0.0 if blink else minf(150.0,start.distance_to(destination)*0.5)*(1.0-absf(2.0*fraction-1.0))
		return Vector2(Vector2i(start.lerp(destination,fraction)))
	if seated and not paused and not finished:
		age += dt
	for job in pending:
		job.time -= dt
	while pending and pending.front().time<=0.000001:
		var job:Dictionary = pending.pop_front()
		motion.facing = posmod(job.direction,8)
		point = job.point
		if not seated:
			seated = true
			age = 0.0
	return point

func action() -> String:
	if blink:
		return "Wound" if dragged else "RunAttack"
	return "Jump" if flying else ("Sit" if seated else "")

# One-shot sprites start after the matching set is available. Movement and
# lift use elapsed time even when a sprite has not arrived or is paused.
func sample(poses:Array,key:String) -> Array:
	if not scene_core:
		return script_sample(poses,key)
	var state:Array = scene_core.pose(poses.size(),key,[flying,blink,frames,seated,duration,age,
		sampled_slot,sampled_layer,playback,next_frame,finished,dragged])
	var pose:Array = [] if state[0]<0 else poses[state[0]]
	if Core.mode=="native":
		sampled_slot = state[1]
		sampled_layer = state[2]
		playback = state[3]
		next_frame = state[4]
		finished = state[5]
		return pose
	var original := script_sample(poses,key)
	Core.check("pose",pose,original)
	Core.check("pose clock",state.slice(1),[sampled_slot,sampled_layer,playback,next_frame,finished])
	return original

func script_sample(poses:Array,key:String) -> Array:
	if not poses or (flying and not blink and frames<3) or (not seated and not flying):
		return []
	var interval := (duration if flying else SIT_TIME)/poses.size()
	if sampled_slot<0 or sampled_layer!=key:
		sampled_layer = key
		sampled_slot = 0
		playback += 1
		next_frame = age+interval
		finished = false
	elif not finished and age+0.000001>=next_frame:
		if sampled_slot+1<poses.size():
			sampled_slot += 1
			next_frame = age+interval
		else:
			finished = true
	return poses[mini(sampled_slot,poses.size()-1)]
