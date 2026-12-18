extends RefCounted

var timer := 0.0
var warned := {}

const TYPES := {"city":0,"village":1,"faction":2,"fight":3}

var core:RefCounted

func _init():
	core = KtmGates.new()

static func describe(row:Array,maps:Dictionary) -> Dictionary:
	var id := int(row[4])
	var target:Dictionary = maps.get(str(id),{})
	if target.is_empty():
		return {}
	return {"id":int(row[5]),"resource":"passerby164","name":row[1],"position":Vector2(row[2],row[3]),
		"radius":float(row[8]),"destination":id,"exit":Vector2i(row[6],row[7]),
		"type":TYPES.get(target.get("MapType",""),0),"level":int(target.get("Level",0))}

func poll(dt:float,hero:Vector2,level:int,portals:Array,maps:Dictionary) -> Dictionary:
	timer += dt
	if timer<2.0:
		return {}
	timer = 0.0
	var result:Dictionary = core.sample(hero,level,portals,maps)
	if result.has("map"):
		print("KTM_GATES native map=",result.map)
	return result

func sample(hero:Vector2,level:int,portals:Array,maps:Dictionary) -> Dictionary:
	for row in portals:
		var gate := describe(row,maps)
		if gate.is_empty():
			continue
		var key:int = gate.id
		# The server silently ignores requests at or outside the boundary.
		var distance := Vector2(Vector2i(hero)).distance_to(gate.position)
		if distance>=gate.radius:
			warned.erase(key)
			continue
		var minimum:int = gate.level
		if level<minimum:
			if not warned.has(key):
				warned[key] = true
				return {"warning":"Bản đồ này yêu cầu nhân vật đạt cấp %d trở lên."%minimum}
			continue
		return {"key":key,"map":gate.destination,"x":gate.exit.x,"y":gate.exit.y,
			"distance":distance,"radius":gate.radius}
	return {}
