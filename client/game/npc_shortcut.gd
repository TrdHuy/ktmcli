extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Coordinates = preload("res://game/world/coordinates.gd")

const RANGE := 100.0
const TALK := 50.0
var target := {}
var generation := -1
var scan_at := 0
var approaching := 0
var destination := Vector2.ZERO

static func nearest(units:Array,hero:Vector2,order:Variant=null) -> Dictionary:
	var best := INF
	var found := {}
	var npcs := {}
	for row in units:
		# Gather nodes and zones have an extra field. Monsters share the NPC layout.
		if row.size()!=7 or row[6]:
			continue
		npcs[row[0]] = row
	for row in Registry.matches(Registry.Kind.NPC,Registry.Family.SPRITE,npcs,order):
		var distance := hero.distance_to(Vector2(row[3],row[4]))
		if distance<=RANGE and distance<best:
			best = distance
			found = {"id":row[0],"name":str(row[2])}
	return found

func step(game,now:int,clicked:int,playing:bool,selling:bool=false) -> Dictionary:
	var crowd = game.sprites.crowd
	if not playing or not game.online or game.frozen or generation!=crowd.generation:
		target = {}
		approaching = 0
		scan_at = 0
		generation = crowd.generation
		clicked = 0
		if not playing or not game.online or game.frozen:
			return {}
	# Resolve a tap against the label that was on screen before this scan.
	if clicked!=target.get("id",0):
		clicked = 0
	if now>=scan_at:
		var order:Array = game.display_queue.npcs.ids
		target = nearest(crowd.units,game.hero,order if order else null)
		scan_at = now+1000
	if not clicked and not approaching:
		return {}
	if not game.alive or game.is_flying():
		approaching = 0
		return {}
	if not clicked:
		if not game.pad.intent.is_zero_approx() or (game.motion.path and game.motion.path.back()!=destination):
			approaching = 0
			return {}
		if game.motion.path:
			return {}
		if game.hero.distance_to(destination)>1.0:
			approaching = 0
			return {}
		clicked = approaching
	approaching = 0
	for row in crowd.units:
		if row.size()==7 and not row[6] and row[0]==clicked:
			return interact(game,clicked,Vector2(row[3],row[4]),now,selling)
	target = {}
	return {}

func interact(game,id:int,point:Vector2,now:int,selling:bool) -> Dictionary:
	if selling:
		return {"warning":"Trong trạng thái bán hàng không thể thao tác!"}
	if not game.conditions.steer_allowed():
		return {"warning":"Đang trong trạng thái bị khống chế, không thể thao tác!"}
	if game.striking or not game.ready_to_move(now):
		return {}
	game.interrupt_activity()
	game.ground.mark_target(now)
	game.sprite_index.select_npc(id)
	if game.hero.distance_to(point)<=TALK:
		if not game.conditions.action_allowed():
			return {}
		game.sprites.crowd.watch(id,game.hero,now)
		return {"npc":id}
	var goal := Coordinates.approach(game.hero,point)
	if not game.terrain.walkable(goal):
		goal = point
		if not game.terrain.walkable(goal):
			return {}
	var route:Dictionary = game.walk_to(goal)
	if route.has("path") and game.motion.path:
		destination = game.motion.path.back()
		approaching = id
	return route
