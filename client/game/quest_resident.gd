extends RefCounted

const Coordinates = preload("res://game/world/coordinates.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

const POLL_MS := 100
const TIMEOUT_MS := 3000
const TALK := 50.0

var deadline := -1
var poll_at := 0
var selected := -1
var generation := -1
var destination := Vector2.ZERO

# ktmcore/gameplay: quest NPC lookups run in ktmcore gameplay/interactions on
# the state kept here; each step loads it and writes the new values back.
func state() -> Dictionary:
	return {"deadline":deadline,"poll_at":poll_at,"selected":selected,"generation":generation,"destination":destination}

func apply(next:Dictionary):
	deadline = next.deadline
	poll_at = next.poll_at
	selected = next.selected
	generation = next.generation
	destination = next.destination

# NPC rows as [id, code, point, name]; nodes and zones have extra fields.
static func resident_rows(units:Array) -> Array:
	var rows := []
	for row in units:
		if row.size()==7 and not row[6]:
			rows.append([row[0],row[1],Vector2(row[3],row[4]),str(row[2])])
	return rows

func routed(label:String,native:Callable,script:Callable):
	var core = Core.stateless("gameplay",&"KtmQuestResident")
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
		apply(next)
		return result
	var original = script.call()
	Core.check("gameplay",label,[result,next],[original,state()])
	return original

func reset():
	routed("resident reset",func(core,npc): return core.reset(npc),script_reset)

func script_reset():
	deadline = -1
	poll_at = 0
	selected = -1
	generation = -1

static func nearest(units:Array,code:int,hero:Vector2,only:int=-1) -> Array:
	var found := []
	var best := INF
	for row in units:
		# NPCs share the seven-field layout with monsters. Nodes and zones have extra fields.
		if row.size()!=7 or row[6] or row[1]!=code or (only!=-1 and row[0]!=only):
			continue
		var distance := hero.distance_squared_to(Vector2(row[3],row[4]))
		if distance<best:
			found = row
			best = distance
	return found

func interrupted(path:Array,current:int) -> bool:
	return Core.route("gameplay",&"KtmQuestResident","resident interrupted",func(core):
		return core.interrupted(state(),path.back() if path else null,current),script_interrupted.bind(path,current))

func script_interrupted(path:Array,current:int) -> bool:
	if generation!=-1 and generation!=current:
		return true
	if path.is_empty():
		return false
	return deadline>=0 or (selected!=-1 and path.back()!=destination)

func lookup(units:Array,code:int,hero:Vector2,current:int,pickup:bool,now:int) -> Dictionary:
	return routed("resident lookup",func(core,npc): return core.lookup(npc,resident_rows(units),code,hero,current,pickup,now),
		script_lookup.bind(units,code,hero,current,pickup,now))

func script_lookup(units:Array,code:int,hero:Vector2,current:int,pickup:bool,now:int) -> Dictionary:
	# After walking, resume the original NPC click, never a nearer namesake.
	if selected!=-1 and hero.distance_to(destination)>1.0:
		script_reset()
		return {}
	if now<poll_at:
		return {"wait":true}
	var row := nearest(units,code,hero,selected)
	if row.is_empty():
		if selected!=-1:
			script_reset()
			return {}
		if pickup:
			if deadline<0:
				deadline = now+TIMEOUT_MS
				generation = current
			if now<deadline:
				poll_at = now+POLL_MS
				return {"wait":true}
		script_reset()
		return {"warning":"Không tìm thấy NPC tương ứng!"}
	script_reset()
	var point := Vector2(row[3],row[4])
	if hero.distance_to(point)<=TALK:
		return {"npc":row[0]}
	return {"approach":row[0],"goal":Coordinates.approach(hero,point),"fallback":point}

func resume(id:int,current:int,goal:Vector2):
	routed("resident resume",func(core,npc): return core.resume(npc,id,current,goal),script_resume.bind(id,current,goal))

func script_resume(id:int,current:int,goal:Vector2):
	selected = id
	generation = current
	destination = goal
