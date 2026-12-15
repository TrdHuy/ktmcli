extends RefCounted

static func read(body:PackedByteArray) -> Dictionary:
	var fields := []
	for part in body.get_string_from_utf8().split(":"):
		if not part.is_valid_int():
			return {}
		fields.append(int(part))
	if fields.size()<2 or fields[0] not in [0,1,2,3]:
		return {}
	var kind:int = fields[0]
	var success:bool = fields[1]==1
	if fields.size()<([10,12,9,7] if success else [10,7,6,6])[kind]:
		return {}
	var i:int = 6 if kind==0 or (kind==1 and success) else (3 if kind==1 else 2)
	var result := {"kind":kind,"success":success,"enabled":[fields[i+3]==1,fields[i]==1,fields[i+1]==1,fields[i+2]==1]}
	match kind:
		0:
			result.merge({"storage":fields[2],"stage":fields[3],"pos":fields[4],"bet":fields[5]})
		1:
			if success:
				result.merge({"pos":fields[2],"ms":fields[3],"count":fields[4],"stage":fields[5],
					"storage":fields[10],"first":fields[11]==1})
			else:
				result.stage = fields[2]
		2:
			if success:
				result.merge({"type":fields[6],"item":fields[7],"number":fields[8]})
		3:
			if success:
				result.number = fields[6]
	return result
