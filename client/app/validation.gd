extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")
const NAME_ISSUES := ["","Hãy nhập vào tên nhân vật!","Tên nhân vật có chứa ký tự đặc biệt, hãy nhập lại!",
	"Tên nhân vật phải có tối thiểu 6 ký tự!","Tên nhân vật chỉ được có tối đa 12 ký tự!","Hãy chọn một tân thủ thôn."]

const LETTERS := "abcdefghijklmnopqrstuvwxyzàáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ"
const DIGITS := "0123456789"
const MARKS := ".,;:+-*/()"

static func script_accepts(value:String,empty:=false,numbers:=true,spaces:=true,marks:=true) -> bool:
	if value.is_empty():
		return empty
	var alphabet := LETTERS+LETTERS.to_upper()
	if numbers:
		alphabet += DIGITS
	if spaces:
		alphabet += " "
	if marks:
		alphabet += MARKS
	for ch in value:
		if not alphabet.contains(ch):
			return false
	return true

static func script_trimmed(value:String) -> String:
	var trim := RegEx.create_from_string("^[\\x09-\\x0d\\x{85}\\p{Z}]+|[\\x09-\\x0d\\x{85}\\p{Z}]+$")
	return trim.sub(value,"",true)

static func script_standardize(value:String,remove:bool,collapse:=true) -> String:
	var text := script_trimmed(value)
	if collapse:
		return text.replace("  "," ")
	return text.replace(" ","") if remove else text

static func script_number(value:String) -> bool:
	var token := RegEx.create_from_string("^[\\x09-\\x0d ]*([+-]?)([0-9]+)[\\x09-\\x0d ]*\\z").search(value)
	if not token:
		return false
	var digits := token.get_string(2).lstrip("0")
	var limit := 2147483648 if token.get_string(1)=="-" else 2147483647
	return digits.length()<=10 and digits.to_int()<=limit

static func script_email(value:String) -> bool:
	return RegEx.create_from_string("[a-zA-Z0-9_.]+[a-zA-Z0-9_]@[a-zA-Z0-9_.]+[a-zA-Z0-9_]").search(value)!=null

static func script_name_error(value:String) -> String:
	if value.is_empty():
		return "Hãy nhập vào tên nhân vật!"
	if not script_accepts(value,false,true,false,false):
		return "Tên nhân vật có chứa ký tự đặc biệt, hãy nhập lại!"
	if script_standardize(value,true,false).length()<6:
		return "Tên nhân vật phải có tối thiểu 6 ký tự!"
	if value.length()>12:
		return "Tên nhân vật chỉ được có tối đa 12 ký tự!"
	return ""

# ktmcore/session chooses GDScript, the C++ core, or both with a mismatch report.
static func route(part:String,native:Callable,script:Callable):
	return Core.route("session",&"KtmSession",part,native,script)

static func accepts(value:String,empty:=false,numbers:=true,spaces:=true,marks:=true) -> bool:
	return route("accepts",func(core): return core.accepts(value,empty,numbers,spaces,marks),
		func(): return script_accepts(value,empty,numbers,spaces,marks))

static func trimmed(value:String) -> String:
	return route("trimmed",func(core): return core.trimmed(value),func(): return script_trimmed(value))

static func standardize(value:String,remove:bool,collapse:=true) -> String:
	return route("standardize",func(core): return core.standardize(value,remove,collapse),
		func(): return script_standardize(value,remove,collapse))

static func number(value:String) -> bool:
	return route("number",func(core): return core.number(value),func(): return script_number(value))

static func email(value:String) -> bool:
	return route("email",func(core): return core.email(value),func(): return script_email(value))

static func name_error(value:String) -> String:
	return route("name",func(core): return NAME_ISSUES[core.name_issue(value)],func(): return script_name_error(value))
