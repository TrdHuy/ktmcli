extends RefCounted

const Registry = preload("res://game/actors/scene_objects.gd")

const Intervals = preload("res://game/combat_intervals.gd")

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

func support(now:int,session:Dictionary,items:Dictionary,order:Variant=null) -> Dictionary:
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
	mode = fight
	ignored.clear()
	stop()

func stop():
	gather.clear()
	target = -1
	visible = false
	restart_at = 0

func busy() -> bool:
	return target>=0 or restart_at>0

func choose(now:int,hero:Vector2,points:Dictionary,order:Variant=null) -> int:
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
	if restart_at:
		if now>=restart_at:
			stop()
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
		stop()
	if not enabled or not idle:
		return {}
	target = choose(now,hero,points,order)
	if target<0:
		return {}
	deadline = now+2000
	gather.approach = target
	gather.next_click = now
	return gather.tick(now,20016,hero,points,false,terrain)
