extends RefCounted

static func decode(reply:String) -> Array:
	var rows := []
	var status := reply.get_slice(":",0)
	if not status.is_valid_int() or status.to_int()<=0:
		return rows
	for entry in reply.get_slice(":",1).split("|"):
		var fields := entry.split("$")
		if fields.size()!=7:
			continue
		for i in [0,1,2,4,5]:
			if not fields[i].strip_edges().is_valid_int():
				return []
		var gear := [0,0,0,0,0]
		var parts := fields[6].split("_")
		if parts.size()==5:
			for i in 5:
				if not parts[i].strip_edges().is_valid_int():
					return []
				gear[i] = parts[i].to_int()
		rows.append({"id":fields[0].to_int(),"sex":fields[1].to_int(),
			"faction":fields[2].to_int(),"name":fields[3],"level":fields[4].to_int(),
			"deletion":fields[5].to_int(),"gear":gear})
	return rows
