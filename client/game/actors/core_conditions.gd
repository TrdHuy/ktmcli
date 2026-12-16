extends "res://game/actors/conditions.gd"

var mode := str(ProjectSettings.get_setting("ktmcore/actor_turns","script"))
var bridge:RefCounted
var managed := {}
var comparing := false
static var announced := false

func change(row:Dictionary,point:Vector2,motion) -> Dictionary:
	var key:int = row[2]
	if key<0 or key>=26:
		return {}
	# Most scene actors never receive a condition. Only allocate a clock
	# when its first packet arrives, preserving a previously skipped turn.
	if not bridge and mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmActorTurns"):
			bridge = ClassDB.instantiate(&"KtmActorTurns")
		if not bridge:
			push_error("KTM_TURNS missing extension")
		elif held:
			bridge.refresh(0.0,false)
	if not bridge:
		return super.change(row,point,motion)
	var op:int = row[4]
	var duration:float = row.get(3,0.0)
	var target := Vector2(row.get(5,0),row.get(6,0))
	var result:Array = bridge.change(key,op,duration,target,point)
	if mode=="compare":
		comparing = true
		var original := super.change(row,point,motion)
		comparing = false
		var stopped := op==1 and is_finite(duration) and duration>0 and not move_allowed()
		if original!=result[1] or stopped!=result[0]:
			push_error("KTM_TURNS mismatch condition change")
		sync_clock(key)
		return original
	if result[0]:
		motion.cancel()
	sync_clock(key)
	return result[1]

func remove(key:int):
	if bridge and not comparing:
		bridge.remove(key)
		managed.erase(key)
	super.remove(key)

# Keep the duration and elapsed time visible to pose and wound consumers.
# Only the core increments the timer in native mode.
func sync_clock(key:int):
	var value:Vector2 = bridge.clock(key)
	if mode=="compare":
		if active.get(key,0.0)!=value.x or (key<elapsed.size() and elapsed[key]!=value.y):
			push_error("KTM_TURNS mismatch clock")
	else:
		if value.x>0:
			active[key] = value.x
			if elapsed.size()<=key:
				elapsed.resize(key+1)
		else:
			active.erase(key)
		if key<elapsed.size():
			elapsed[key] = value.y
	if value.x>0:
		managed[key] = true
	else:
		managed.erase(key)

func advance(dt:float):
	if not bridge or comparing:
		super.advance(dt)
		return
	bridge.advance(dt)
	if mode=="compare":
		comparing = true
		super.advance(dt)
		comparing = false
	for key in managed.keys():
		sync_clock(key)

func refresh(dt:float,due:bool):
	if not bridge:
		super.refresh(dt,due)
		return
	bridge.refresh(dt,due)
	if mode=="compare":
		comparing = true
		super.refresh(dt,due)
		comparing = false
		if stunned()!=bridge.stunned() or tint()!=opacity.tint(bridge.tint()):
			push_error("KTM_TURNS mismatch held state")
	else:
		held = not due
		if due:
			shown_color = bridge.tint()
			shown_stun = bridge.stunned()
	if due and managed:
		if not announced:
			print("KTM_TURNS ",mode," STATUS")
			announced = true
		for key in managed.keys():
			sync_clock(key)

func mixed_color() -> Color:
	if bridge and mode=="native":
		return bridge.tint()
	return super.mixed_color()
