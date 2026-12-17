extends RefCounted

const Rules = preload("res://app/validation.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
var access = preload("res://app/access.gd").new()
var issue := ""
var issue_title := ""
var phase := "guest"
var login_wait := ""
var role := 0
var bridge := Core.create("session",&"KtmSession")

func config() -> Dictionary:
	return preload("res://app/boot/config.gd").read()

func decide(intent:Dictionary) -> String:
	if not bridge:
		return script_decide(intent)
	bridge.observe(phase,role,login_wait=="role_list_sent")
	var result:Array = bridge.decide(intent)
	var found:String = Rules.NAME_ISSUES[result[1]]
	var title := "" if found.is_empty() else ("Lỗi" if result[1]==Rules.NAME_ISSUES.size()-1 else "Lỗi nhập liệu")
	if Core.mode("session")=="native":
		phase = bridge.phase()
		issue = found
		issue_title = title
		return result[0]
	var original := script_decide(intent)
	Core.check("session","flow",[result[0],bridge.phase(),found,title],[original,phase,issue,issue_title])
	return original

func script_decide(intent:Dictionary) -> String:
	issue = ""
	issue_title = ""
	match intent.get("op",""):
		"reconnect","exit_game":
			if phase=="disconnected" or (phase=="resource_error" and intent.op=="exit_game"):
				return intent.op
		"access":
			if phase in ["guest","lost"]:
				return "access"
		"login":
			if phase in ["guest","lost"]:
				phase = "authenticating"
				return "login"
		"server","back_login":
			if phase=="servers":
				return intent.op
		"role_back","role_exit":
			var waiting_roles := phase=="authenticating" and login_wait=="role_list_sent"
			if waiting_roles or phase=="roster" or (phase in ["creation","role_error"] and intent.op=="role_back"):
				phase = "guest"
				return intent.op
		"new_role":
			if phase=="roster":
				phase = "loading_villages"
				return "new_role"
		"create":
			if phase=="creation":
				issue = Rules.name_error(intent.get("nickname",""))
				if issue:
					issue_title = "Lỗi nhập liệu"
				if issue.is_empty() and intent.get("village",-1)==-1:
					issue = "Hãy chọn một tân thủ thôn."
					issue_title = "Lỗi"
				if not issue.is_empty():
					return "invalid"
				phase = "entering"
				return "create"
		"select":
			if phase=="roster":
				phase = "entering"
				return "select"
		"leave":
			if phase=="playing":
				return "leave"
		"book","quest_detail","abandon","submission","signet_item","enhance_item","level_up_item","crystals","production","title","sort_bag","swap_set","warehouse","inspect_item","bag_action","bag_modify","use_items","top_function","bonus_map","bonus_claim","pk_mode","attributes","profile","portrait","fight","trade","duel","draw","shells","rounds","prayer","standings","stall","tree","hotkey","shop","welfare","guild","family","mail","friends","jump","sit","lock_move","mount","auto_panel","save_auto","settings","save_settings","agenda","whisper","select_peer","people","team","share_location","voice_begin","voice_stop","voice_release","voice_send","voice_preview","voice_download","voice_notice","chat_warning","chat_route","chat","second_password","message_reply","revive","challenge","specials","territories","open_world","world_travel","navigate_here":
			if phase=="playing":
				return intent.op
		"submit_editor":
			if phase=="playing" and role>0 and role==intent.get("role"):
				return intent.op
		"open_bag","open_admin","confirm_quit","settings_quit":
			if phase=="playing":
				return intent.op
		"answer":
			if phase=="playing":
				return "answer"
		"retry_scene_pack":
			if phase=="playing" and intent.get("serial") is int and intent.serial>0:
				return intent.op
		"answer_update","answer_app_update","answer_network":
			if intent.get("accepted") is bool:
				return intent.op
		"outfit","retry":
			return intent.op
	return ""

func observe(data:Dictionary):
	phase = data.phase
	login_wait = ""
	role = data.get("role",0)
