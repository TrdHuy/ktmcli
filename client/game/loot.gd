extends RefCounted

const Auto = preload("res://game/automation.gd")
var approach := -1
var check_at := 0
var blocked_until := 0
var labels := []
var selling := false
var headers := {}
var touches := {}
const HEADER_DELAY := 100
const OFFSET := Vector2(0,40)

static func accepts(row:Dictionary,item:Dictionary,options:Dictionary) -> bool:
	if Auto.crystal_level(row[5])>0:
		return options[3] and Auto.crystal_allowed(row[5],options[4])
	if item.IsEquip:
		return options[5] and row[10]>options[6]
	return options[10]

func nearest(now:int,hero:Vector2,drops:Dictionary,items:Dictionary,goods,options:Dictionary) -> int:
	if not options[1] or now<check_at:
		return -1
	check_at = now+500
	if goods is Array and goods.filter(func(g): return g[3]<0).size()>=100:
		return -1
	var selected := -1
	var best := INF
	for row in drops.values():
		var item:Dictionary = items.get(str(row[5]),{})
		var distance := hero.distance_to(Vector2(row[3],row[4]))
		if distance<=options[2] and distance<best and item and accepts(row,item,options):
			selected = row[2]
			best = distance
	return selected

func order(row:Dictionary,hero:Vector2,terrain) -> Dictionary:
	approach = -1
	if not row:
		return {}
	var target := Vector2(row[3],row[4])
	if hero.distance_to(target)<=50:
		return {"take":row[2],"goods":row[5]}
	var goal := Vector2(Vector2i(target.move_toward(hero,45)))
	if not terrain.walkable(goal):
		goal = target
	if not terrain.walkable(goal):
		return {"warning":"Vị trí này không đến được!"}
	approach = row[2]
	return {"walk":goal}

func project(drops:Dictionary,items:Dictionary,icons:Dictionary,origin:Vector2,area:Rect2,focus:Vector2,zoom:float,rating=null,now:int=Time.get_ticks_msec()):
	labels = []
	if drops.is_empty():
		headers.clear()
		touches.clear()
		return
	# The server can reuse a drop ID. A new record starts a new label and gesture.
	for id in headers.keys():
		if not drops.has(id) or not is_same(headers[id].row,drops[id]):
			headers.erase(id)
	for row in drops.values():
		var point := origin+Vector2(row[3],-row[4])
		if not area.has_point(point):
			continue
		var id:int = row[2]
		if not headers.has(id):
			var item:Dictionary = items.get(str(row[5]),{})
			if item.is_empty():
				continue
			headers[id] = {"row":row,"ready":now+HEADER_DELAY,
				"title":rating.label(item,row.get(11,0)) if rating!=null else item.Name,
				"color":Color.from_string(row[8] if row.get(8) is String else "",Color.WHITE),
				"icon":icons.get(item.IconBundleDir+"/"+item.Icon,[])}
		var entry:Dictionary = headers[id]
		var screen := focus+(point-focus)*zoom
		labels.append({"id":id,"point":screen,"header":screen-OFFSET*zoom,
			"title":entry.title if now>=entry.ready else "","color":entry.color,"icon":entry.icon})

func press(event:InputEventScreenTouch) -> bool:
	touches.erase(event.index)
	var id := hit(event.position)
	if event.canceled or id<0:
		return false
	touches[event.index] = {"id":id,"row":headers[id].row}
	return true

func release(event:InputEventScreenTouch) -> bool:
	var touch:Dictionary = touches.get(event.index,{})
	touches.erase(event.index)
	if touch.is_empty() or event.canceled or hit(event.position)!=touch.id:
		return false
	return headers.has(touch.id) and is_same(headers[touch.id].row,touch.row)

func hit(point:Vector2) -> int:
	for i in range(labels.size()-1,-1,-1):
		var data:Dictionary = labels[i]
		if Rect2(data.point-Vector2(34,47),Vector2(68,71)).has_point(point):
			return data.id
	return -1
