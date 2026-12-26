extends RefCounted

const MAXIMUM := ["","255","32767","2147483647","9223372036854775807"]
const MINIMUM_MAGNITUDE := ["","0","32768","2147483648","9223372036854775808"]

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
	return valid_integer(kind,token)

# Validate before converting. Oversized wire fields otherwise cause an engine
# error even when the caller subsequently discards the record.
static func valid_integer(kind:int,token:String) -> bool:
	if not token.is_valid_int():
		return false
	var negative := token.begins_with("-")
	var digits := token.trim_prefix("-").trim_prefix("+").lstrip("0")
	if digits.is_empty():
		return true
	var limit:String = MINIMUM_MAGNITUDE[kind] if negative else MAXIMUM[kind]
	return digits.length()<limit.length() or (digits.length()==limit.length() and digits<=limit)

# The wire string can contain unrelated scalar properties and malformed entries.
static func attributes(encoded:String) -> Dictionary:
	var entries := {}
	for segment in encoded.split("|",false):
		var parts := segment.split("_")
		if parts.size()!=5:
			continue
		var key := parts[0].strip_edges()
		var kind := parts[1].strip_edges()
		if not valid_integer(2,key) or not valid_integer(2,kind):
			continue
		var id := str(int(key))
		var values := []
		match int(kind):
			8:
				for index in [2,3,4]:
					var token := parts[index].strip_edges()
					if valid_integer(3,token):
						values.append(int(token))
				if values.size()==3:
					entries[id] = values
			1,2,3,4,5,6:
				if valid_scalar(int(kind),parts[2].strip_edges()):
					entries[id] = []
			7:
				entries[id] = []
	return entries

# Values are single precision before division, after division and after
# truncation. A single digit after the decimal covers every fractional
# result. Large integer seconds can round-trip with fewer significant digits.
static func duration_text(value:int,rate:int) -> String:
	var seconds := Vector2(Vector2(value,0).x/rate,0).x
	var tenths := int(seconds*10)
	if tenths==0:
		return "-0" if value<0 else "0"
	var duration := Vector2(tenths/10.0,0).x
	if absf(duration)>=16777216.0:
		for unit in [100,10]:
			var rounded:int = roundi(duration/unit)*unit
			if Vector2(rounded,0).x==duration:
				return str(rounded)
	return String.num(duration,1).trim_suffix(".0")

static func argument(op:String,v:Array,states:Dictionary) -> String:
	match op:
		"neg": return "%+d" % -v[0]
		"product": return str(((v[1]*v[2])<<32)>>32)
		"state": return states.get(str(v[0]),"")
		"channel": return {1:"ngoại",2:"nội"}.get(v[2],"nội ngoại")
	if op.contains("/"):
		var parts := op.split("/")
		return duration_text(int(v[int(parts[0])]),int(parts[1]))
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
