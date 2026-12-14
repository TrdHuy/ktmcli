extends RefCounted

const Auto = preload("res://game/automation.gd")
var approach := -1
var check_at := 0
var blocked_until := 0
var labels := []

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

func project(drops:Dictionary,items:Dictionary,icons:Dictionary,origin:Vector2,area:Rect2,focus:Vector2,zoom:float):
	labels = []
	for row in drops.values():
		var point := origin+Vector2(row[3],-row[4])
		if not area.has_point(point):
			continue
		var item:Dictionary = items.get(str(row[5]),{})
		if item:
			labels.append({"id":row[2],"point":focus+(point-focus)*zoom,"title":item.Name,
				"color":Color.from_string(row[8],Color.WHITE),
				"icon":icons.get(item.IconBundleDir+"/"+item.Icon,[])})

func hit(point:Vector2) -> int:
	for i in range(labels.size()-1,-1,-1):
		var data:Dictionary = labels[i]
		if Rect2(data.point-Vector2(34,47),Vector2(68,71)).has_point(point):
			return data.id
	return -1
