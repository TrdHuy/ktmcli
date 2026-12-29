extends RefCounted

const Registry = preload("scene_objects.gd")

const Intervals = preload("combat_intervals.gd")

var check_at := 0
var gather = preload("gathering.gd").new()
var ignored := {}
var target := -1
var deadline := 0
var visible := false
var restart_at := 0
var mode := 0
# Đã báo hết rượu. Unity báo lại mỗi 5 giây suốt lúc đứng gần lửa trại; ở đây báo một lần mỗi lượt bật tự đánh (#402).
var dry := false
# ktmcore/scene: invites, wine, wood choice and the camp steps come from
# ktmcore state/camp. Gathering clicks and notices stay here.
var mirror := KtmCamp.new()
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
		dry = false
		result.notice = "Tự dùng rượu - "+items[str(row[2])].Name
	elif decided.missing and not dry:
		dry = true
		result.notice = "Không tìm thấy rượu!"
	return result

func reset(fight:int):
	mirror.reset(fight)
	mode = fight
	ignored.clear()
	stop()

func stop():
	mirror.stop()
	clear_view()

func clear_view():
	gather.clear()
	target = -1
	visible = false
	restart_at = 0

func busy() -> bool:
	return mirror.busy()

func choose(now:int,hero:Vector2,points:Dictionary,order:Variant=null) -> int:
	return mirror.choose(now,hero,point_rows(points,order))

func tick(now:int,enabled:bool,idle:bool,progress:bool,hero:Vector2,points:Dictionary,terrain,order:Variant=null) -> Dictionary:
	var before:int = mirror.target()
	var step:int = mirror.tick(now,enabled,idle,progress,hero,point_rows(points,order),gather.approach>=0)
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
