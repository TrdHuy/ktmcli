extends RefCounted

const SPACES := "\t\n\u000b\f\r \u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"
const NUMERIC_SPACES := "\t\n\u000b\f\r "

static func trimmed(text:String) -> String:
	return text.lstrip(SPACES).rstrip(SPACES)

static func whole(text:String,bits:=32,trim_first:=true) -> int:
	# Byte and direct long parsing skip the preliminary Unicode trim.
	var raw := trimmed(text) if bits!=8 and trim_first else text.lstrip(NUMERIC_SPACES).rstrip(NUMERIC_SPACES)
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
	var raw := trimmed(text)
	if "," in raw:
		# Group separators are valid only after a digit in the integral part.
		var integral := raw.to_lower().get_slice("e",0).get_slice(".",0)
		var unsigned := integral.trim_prefix("-").trim_prefix("+")
		if unsigned.begins_with(",") or raw.rfind(",")>=integral.length():
			return fallback
		raw = raw.replace(",","")
	if not raw.is_valid_float():
		return fallback
	# Godot counts leading zeroes against its significant digit budget.
	var sign := "-" if raw.begins_with("-") else ""
	var digits := raw.trim_prefix("-").trim_prefix("+")
	if digits.begins_with("00"):
		raw = sign+"0"+digits.lstrip("0")
	var value := raw.to_float()
	return PackedFloat32Array([value])[0] if single else value

static func sequence(text:String,delimiter:String,floating:=false,skip_empty:=false):
	if trimmed(text).is_empty():
		return null
	return numbers(text.split(delimiter),floating,skip_empty)

static func numbers(fields:PackedStringArray,floating:=false,skip_empty:=false) -> Array:
	var out := []
	for part in fields:
		if skip_empty and trimmed(part).is_empty():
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
	if trimmed(text).is_empty():
		return null
	var out := []
	for part in trimmed(text).split(","):
		var xy := part.split(delimiter)
		if xy.size()!=2 or trimmed(xy[0]).is_empty() or trimmed(xy[1]).is_empty():
			out.append([0,0])
		else:
			out.append([whole(xy[0]),whole(xy[1])])
	return out

static func distance_units(point:Vector3,to_cm:bool) -> Vector3:
	return point*100 if to_cm else point/100

static func milliseconds(text:String) -> int:
	var raw := trimmed(text).replace(" ","T")
	var match_date := RegEx.create_from_string("^(\\d{4})-(\\d{2})-(\\d{2})(?:T(\\d{2}):(\\d{2}):(\\d{2})(?:\\.(\\d{1,7}))?)?$").search(raw)
	if not match_date:
		return 0
	var stamp := raw.get_slice(".",0)
	var unix := Time.get_unix_time_from_datetime_string(stamp)
	var normalized := Time.get_datetime_string_from_unix_time(unix)
	if normalized!=(stamp if "T" in stamp else stamp+"T00:00:00"):
		return 0
	return (unix+62135596800)*1000+int((match_date.get_string(7)+"000").left(3))
