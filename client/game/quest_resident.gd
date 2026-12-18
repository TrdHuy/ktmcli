extends RefCounted

static var quest_resident_core := KtmQuestResident.new()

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
# The core returns the next state, alone or beside a result.
func applied(decided:Dictionary):
	var next:Dictionary = decided.get("state",decided)
	apply(next)
	if not decided.has("state"):
		return null
	var result := decided.duplicate()
	result.erase("state")
	return result

# NPC rows as [id, code, point, name]; nodes and zones have extra fields.
static func resident_rows(units:Array) -> Array:
	var rows := []
	for row in units:
		if row.size()==7 and not row[6]:
			rows.append([row[0],row[1],Vector2(row[3],row[4]),str(row[2])])
	return rows

func reset():
	applied(quest_resident_core.reset(state()))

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
	return quest_resident_core.interrupted(state(),path.back() if path else null,current)

func lookup(units:Array,code:int,hero:Vector2,current:int,pickup:bool,now:int) -> Dictionary:
	return applied(quest_resident_core.lookup(state(),resident_rows(units),code,hero,current,pickup,now))

func resume(id:int,current:int,goal:Vector2):
	applied(quest_resident_core.resume(state(),id,current,goal))
