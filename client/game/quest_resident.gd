extends RefCounted

const Coordinates = preload("res://game/world/coordinates.gd")

const POLL_MS := 100
const TIMEOUT_MS := 3000
const TALK := 50.0

var deadline := -1
var poll_at := 0
var selected := -1
var generation := -1
var destination := Vector2.ZERO

func reset():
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
	if generation!=-1 and generation!=current:
		return true
	if path.is_empty():
		return false
	return deadline>=0 or (selected!=-1 and path.back()!=destination)

func lookup(units:Array,code:int,hero:Vector2,current:int,pickup:bool,now:int) -> Dictionary:
	# After walking, resume the original NPC click, never a nearer namesake.
	if selected!=-1 and hero.distance_to(destination)>1.0:
		reset()
		return {}
	if now<poll_at:
		return {"wait":true}
	var row := nearest(units,code,hero,selected)
	if row.is_empty():
		if selected!=-1:
			reset()
			return {}
		if pickup:
			if deadline<0:
				deadline = now+TIMEOUT_MS
				generation = current
			if now<deadline:
				poll_at = now+POLL_MS
				return {"wait":true}
		reset()
		return {"warning":"Không tìm thấy NPC tương ứng!"}
	reset()
	var point := Vector2(row[3],row[4])
	if hero.distance_to(point)<=TALK:
		return {"npc":row[0]}
	return {"approach":row[0],"goal":Coordinates.approach(hero,point),"fallback":point}

func resume(id:int,current:int,goal:Vector2):
	selected = id
	generation = current
	destination = goal
