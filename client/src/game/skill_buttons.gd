extends RefCounted

const Intervals = preload("res://game/combat_intervals.gd")

const AURA := 5
const TARGET := 6
const FARM := 7
const PK := 8
var fingers := {}
var directional := false
var aura_reset := false
var mode := 0
var next_attack := 0

func reset():
	fingers.clear()
	aura_reset = false
	mode = 0
	next_attack = 0
	directional = false

func press(finger:int,slot:int,skill:int):
	fingers.erase(finger)
	for held in fingers.values():
		if held.slot==slot:
			return
	fingers[finger] = {"slot":slot,"skill":skill,"elapsed":0.0,"hover":false}

func advance(delta:float) -> Array:
	var events := []
	for held in fingers.values():
		if held.hover or held.slot in [AURA,TARGET]:
			continue
		held.elapsed += delta
		if held.slot>=FARM:
			if held.elapsed>=1.0:
				held.hover = true
				events.append({"settings":true})
		elif held.skill>0 and held.elapsed>=0.1:
			# At most one hold per frame. Pointer-up still sends a final click.
			held.elapsed = 0.0
			events.append({"slot":held.slot,"skill":held.skill,"directional":directional})
	return events

func release(finger:int,over:int,cancelled:bool) -> Dictionary:
	var held:Dictionary = fingers.get(finger,{})
	fingers.erase(finger)
	if not held or cancelled or held.hover:
		return {}
	var slot:int = held.slot
	if slot>=TARGET:
		if over!=slot:
			return {}
		if slot==TARGET:
			directional = not directional
			return {}
		mode = 0 if mode==slot else slot
		next_attack = 0
		return {"mode":mode}
	# IPointerUp fires even if the pointer has left the icon.
	if held.skill<=0:
		return {"edit":true}
	return {"slot":slot,"skill":held.skill,"directional":directional}

func due(now:int) -> bool:
	if not mode or now<next_attack:
		return false
	next_attack = now+Intervals.LOOP
	return true

static func choose(ids:Array,fallback:int,session:Dictionary,skills:Dictionary,weapon:Dictionary) -> int:
	const Quick = preload("res://game/quickbar.gd")
	for id in ids+[fallback]:
		var skill:Dictionary = skills.get(str(id),{})
		if skill and Quick.cooldown(session.learned,id,session.now).left<=0 and Quick.validate(skill,weapon,session.faction,session.route).is_empty():
			return id
	return -1
