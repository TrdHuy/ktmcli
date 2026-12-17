extends RefCounted

const Core = preload("res://infra/network/driver/core_roles.gd")

static func decode(reply:String) -> Array:
	var native := Core.shared()
	if not native:
		return script_decode(reply)
	var actual = native.roster(reply)
	if Core.mode=="native":
		return actual
	var expected = script_decode(reply)
	Core.check("decode",actual,expected)
	return expected

static func script_decode(reply:String) -> Array:
	var rows := []
	var status := reply.get_slice(":",0)
	if not status.is_valid_int() or status.to_int()<=0:
		return rows
	var entries := reply.get_slice(":",1).split("|")
	for position in entries.size():
		var entry := entries[position]
		var fields := entry.split("$")
		if fields.size()!=7:
			continue
		for i in [0,1,2,4,5]:
			if not fits_integer(fields[i],i==5):
				return []
		var gear := [0,0,0,0,0]
		var parts := fields[6].split("_")
		if parts.size()==5:
			for i in 5:
				if not fits_integer(parts[i]):
					return []
				gear[i] = parts[i].to_int()
		rows.append({"slot":mini(position,3),"id":fields[0].to_int(),"sex":fields[1].to_int(),
			"faction":fields[2].to_int(),"name":fields[3],"level":fields[4].to_int(),
			"deletion":fields[5].to_int(),"gear":gear})
	return rows

static func fits_integer(value:String,wide:=false) -> bool:
	var token := value.strip_edges()
	if not token.is_valid_int():
		return false
	var negative := token.begins_with("-")
	var digits := token.trim_prefix("-").trim_prefix("+").lstrip("0")
	var limit := "2147483648" if negative else "2147483647"
	if wide:
		limit = "9223372036854775808" if negative else "9223372036854775807"
	return digits.length()<limit.length() or (digits.length()==limit.length() and digits<=limit)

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
