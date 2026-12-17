extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Coordinates = preload("res://game/world/coordinates.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

const RANGE := 100.0
const TALK := 50.0
var target := {}
var generation := -1
var scan_at := 0
var approaching := 0
var destination := Vector2.ZERO

# ktmcore/gameplay: the shortcut's decisions run in ktmcore
# gameplay/interactions on the state kept here. The scene effects (stop the
# activity, mark, select, face, walk) stay here and follow the decision.
func state() -> Dictionary:
	return {"target":target.duplicate(),"generation":generation,"scan_at":scan_at,"approaching":approaching,
		"destination":destination}

func apply(next:Dictionary):
	target = next.target
	generation = next.generation
	scan_at = next.scan_at
	approaching = next.approaching
	destination = next.destination

# NPC rows as [id, code, point, name] in display order.
static func npc_rows(units:Array,order:Variant=null) -> Array:
	var npcs := {}
	for row in units:
		if row.size()==7 and not row[6]:
			npcs[row[0]] = row
	return Registry.matches(Registry.Kind.NPC,Registry.Family.SPRITE,npcs,order).map(func(row):
		return [row[0],row[1],Vector2(row[3],row[4]),str(row[2])])

static func nearest(units:Array,hero:Vector2,order:Variant=null) -> Dictionary:
	return Core.route("gameplay",&"KtmNpcShortcut","npc nearest",func(core): return core.nearest(npc_rows(units,order),hero),
		script_nearest.bind(units,hero,order))

static func script_nearest(units:Array,hero:Vector2,order:Variant=null) -> Dictionary:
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
	var core = Core.stateless("gameplay",&"KtmNpcShortcut")
	if not core:
		return script_step(game,now,clicked,playing,selling)
	var crowd = game.sprites.crowd
	var order:Array = game.display_queue.npcs.ids
	var path:Array = game.motion.path
	# A click reaches any NPC; the label scan sees the displayed ones only.
	var units := []
	for row in crowd.units:
		if row.size()==7 and not row[6]:
			units.append([row[0],row[1],Vector2(row[3],row[4]),str(row[2])])
	var scene := {"units":units,"labels":npc_rows(crowd.units,order if order else null),"generation":crowd.generation,"hero":game.hero,
		"intent":game.pad.intent,"playing":playing,"online":game.online,"frozen":game.frozen,"selling":selling,
		"alive":game.alive,"flying":game.is_flying(),"steer_allowed":game.conditions.steer_allowed(),
		"striking":game.striking,"ready_to_move":game.ready_to_move(now),"action_allowed":game.conditions.action_allowed(),
		"path_end":path.back() if path else null}
	var decided:Dictionary = core.step(state(),scene,game.terrain.walkable,now,clicked)
	if Core.mode("gameplay")!="native":
		# The script step performs the scene effects once; compare its outcome.
		var original := script_step(game,now,clicked,playing,selling)
		var outcome = outcome_of(original)
		var expected = outcome_of(decided)
		var kept := state()
		var mine:Dictionary = decided.state
		if outcome=="other":
			mine.approaching = kept.approaching
			mine.destination = kept.destination
		Core.check("gameplay","npc shortcut",[expected,mine],[outcome,kept])
		return original
	apply(decided.state)
	if decided.has("warning"):
		return {"warning":decided.warning}
	if not decided.has("selected"):
		return {}
	var id:int = decided.selected
	game.interrupt_activity()
	game.ground.mark_target(now)
	game.sprite_index.select_npc(id)
	if decided.has("npc"):
		crowd.watch(id,game.hero,now)
		return {"npc":id}
	if not decided.has("walk"):
		return {}
	var route:Dictionary = game.walk_to(decided.walk)
	if route.has("path") and game.motion.path:
		apply(core.walked(state(),id,game.motion.path.back()))
	return route

# A walk's own result, a path or the router's warning, counts as other.
const GUARDS := ["Trong trạng thái bán hàng không thể thao tác!","Đang trong trạng thái bị khống chế, không thể thao tác!"]
static func outcome_of(result:Dictionary) -> String:
	if result.has("npc"):
		return "npc"
	var warning = result.get("warning")
	return warning if warning in GUARDS else "other"

func script_step(game,now:int,clicked:int,playing:bool,selling:bool=false) -> Dictionary:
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
		target = script_nearest(crowd.units,game.hero,order if order else null)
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
