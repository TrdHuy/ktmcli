extends RefCounted

static func decode(body:PackedByteArray) -> Dictionary:
	var fields := body.get_string_from_utf8().split(":")
	if not fields[0].is_valid_int():
		return {}
	var step := int(fields[0])
	if step not in [0,1]:
		return {"step":step}
	if fields.size()<(2 if step==0 else 4):
		return {}
	var values := []
	for part in fields[1].split("|"):
		var pair := part.split("_")
		if pair.size()!=2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			return {}
		values.append([int(pair[0]),int(pair[1])])
	if step==0:
		return {"step":0,"rows":values}
	if not fields[2].is_valid_int() or not fields[3].is_valid_int() or values.size()!=1:
		return {}
	return {"step":1,"row":values[0],"coins":int(fields[2]),"remove":int(fields[3])==1}
