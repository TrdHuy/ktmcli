extends RefCounted

static func decode(body:PackedByteArray) -> Dictionary:
	var fields := body.get_string_from_utf8().split(":")
	if not fields[0].is_valid_int():
		return {}
	var kind := int(fields[0])
	var size:int = {0:5,1:7,2:2}.get(kind,0)
	if not size or fields.size()<size:
		return {}
	var offset := 3 if kind==1 else 1
	for i in range(1,size):
		if i!=offset or kind==2:
			if not fields[i].is_valid_int():
				return {}
	if kind==2:
		return {"action":2,"left":int(fields[1]),"start":int(fields[1])>0,"claim":false,"key":""}
	var state := {"action":kind,"key":fields[offset],"claim":int(fields[offset+1])==1,
		"start":int(fields[offset+2])==1,"left":int(fields[offset+3])}
	if kind==1:
		state.rounds = int(fields[1])
		state.stop = int(fields[2])
	return state
