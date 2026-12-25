extends "res://game/actors/conditions.gd"

var bridge:RefCounted
var managed := {}
static var announced := false

func change(row:Dictionary,point:Vector2,motion) -> Dictionary:
	var key:int = row[2]
	if key<0 or key>=26:
		return {}
	# Most scene actors never receive a condition. Only allocate a clock
	# when its first packet arrives, preserving a previously skipped turn.
	if not bridge:
		bridge = KtmActorTurns.new()
		if held:
			bridge.refresh(0.0,false)
	var op:int = row[4]
	var duration:float = row.get(3,0.0)
	var target := Vector2(row.get(5,0),row.get(6,0))
	var result:Array = bridge.change(key,op,duration,target,point)
	if result[0]:
		motion.cancel()
	sync_clock(key)
	return result[1]

func remove(key:int):
	if bridge:
		bridge.remove(key)
		managed.erase(key)
	super.remove(key)

# Keep the duration and elapsed time visible to pose and wound consumers.
# Only the core increments the timer.
func sync_clock(key:int):
	var value:Vector2 = bridge.clock(key)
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
	if not bridge:
		super.advance(dt)
		return
	bridge.advance(dt)
	for key in managed.keys():
		sync_clock(key)

func refresh(dt:float,due:bool):
	if not bridge:
		super.refresh(dt,due)
		return
	bridge.refresh(dt,due)
	held = not due
	if due:
		shown_color = bridge.tint()
		shown_stun = bridge.stunned()
	if due and managed:
		if not announced:
			print("KTM_TURNS native STATUS")
			announced = true
		for key in managed.keys():
			sync_clock(key)

func mixed_color() -> Color:
	if bridge:
		return bridge.tint()
	return super.mixed_color()
