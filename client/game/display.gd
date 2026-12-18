extends RefCounted

static func load_values(text:String,android:bool) -> Array:
	var result := [100,100,300,0,0,0,0,0,0,0,0,0,0,0,1 if android else 3]
	var parts := text.split("|")
	if parts.size()!=result.size():
		return result
	# Match Int32.TryParse and avoid converting oversized settings to a Godot int.
	var integer := RegEx.create_from_string(r"^[\x09-\x0d ]*([+-]?)0*([0-9]{1,10})[\x09-\x0d ]*$")
	for i in parts.size():
		var parsed := integer.search(parts[i])
		if parsed==null:
			continue
		var value := (parsed.get_string(1)+parsed.get_string(2)).to_int()
		if value>=-2147483648 and value<=2147483647:
			result[i] = int(value==1) if i>=3 and i<=13 else value
	return result

static func encode(settings:Array) -> String:
	var parts := PackedStringArray()
	for item in settings:
		parts.append(str(int(item)))
	return "|".join(parts)
