extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Intervals = preload("res://game/combat_intervals.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

var invite_at := 0
var wine_at := 0
var warn_at := 0
var check_at := 0
var gather = preload("res://game/gathering.gd").new()
var ignored := {}
var target := -1
var deadline := 0
var visible := false
var restart_at := 0
var mode := 0
# ktmcore/scene: invites, wine, wood choice and the camp steps come from
# ktmcore state/camp. Gathering clicks and notices stay here.
var mirror := Core.create("scene",&"KtmCamp")
var tokens := {}
var serial := 0

# [id, lifetime token, resource, x, y] in scene order. A point replaced
# under the same id gets a new token.
func point_rows(points:Dictionary,order:Variant) -> Array:
	var rows := []
	var fresh := {}
	for id in Registry.matches(Registry.Kind.GATHER,Registry.Family.SPRITE,points,order,true):
		var row:Dictionary = points[id]
		var held = tokens.get(id)
		if held==null or not is_same(held[0],row):
			serial += 1
			held = [row,serial]
		fresh[id] = held
		rows.append([id,held[1],row[2],row[4],row[5]])
	tokens = fresh
	return rows

func support(now:int,session:Dictionary,items:Dictionary,order:Variant=null) -> Dictionary:
	if not mirror:
		return script_support(now,session,items,order)
	var config:Dictionary = session.auto_config
	var nearby := []
	var people:Dictionary = session.get("nearby",{})
	for id in Registry.matches(Registry.Kind.PLAYER,Registry.Family.SPRITE,people,order,true):
		nearby.append([id,people[id][34]])
	# The script reads group, effect, goods and zone keys only when an option
	# needs them; a session may leave them out.
	var effects = session.get("effects")
	var goods = null
	if session.get("goods") is Array:
		goods = []
		# The core names a supply by its index, so a repeated id is unambiguous.
		for row in session.goods:
			var item:Dictionary = items.get(str(row[2]),{})
			goods.append([goods.size(),row[9],int(item.get("DetailType",-1)),int(item.get("ParticularType",-1))])
	var context := {"invite":bool(config[1][14]),"wine":bool(config[3][8]),"group":session.get("group_id",-1),
		"group_size":session.get("group_size",0),
		"buffed":effects is Array and effects.any(func(effect): return effect[1]==378),
		"zone":session.get("zones",{}).values().any(func(area): return area[4]==20022),"nearby":nearby,"goods":goods}
	var decided:Dictionary = mirror.support(now,context)
	var result := {"invite":decided.invites}
	if decided.wine>=0:
		var row:Dictionary = session.goods[decided.wine]
		result.wine = row[1]
		result.notice = "Tự dùng rượu - "+items[str(row[2])].Name
	elif decided.missing:
		result.notice = "Không tìm thấy rượu!"
	if Core.mode("scene")=="native":
		return result
	var original := script_support(now,session,items,order)
	Core.check("scene","camp support",result,original)
	return original

func script_support(now:int,session:Dictionary,items:Dictionary,order:Variant=null) -> Dictionary:
	var result := {"invite":[]}
	var config:Dictionary = session.auto_config
	if config[1][14] and now>=invite_at:
		invite_at = now+Intervals.INVITE
		if session.group_id!=-1 and session.group_size<6:
			for id in Registry.matches(Registry.Kind.PLAYER,Registry.Family.SPRITE,session.nearby,order,true):
				if session.nearby[id][34]==-1:
					result.invite.append(id)
	if not config[3][8] or now<wine_at:
		return result
	wine_at = now+Intervals.WINE
	if session.effects is Array and session.effects.any(func(effect): return effect[1]==378):
		return result
	if not session.goods is Array or not session.zones.values().any(func(area): return area[4]==20022):
		return result
	for row in session.goods:
		var item:Dictionary = items.get(str(row[2]),{})
		if row[9]>0 and item.get("DetailType")==1 and item.ParticularType>=48 and item.ParticularType<=52:
			result.wine = row[1]
			result.notice = "Tự dùng rượu - "+item.Name
	if not result.has("wine") and now>=warn_at:
		result.notice = "Không tìm thấy rượu!"
		warn_at = now+Intervals.MISSING
	return result

func reset(fight:int):
	if mirror:
		mirror.reset(fight)
	mode = fight
	ignored.clear()
	stop()

func stop():
	if mirror:
		mirror.stop()
	script_stop()

func script_stop():
	gather.clear()
	target = -1
	visible = false
	restart_at = 0

func busy() -> bool:
	if mirror and Core.mode("scene")=="native":
		return mirror.busy()
	return target>=0 or restart_at>0

func choose(now:int,hero:Vector2,points:Dictionary,order:Variant=null) -> int:
	if not mirror:
		return script_choose(now,hero,points,order)
	var decided:int = mirror.choose(now,hero,point_rows(points,order))
	if Core.mode("scene")=="native":
		return decided
	var original := script_choose(now,hero,points,order)
	Core.check("scene","camp choose",decided,original)
	return original

func script_choose(now:int,hero:Vector2,points:Dictionary,order:Variant=null) -> int:
	if now<check_at:
		return -1
	check_at = now+Intervals.CAMP
	# Unity returns before clearing when elapsed >= 10 seconds. Its initial
	# timestamp is zero against wall time, so exclusions last the entire run.
	# A newly spawned object can reuse an old numeric point ID.
	for id in ignored.keys():
		if not is_same(ignored[id],points.get(id)):
			ignored.erase(id)
	var selected := -1
	var best := INF
	for id in Registry.matches(Registry.Kind.GATHER,Registry.Family.SPRITE,points,order,true):
		var row:Dictionary = points[id]
		if row[2]!=20016 or ignored.has(id):
			continue
		var distance := hero.distance_to(Vector2(row[4],row[5]))
		if distance<best:
			selected = id
			best = distance
	if selected>=0:
		ignored[selected] = points[selected]
	return selected

func tick(now:int,enabled:bool,idle:bool,progress:bool,hero:Vector2,points:Dictionary,terrain,order:Variant=null) -> Dictionary:
	if not mirror:
		return script_tick(now,enabled,idle,progress,hero,points,terrain,order)
	var before:int = mirror.target()
	var step:int = mirror.tick(now,enabled,idle,progress,hero,point_rows(points,order),gather.approach>=0)
	if Core.mode("scene")!="native":
		var original := script_tick(now,enabled,idle,progress,hero,points,terrain,order)
		Core.check("scene","camp tick",[mirror.target(),mirror.busy(),mirror.showing()],
			[target,target>=0 or restart_at>0,visible])
		return original
	target = mirror.target()
	visible = mirror.showing()
	if step==3 or (before>=0 and target!=before):
		gather.clear()
	match step:
		1:
			gather.approach = target
			gather.next_click = now
			return gather.tick(now,20016,hero,points,false,terrain)
		2:
			return gather.tick(now,20016,hero,points,false,terrain)
		3:
			return {"restart":true}
	return {}

func script_tick(now:int,enabled:bool,idle:bool,progress:bool,hero:Vector2,points:Dictionary,terrain,order:Variant=null) -> Dictionary:
	if restart_at:
		if now>=restart_at:
			script_stop()
			return {"restart":true}
		return {}
	if target>=0:
		if progress:
			visible = true
		if visible:
			if not progress or not points.has(target):
				restart_at = now+1000
			return {}
		if gather.approach>=0 and points.has(target):
			if not idle:
				return {}
			return gather.tick(now,20016,hero,points,false,terrain)
		if now<deadline:
			return {}
		script_stop()
	if not enabled or not idle:
		return {}
	target = script_choose(now,hero,points,order)
	if target<0:
		return {}
	deadline = now+2000
	gather.approach = target
	gather.next_click = now
	return gather.tick(now,20016,hero,points,false,terrain)
