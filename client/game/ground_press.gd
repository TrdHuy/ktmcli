extends RefCounted

const WAIT_MS := 100
var playback := {"age":0.0}
var touches := {}
var pending := []
var last := -WAIT_MS
var target_until := -1

func reset():
	touches.clear()
	pending.clear()
	last = -WAIT_MS
	target_until = -1

# Ground callbacks and the target flag both last 100 ms. Every queued
# press predating this flag would still see it when its callback runs.
# A second selection during the same window does not extend the timer.
func mark_target(now:int):
	if now<target_until:
		return
	target_until = now+WAIT_MS
	pending.clear()

# Record even the presses consumed by a Control. A second finger on the map
# must not take over a joystick or button press from the first finger.
func observe(event:InputEventScreenTouch):
	if event.pressed and not event.canceled:
		touches[event.index] = true
	else:
		touches.erase(event.index)
		if event.canceled:
			pending = pending.filter(func(job): return job.index!=event.index)

func schedule(event:InputEventScreenTouch,now:int) -> bool:
	if touches.size()!=1 or not touches.has(event.index) or not event.position.is_finite():
		return false
	pending.append({"index":event.index,"screen":event.position,"due":now+WAIT_MS})
	return true

func take(now:int) -> Vector2:
	if not pending or pending.front().due>now:
		return Vector2.INF
	var point:Vector2 = pending.pop_front().screen
	if now-last<WAIT_MS:
		return Vector2.INF
	return point

func marker(point:Vector2,clip:Dictionary,dt:float,zones:PackedByteArray,side:int) -> Dictionary:
	if not clip or not clip.frames:
		return {}
	# The scene owns one persistent ring, including when no path is visible.
	var index := preload("res://game/actors/effect_state.gd").sample(playback,clip.frames.size(),true,dt)
	if not point.is_finite():
		return {}
	var cell := Vector2i(point/20)
	var alpha := 1.0
	if zones.size()==side*side and Rect2i(0,0,side,side).has_point(cell) and zones[cell.x*side+cell.y]&1:
		alpha = 0.5
	var result := preload("res://game/actors/effect_state.gd").frame({"alpha":alpha},point,clip,index,true)
	result.scale = 0.5
	return result
