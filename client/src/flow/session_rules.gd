# Luật thao tác theo phase. Phần quyết định nằm ở ktmcore (KtmSession), file này giữ phase và danh sách của khán giả.
extends RefCounted

const Grip = preload("../../libs/gamedata/src/module.gd").Watch.Grip
const Rules = preload("validation.gd")
var access = preload("access.gd").new()
var issue := ""
var issue_title := ""
var phase := "guest"
var login_wait := ""
var role := 0
var bridge := KtmSession.new()
# Chế độ khán giả: không SDK, không đăng nhập, không chọn role. Chỉ còn các
# thao tác xem tại chỗ và thử tải lại nội dung, không có thao tác nào gửi gói
# game hay gọi HTTP ngoài nguồn nội dung. Túi đồ, Nhân vật và Kỹ năng mở tại chỗ
# từ dữ liệu bot nhận được, chỉ để xem (#237).
const SPECTATOR_OPS := ["book","inspect_item","agenda","settings","confirm_quit","settings_quit","exit_game",
	"retry","retry_scene_pack","answer_network","answer_update","open_bag","profile","tree","preview_pose"]
# Phiên là của bot: người điều khiển không đăng nhập, đổi nhân vật hay thoát game.
const BOT_OWNED := ["login","login_saved","forget_account","server","back_login","select","new_role","create","role_back","role_exit","leave","reconnect","access",
	"confirm_quit","settings_quit","exit_game"]
var spectating := false
# Ai đang giữ nhân vật, flow.gd đặt lại mỗi khung (KiemTheMobile#295).
var grip := Grip.NONE
var spectator := {}

func config(origin:String) -> Dictionary:
	return preload("config.gd").read(origin)

# The host page names a watch route. Its value is checked by the link.
func watch(request:Dictionary) -> String:
	var route = request.get("route")
	if spectating or not route is String or route.is_empty():
		return ""
	spectating = true
	spectator = {"route":route,"ticket":request.get("ticket")}
	return "watch"

func decide(intent:Dictionary) -> String:
	if spectating:
		issue = ""
		issue_title = ""
		var op := str(intent.get("op",""))
		match op:
			"control_take": return op if grip==Grip.BOT else ""
			"control_return": return op if grip in [Grip.ASKING,Grip.MINE] else ""
		if grip!=Grip.MINE:
			return op if op in SPECTATOR_OPS else ""
		if op in BOT_OWNED:
			return ""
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
