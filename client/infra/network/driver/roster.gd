extends RefCounted

static var roles_core := KtmRoles.new()

static func decode(reply:String) -> Array:
	return roles_core.roster(reply)

# The fourth toggle is overwritten for every subsequent record. The animated
# preview still reads the fourth entry of the ordered role list.
static func assigned(rows:Array,index:int) -> Dictionary:
	if index<0 or index>=4:
		return {}
	for i in range(rows.size()-1,-1,-1):
		if rows[i].get("slot",mini(i,3))==index:
			return rows[i]
	return {}

static func selected_id(rows:Array,index:int) -> int:
	if index>=rows.size():
		return 0
	return assigned(rows,index).get("id",0)

static func choices(rows:Array) -> Array:
	var result := []
	for i in mini(rows.size(),4):
		var entry := assigned(rows,i)
		result.append({"name":entry.get("name",""),"level":entry.get("level",0),
			"faction":entry.get("faction",0),"sex":rows[i].sex,"assigned":not entry.is_empty()})
	return result
