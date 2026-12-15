extends RefCounted

# A scalar occupies the same slot as a modifier. Parse failures must leave
# the existing slot intact, including values outside the signed 64-bit range.
static func valid_scalar(kind:int,token:String) -> bool:
	if kind==5 or kind==6:
		if token.is_valid_float():
			return true
		var magnitude := token.substr(1) if token.begins_with("-") or token.begins_with("+") else token
		if magnitude.to_lower() in ["nan","infinity"]:
			return true
		# Thousands separators are allowed only after an integer digit and
		# before the decimal point or exponent.
		if not magnitude.contains(","):
			return false
		var integer := magnitude.get_slice(".",0).to_lower().get_slice("e",0)
		return not integer.begins_with(",") and integer.count(",")==magnitude.count(",") and token.replace(",","").is_valid_float()
	if not token.is_valid_int():
		return false
	if kind==4:
		var digits := token.trim_prefix("-").trim_prefix("+").lstrip("0")
		var limit := "9223372036854775808" if token.begins_with("-") else "9223372036854775807"
		return digits.length()<19 or (digits.length()==19 and digits<=limit)
	var bounds:Array = [[],[0,255],[-32768,32767],[-2147483648,2147483647]][kind]
	return int(token)>=bounds[0] and int(token)<=bounds[1]

# The wire string can contain unrelated scalar properties and malformed entries.
static func attributes(encoded:String) -> Dictionary:
	var entries := {}
	for segment in encoded.split("|",false):
		var parts := segment.split("_")
		if parts.size()!=5:
			continue
		var key := parts[0].strip_edges()
		var kind := parts[1].strip_edges()
		if not key.is_valid_int() or not kind.is_valid_int() or int(key)<-32768 or int(key)>32767:
			continue
		var id := str(int(key))
		var values := []
		match int(kind):
			8:
				for index in [2,3,4]:
					var token := parts[index].strip_edges()
					if token.is_valid_int() and int(token)>=-2147483648 and int(token)<=2147483647:
						values.append(int(token))
				if values.size()==3:
					entries[id] = values
			1,2,3,4,5,6:
				if valid_scalar(int(kind),parts[2].strip_edges()):
					entries[id] = []
			7:
				entries[id] = []
	return entries

static func argument(op:String,v:Array,states:Dictionary) -> String:
	match op:
		"neg": return "%+d" % -v[0]
		"product": return str(((v[1]*v[2])<<32)>>32)
		"state": return states.get(str(v[0]),"")
		"channel": return {1:"ngoại",2:"nội"}.get(v[2],"nội ngoại")
	if op.contains("/"):
		var parts := op.split("/")
		var time := Vector2(float(v[int(parts[0])])/float(parts[1]),0).x
		return String.num(int(time*10)/10.0,1).trim_suffix(".0")
	if op.begins_with("+"):
		return "%+d" % v[int(op.substr(1))]
	return str(v[int(op)])

static func describe(symbols:Dictionary,encoded:String,fallback:String) -> String:
	var result := ""
	var entries := attributes(encoded)
	for id in entries:
		if entries[id].is_empty() or not symbols.get("rules",{}).has(id):
			continue
		var rule:Array = symbols.rules[id]
		var line:String = symbols.ids[rule[0]].Description
		for i in rule[1].size():
			line = line.replace("{%d}"%i,argument(rule[1][i],entries[id],symbols.states))
		if line!="" and not line.contains("{"):
			result+=line+"\n"
	return fallback if result.is_empty() else result
