# Luật thao tác theo phase. Phần quyết định nằm ở ktmcore (KtmSession), file này giữ phase và danh sách của khán giả.
extends RefCounted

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
var spectating := false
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
		return op if op in SPECTATOR_OPS else ""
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
