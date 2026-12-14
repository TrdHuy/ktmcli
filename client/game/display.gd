extends RefCounted

static func load_values(text:String,android:bool) -> Array:
	var result := [100,100,300,0,0,0,0,0,0,0,0,0,0,0,1 if android else 3]
	var parts := text.split("|")
	if parts.size()!=result.size():
		return result
	for i in parts.size():
		var value := parts[i].strip_edges()
		if value.is_valid_int() and value.to_int()>=-2147483648 and value.to_int()<=2147483647:
			result[i] = int(value.to_int()==1) if i>=3 and i<=13 else value.to_int()
	return result

static func encode(settings:Array) -> String:
	var parts := PackedStringArray()
	for item in settings:
		parts.append(str(int(item)))
	return "|".join(parts)
