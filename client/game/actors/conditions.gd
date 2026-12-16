extends RefCounted

const HURT := 2
const STUN := 6
const ROOT := 9
const CONFUSION := 13
const SHOVE := 14
const PULL := 15
const DISABLED := [HURT,STUN,10,12,SHOVE,PULL,18]
const COLORS := {4:Color("52bfff"),5:Color("ffa229"),11:Color("52bfff"),21:Color("149900")}
var opacity = preload("res://game/actors/opacity.gd").new()
# Wound uses the full duration, even after the first update. Track elapsed
# time separately and round each addition to the same precision as the actor.
var active := {}
var elapsed := PackedFloat32Array()
# The reference walks dictionary slots when mixing colors. A replacement
# reuses the most recently freed slot, even if it held a colorless state.
var slots:Array[int] = []
var free_slots:Array[int] = []

func remove(key:int):
	if active.erase(key):
		var index := slots.find(key)
		if index>=0:
			slots[index] = -1
			free_slots.append(index)

func move_allowed() -> bool:
	return not active.has(ROOT) and not DISABLED.any(func(key): return active.has(key))

func action_allowed() -> bool:
	return not active.has(CONFUSION) and not DISABLED.any(func(key): return active.has(key))

func steer_allowed() -> bool:
	return move_allowed() and not active.has(CONFUSION)

# A status packet changes movement permissions immediately. Color and
# animation pause change only when this sprite is selected for refresh.
var held := false
var shown_color := Color.WHITE
var shown_stun := false

func refresh(dt:float,due:bool):
	held = not due
	if due:
		advance(dt)
		shown_color = mixed_color()
		shown_stun = active.has(STUN)

func stunned() -> bool:
	return shown_stun if held else active.has(STUN)

func tint() -> Color:
	return opacity.tint(shown_color if held else mixed_color())

func mixed_color() -> Color:
	var color := Color.WHITE
	for key in slots:
		if COLORS.has(key):
			color = COLORS[key]
	return color

func change(row:Dictionary,point:Vector2,motion) -> Dictionary:
	var key:int = row[2]
	if key<0 or key>=26:
		return {}
	if row[4]==0:
		remove(key)
	elif row[4]==1 and is_finite(row[3]):
		# A refresh replaces the old duration. A zero lifetime is already
		# inactive, even when an older entry still had time remaining.
		if row[3]<=0:
			remove(key)
			return {}
		if not active.has(key):
			if free_slots:
				slots[free_slots.pop_back()] = key
			else:
				slots.append(key)
		if elapsed.size()<=key:
			elapsed.resize(key+1)
		elapsed[key] = 0.0
		active[key] = Vector2(row[3],0).x
		if not move_allowed():
			motion.cancel()
		if key in [PULL,SHOVE]:
			var target := Vector2(row[5],row[6])
			if target!=point:
				# A forced blink replaces the current flight and plays Wound.
				return {"flight":true,"blink":true,"dragged":true,"point":target,"duration":row[3]}
	return {}

func advance(dt:float):
	if not active:
		return
	var tick := Vector2(dt,0).x
	for key in slots:
		if key<0:
			continue
		elapsed[key] += tick
		if elapsed[key]>=active[key]:
			remove(key)
