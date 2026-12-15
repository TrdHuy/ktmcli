extends RefCounted

const Quick = preload("res://game/quickbar.gd")
const Buttons = preload("res://game/skill_buttons.gd")
const Intervals = preload("res://game/combat_intervals.gd")
const HOME_NOTICE := "Quay về vị trí bãi vì chạy quá xa bán kinh đánh quái"

# A positive mode is a button, a negative one owns a specific quest.
var mode := 0
# Manual casts use the most recent auto-fight mode even after it stops.
var training := false
var region := -1
var origin := Vector2.ZERO
var radius_check := 0
var return_at := 0
var pause_until := 0
var priority := {}
var slots := {}
var fallback := -1
var chosen := -1

func reset():
	mode = 0
	region = -1
	return_at = 0
	pause_until = 0
	priority.clear()
	slots.clear()
	fallback = -1
	chosen = -1

func start(fight:int,map_id:int,point:Vector2,now:int):
	reset()
	mode = fight
	training = fight!=Buttons.PK
	region = map_id
	origin = point
	radius_check = now+10000

func configure(train:Array,duel:Array,session:Dictionary,book,weapon:Dictionary):
	for pk in [false,true]:
		slots[pk] = []
		for id in (duel if pk else train):
			var skill:Dictionary = book.skill(id)
			if not skill or not Quick.validate(skill,weapon,session.faction,session.route).is_empty():
				continue
			if session.learned is Array:
				for row in session.learned:
					if row[2]==id and row[3]>0:
						slots[pk].append(id)
						priority[id] = 0
						break

func select(pk:bool,main:int,session:Dictionary,book) -> int:
	var config:Dictionary = session.get("auto_config",{})
	var combo:bool = config.get(1,{}).get(19,false) if pk else config.get(3,{}).get(10,false)
	chosen = -1
	for id in slots[pk]:
		if chosen!=-1 and priority[id]>=priority[chosen]:
			continue
		if Quick.cooldown(session.learned,id,session.now).left>0:
			continue
		var learned = null
		if session.learned is Array:
			for row in session.learned:
				if row[2]==id:
					learned = row
					break
		if not learned or learned[3]<=0:
			continue
		var stats:Dictionary = book.properties(id,Quick.level(learned))
		if not Quick.resources(book.skill(id),stats,session.vitals.values).is_empty():
			continue
		chosen = id
		if not combo:
			break
	# In the source the main skill variable lives outside the combat loop.
	# Once selected it takes precedence until the next run, even after cooldown.
	if chosen==-1 and book.skill(main):
		fallback = main
	return fallback if fallback!=-1 else chosen

func used():
	if chosen!=-1:
		priority[chosen] += 1
	chosen = -1

func before_attack(now:int,horse:bool,has_target:bool,position:Vector2,config:Dictionary) -> Dictionary:
	if now<pause_until:
		return {"wait":true}
	if horse:
		pause_until = now+500
		return {"dismount":true}
	if mode!=Buttons.PK and not has_target and now>radius_check:
		radius_check = now+10000
		var farm:Dictionary = config.get(3,{})
		if farm.get(1,false) and origin.distance_to(position)>=farm[2]:
			return_at = now+Intervals.LOOP
			return {"wait":true}
	return {}

func resume(now:int,fight:int,map_id:int,idle:bool) -> Dictionary:
	if not return_at:
		return {}
	if not idle or mode!=fight or map_id!=region:
		return_at = 0
		return {}
	if now<return_at:
		return {"wait":true}
	return_at = 0
	pause_until = now+Intervals.LOOP
	return {"centre":Vector2(Vector2i(origin)),"notice":HOME_NOTICE}
