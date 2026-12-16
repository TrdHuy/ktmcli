extends RefCounted

const LETTERS := "abcdefghijklmnopqrstuvwxyzàáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ"
const DIGITS := "0123456789"
const MARKS := ".,;:+-*/()"

static func accepts(value:String,empty:=false,numbers:=true,spaces:=true,marks:=true) -> bool:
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

static func trimmed(value:String) -> String:
	var trim := RegEx.create_from_string("^[\\x09-\\x0d\\x{85}\\p{Z}]+|[\\x09-\\x0d\\x{85}\\p{Z}]+$")
	return trim.sub(value,"",true)

static func standardize(value:String,remove:bool,collapse:=true) -> String:
	var text := trimmed(value)
	if collapse:
		return text.replace("  "," ")
	return text.replace(" ","") if remove else text

static func number(value:String) -> bool:
	var token := RegEx.create_from_string("^[\\x09-\\x0d ]*([+-]?)([0-9]+)[\\x09-\\x0d ]*\\z").search(value)
	if not token:
		return false
	var digits := token.get_string(2).lstrip("0")
	var limit := 2147483648 if token.get_string(1)=="-" else 2147483647
	return digits.length()<=10 and digits.to_int()<=limit

static func email(value:String) -> bool:
	return RegEx.create_from_string("[a-zA-Z0-9_.]+[a-zA-Z0-9_]@[a-zA-Z0-9_.]+[a-zA-Z0-9_]").search(value)!=null

static func name_error(value:String) -> String:
	if value.is_empty():
		return "Hãy nhập vào tên nhân vật!"
	if not accepts(value,false,true,false,false):
		return "Tên nhân vật có chứa ký tự đặc biệt, hãy nhập lại!"
	if standardize(value,true,false).length()<6:
		return "Tên nhân vật phải có tối thiểu 6 ký tự!"
	if value.length()>12:
		return "Tên nhân vật chỉ được có tối đa 12 ký tự!"
	return ""
