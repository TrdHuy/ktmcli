extends RefCounted

static func current(expected:Dictionary,role:Dictionary) -> Dictionary:
	if not role.get(27) is Array:
		return {}
	for row in role[27]:
		if row[1]!=expected.db:
			continue
		if row[7]!=0 or row[3]>=0 or row[9]<=0 or row[2]!=expected.id or row[11]!=expected.index:
			return {}
		if row[9]!=expected.count or row[10]!=expected.binding:
			return {}
		return row
	return {}

static func request(data:Dictionary,role:Dictionary,role_id:int) -> String:
	var expected:Dictionary = data.item
	var row := current(expected,role)
	if not row or role.get(1)!=role_id:
		return ""
	var kind:int
	var count:int = row[9]
	var position := -1
	var extra := ""
	match data.action:
		"equip":
			if not expected.has("position") or (row[10]==0 and not data.get("confirmed",false)):
				return ""
			position = expected.position
			kind = 1
			count = 1
		"discard":
			if row[10]!=0 or not data.get("confirmed",false):
				return ""
			kind = 0
		"split":
			var amount:int = data.get("amount",0)
			if amount<1 or amount>=count:
				return ""
			kind = 6
			count -= amount
			extra = str(amount)
		_:
			return ""
	return "%d:%d:%d:%d:%d:0:%d:%d:%s"%[role_id,kind,row[1],row[2],position,count,row[11],extra]
