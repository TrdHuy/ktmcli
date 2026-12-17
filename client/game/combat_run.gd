extends RefCounted

const Quick = preload("res://game/quickbar.gd")
const Buttons = preload("res://game/skill_buttons.gd")
const Intervals = preload("res://game/combat_intervals.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Aid = preload("res://game/aid.gd")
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

# ktmcore/gameplay: every step runs in ktmcore gameplay/combat_run on the
# state kept here, then the new state is written back. The scene and tests
# may change these fields between steps.
func state() -> Dictionary:
	return {"mode":mode,"training":training,"region":region,"origin":origin,"radius_check":radius_check,
		"return_at":return_at,"pause_until":pause_until,"priority":priority.duplicate(),
		"slots":{false:slots.get(false,[]).duplicate(),true:slots.get(true,[]).duplicate()},
		"fallback":fallback,"chosen":chosen}

enum Slots { KEEP, CLEAR, SET }

func apply(next:Dictionary,slot_mode:=Slots.KEEP):
	mode = next.mode
	training = next.training
	region = next.region
	origin = next.origin
	radius_check = next.radius_check
	return_at = next.return_at
	pause_until = next.pause_until
	priority = next.priority
	fallback = next.fallback
	chosen = next.chosen
	# An empty dictionary means the run has not been configured.
	if slot_mode==Slots.CLEAR:
		slots = {}
	elif slot_mode==Slots.SET:
		slots = next.slots

# Run one core step: native applies its state, compare checks it against
# the GDScript step and keeps the GDScript result.
func routed(label:String,native:Callable,script:Callable,slot_mode:=Slots.KEEP):
	var core = Core.stateless("gameplay",&"KtmCombatRun")
	if not core:
		return script.call()
	var decided:Dictionary = native.call(core,state())
	var next:Dictionary = decided
	var result = null
	if decided.has("state"):
		next = decided.state
		result = decided.duplicate()
		result.erase("state")
	if Core.mode("gameplay")=="native":
		apply(next,slot_mode)
		return result
	var original = script.call()
	var expected := state()
	Core.check("gameplay",label,[result,next],[original,expected])
	return original

static func book_of(book):
	return book.core_book() if book.has_method("core_book") else null

func reset():
	routed("combat reset",func(core,run): return core.reset(run),script_reset,Slots.CLEAR)

func script_reset():
	mode = 0
	region = -1
	return_at = 0
	pause_until = 0
	priority.clear()
	slots.clear()
	fallback = -1
	chosen = -1

func start(fight:int,map_id:int,point:Vector2,now:int):
	routed("combat start",func(core,run): return core.start(run,fight,map_id,point,now),
		script_start.bind(fight,map_id,point,now),Slots.CLEAR)

func script_start(fight:int,map_id:int,point:Vector2,now:int):
	script_reset()
	mode = fight
	training = fight!=Buttons.PK
	region = map_id
	origin = point
	radius_check = now+10000

func configure(train:Array,duel:Array,session:Dictionary,book,weapon:Dictionary):
	var spells = book_of(book)
	if not spells:
		return script_configure(train,duel,session,book,weapon)
	routed("combat configure",func(core,run): return core.configure(run,train,duel,spells,Aid.school(session,weapon),session.get("learned")),
		script_configure.bind(train,duel,session,book,weapon),Slots.SET)

func script_configure(train:Array,duel:Array,session:Dictionary,book,weapon:Dictionary):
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
	var spells = book_of(book)
	if not spells:
		return script_select(pk,main,session,book)
	var config:Dictionary = session.get("auto_config",{})
	var combo:bool = config.get(1,{}).get(19,false) if pk else config.get(3,{}).get(10,false)
	# Selection reads cooldowns and costs only; the school is not checked here.
	var chosen_skill = routed("combat select",func(core,run): return core.select(run,pk,main,spells,
		Aid.school(session,{}),session.get("learned"),session.get("vitals",{}).get("values",[]),session.get("now",0),combo),
		func(): return {"skill":script_select(pk,main,session,book)})
	return chosen_skill.skill

func script_select(pk:bool,main:int,session:Dictionary,book) -> int:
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
	routed("combat used",func(core,run): return core.used(run),script_used)

func script_used():
	if chosen!=-1:
		priority[chosen] += 1
	chosen = -1

func before_attack(now:int,horse:bool,has_target:bool,position:Vector2,config:Dictionary) -> Dictionary:
	var farm:Dictionary = config.get(3,{})
	var radius = farm[2] if farm.get(1,false) else null
	return routed("combat before attack",func(core,run): return core.before_attack(run,now,horse,has_target,position,radius),
		script_before_attack.bind(now,horse,has_target,position,config))

func script_before_attack(now:int,horse:bool,has_target:bool,position:Vector2,config:Dictionary) -> Dictionary:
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
	return routed("combat resume",func(core,run): return core.resume(run,now,fight,map_id,idle),
		script_resume.bind(now,fight,map_id,idle))

func script_resume(now:int,fight:int,map_id:int,idle:bool) -> Dictionary:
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
