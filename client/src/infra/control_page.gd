# window.watchControl của trang chứa game (ktmbot scripts/dashboard/README.md): xin vé điều khiển bot (KiemTheMobile#295).
# Vé đọc xong là bỏ, không ghi log.
extends RefCounted

const RETRY_MS := 3000
const FAILED := "Không xin được quyền điều khiển. Hãy thử lại."
# Đối tượng của trang, null khi trang không có điều khiển. Test thay bằng bản giả.
var page:Object = null
var waiting := false
# Bấm Hủy trong lúc trang còn đang xin vé.
var dropped := false
var retry_ms := 0

func _init(source:Object=null):
	page = source if source else find()

static func find() -> Object:
	if not OS.has_feature("web"):
		return null
	var bridge = Engine.get_singleton("JavaScriptBridge")
	var window = bridge.get_interface("window") if bridge else null
	return window.watchControl if window else null

func available() -> bool:
	return page!=null

func asking() -> bool:
	return waiting and not dropped

func ask():
	dropped = false
	if not waiting and page:
		waiting = true
		page.request()

func cancel():
	dropped = true

# {} khi chưa có gì mới, {"ticket","watch_ticket"} khi có vé, {"error"} khi trang báo lỗi.
func poll() -> Dictionary:
	if not waiting:
		return {}
	var state := str(page.state)
	if state=="pending":
		return {}
	waiting = false
	if dropped:
		return {}
	if state=="ready" and page.ticket is String:
		return {"ticket":page.ticket,"watch_ticket":page.watchTicket if page.watchTicket is String else null}
	return {"error":page.error if page.error is String and page.error else FAILED}

# Đang mất kết nối: xin vé mới, trang lỗi thì thử lại sau ít giây cho tới khi hết hạn giữ chỗ.
func reask(now:int):
	if not waiting and now>=retry_ms:
		retry_ms = now+RETRY_MS
		ask()
