extends RefCounted

static var session_core := KtmSession.new()
const NAME_ISSUES := ["","Hãy nhập vào tên nhân vật!","Tên nhân vật có chứa ký tự đặc biệt, hãy nhập lại!",
	"Tên nhân vật phải có tối thiểu 6 ký tự!","Tên nhân vật chỉ được có tối đa 12 ký tự!","Hãy chọn một tân thủ thôn."]

static func accepts(value:String,empty:=false,numbers:=true,spaces:=true,marks:=true) -> bool:
	return session_core.accepts(value,empty,numbers,spaces,marks)

static func trimmed(value:String) -> String:
	return session_core.trimmed(value)

static func standardize(value:String,remove:bool,collapse:=true) -> String:
	return session_core.standardize(value,remove,collapse)

static func number(value:String) -> bool:
	return session_core.number(value)

static func email(value:String) -> bool:
	return session_core.email(value)

static func name_error(value:String) -> String:
	return NAME_ISSUES[session_core.name_issue(value)]
