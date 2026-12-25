extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

static var npc_shortcut_core := KtmNpcShortcut.new()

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
	return npc_shortcut_core.nearest(npc_rows(units,order),hero)

func step(game,now:int,clicked:int,playing:bool,selling:bool=false) -> Dictionary:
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
	var decided:Dictionary = npc_shortcut_core.step(state(),scene,game.terrain.ground(),now,clicked)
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
		apply(npc_shortcut_core.walked(state(),id,game.motion.path.back()))
	return route
