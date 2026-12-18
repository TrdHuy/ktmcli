extends RefCounted

const Rules = preload("res://app/validation.gd")
var access = preload("res://app/access.gd").new()
var issue := ""
var issue_title := ""
var phase := "guest"
var login_wait := ""
var role := 0
var bridge := KtmSession.new()

func config(origin:String) -> Dictionary:
	return preload("res://app/boot/config.gd").read(origin)

func decide(intent:Dictionary) -> String:
	bridge.observe(phase,role,login_wait=="role_list_sent")
	var result:Array = bridge.decide(intent)
	var found:String = Rules.NAME_ISSUES[result[1]]
	var title := "" if found.is_empty() else ("Lỗi" if result[1]==Rules.NAME_ISSUES.size()-1 else "Lỗi nhập liệu")
	phase = bridge.phase()
	issue = found
	issue_title = title
	return result[0]

func observe(data:Dictionary):
	phase = data.phase
	login_wait = ""
	role = data.get("role",0)
