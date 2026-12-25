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

# Explicit calendar dates in configuration and invariant-culture exports.
# Validate the calendar before calling Time so invalid dates return zero quietly.
static func milliseconds(text:String) -> int:
	var raw := trimmed(text).to_upper()
	var pattern := r"^(\d{4}|\d{1,2})[-/](\d{1,2})[-/](\d{4}|\d{1,2})(?:[T ](\d{1,2}):(\d{1,2})(?::(\d{1,2})(?:\.(\d+))?)? *(AM|PM)?)?$"
	var parts := RegEx.create_from_string(pattern).search(raw)
	if not parts:
		return 0
	var year_first := parts.get_string(1).length()==4
	if not year_first and parts.get_string(3).length()!=4:
		return 0
	var year := int(parts.get_string(1 if year_first else 3))
	var month := int(parts.get_string(2 if year_first else 1))
	var day := int(parts.get_string(3 if year_first else 2))
	var hour := int(parts.get_string(4))
	var minute := int(parts.get_string(5))
	var second := int(parts.get_string(6))
	var fraction := parts.get_string(7)
	var period := parts.get_string(8)
	if year<1 or month<1 or month>12 or day<1 or hour>=24 or minute>=60 or second>=60:
		return 0
	if period:
		if hour>12:
			return 0
		hour = hour%12+(12 if period=="PM" else 0)
	var leap := year%4==0 and (year%100!=0 or year%400==0)
	var days := [31,29 if leap else 28,31,30,31,30,31,31,30,31,30,31]
	if day>days[month-1]:
		return 0
	var unix := Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":day,"hour":hour,"minute":minute,"second":second})
	# DateTime rounds to 100 ns before converting ticks to whole milliseconds.
	var ticks := int((fraction+"00000000").left(8))
	@warning_ignore("integer_division")
	var ms := (unix+62135596800)*1000+(ticks+5)/100000
	return ms if ms<315537897600000 else 0
