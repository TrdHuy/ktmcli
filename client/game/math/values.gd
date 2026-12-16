extends RefCounted

static func whole(text:String,bits:=32) -> int:
	var raw := text.strip_edges()
	if not raw.is_valid_int():
		return 0
	var digits := raw.trim_prefix("-").trim_prefix("+").lstrip("0")
	var maximum := "9223372036854775808" if raw.begins_with("-") else "9223372036854775807"
	if digits.length()>19 or (digits.length()==19 and digits>maximum):
		return 0
	var n := raw.to_int()
	if bits==8 and (n<0 or n>255):
		return 0
	if bits==32 and (n< -2147483648 or n>2147483647):
		return 0
	return n

static func decimal(text:String,fallback:=0.0,single:=false) -> float:
	var raw := text.strip_edges()
	if "," in raw and not raw.begins_with(","):
		raw = raw.replace(",","")
	if not raw.is_valid_float():
		return fallback
	var value := raw.to_float()
	return PackedFloat32Array([value])[0] if single else value

static func sequence(text:String,delimiter:String,floating:=false,skip_empty:=false):
	if text.strip_edges().is_empty():
		return null
	var out := []
	for part in text.split(delimiter):
		if skip_empty and part.strip_edges().is_empty():
			continue
		if floating:
			out.append(decimal(part))
		else:
			out.append(whole(part))
	return out

static func join(items,delimiter:=",") -> String:
	if items==null:
		return ""
	var parts := PackedStringArray()
	for value in items:
		parts.append(str(value) if value!=null else "")
	return delimiter.join(parts)

static func points(text:String,delimiter:=":"):
	if text.strip_edges().is_empty():
		return null
	var out := []
	for part in text.strip_edges().split(","):
		var xy := part.split(delimiter)
		if xy.size()!=2 or xy[0].strip_edges().is_empty() or xy[1].strip_edges().is_empty():
			out.append([0,0])
		else:
			out.append([whole(xy[0]),whole(xy[1])])
	return out

static func distance_units(point:Vector3,to_cm:bool) -> Vector3:
	return point*100 if to_cm else point/100

static func milliseconds(text:String) -> int:
	var raw := text.strip_edges().replace(" ","T")
	var match_date := RegEx.create_from_string("^(\\d{4})-(\\d{2})-(\\d{2})(?:T(\\d{2}):(\\d{2}):(\\d{2})(?:\\.(\\d{1,7}))?)?$").search(raw)
	if not match_date:
		return 0
	var stamp := raw.get_slice(".",0)
	var unix := Time.get_unix_time_from_datetime_string(stamp)
	var normalized := Time.get_datetime_string_from_unix_time(unix)
	if normalized!=(stamp if "T" in stamp else stamp+"T00:00:00"):
		return 0
	return (unix+62135596800)*1000+int((match_date.get_string(7)+"000").left(3))
