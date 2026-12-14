extends RefCounted

var timer := 0.0
var warned := {}

func poll(dt:float,hero:Vector2,level:int,portals:Array,maps:Dictionary) -> Dictionary:
	timer += dt
	if timer<2.0:
		return {}
	timer = 0.0
	for gate in portals:
		var key := int(gate[5])
		if Vector2(Vector2i(hero)).distance_to(Vector2(gate[2],gate[3]))>gate[8]:
			warned.erase(key)
			continue
		var minimum := int(maps.get(str(int(gate[4])),{}).get("Level",0))
		if level<minimum:
			if not warned.has(key):
				warned[key] = true
				return {"warning":"Bản đồ này yêu cầu nhân vật đạt cấp %d trở lên."%minimum}
			continue
		return {"key":key,"map":int(gate[4]),"x":int(gate[6]),"y":int(gate[7])}
	return {}
