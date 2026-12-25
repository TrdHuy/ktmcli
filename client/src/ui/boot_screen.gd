# Màn khởi động, từ lúc mở game tới Screen.open(). Theo Frame.update.
extends RefCounted

# Giữ màn "tải xong 100%" và màn cấu hình cho người chơi kịp thấy.
const HOLD := 1.0
# Số đo tải khi chưa tải file nào.
const NOTHING := {"file":"","files":0,"complete":0,"done":0,"total":0,"percent":0,"speed":0}

var state
var view
# Thời gian còn giữ. ready_shown: đã hiện màn cấu hình ở 100%.
var left := 0.0
var ready_shown := false
var asked := false
# Khung thanh tiến độ của màn khởi động, dùng tạm cho màn cấu hình vì ảnh trong Assets chỉ tới sau holding().
var bar := {}

func _init(shared):
	state = shared
	view = shared.view

func holding() -> bool:
	return left>0 or (state.frame.update.phase=="ready" and not ready_shown)

func keep_bar(art:Dictionary):
	bar = {"map_track":art.get("role_intro_loading_bg.png"),"map_fill":art.get("role_intro_loading_fill.png"),
		"map_handle":art.get("role_intro_loading_thumb.png")}

func advance(delta:float):
	if left>0:
		left -= delta
		if left>0:
			return
	var status := describe(state.frame.update)
	if status.phase=="confirm":
		view.startup.release()
		if not asked:
			print("UPDATE_CONFIRM")
		asked = true
		return
	asked = false
	if status.phase!="ready":
		ready_shown = false
	elif ready_shown:
		return
	if view.startup.finish_download(status):
		left = HOLD
		return
	if status.phase=="config":
		view.startup.config_logo = view.form.login_logo.texture
	view.show_update_status(status)
	if status.phase=="ready":
		ready_shown = true
		left = HOLD
		view.startup.config_logo = view.form.login_logo.texture
		view.startup.textures = bar
		view.startup.display(status)
		print("CONFIG_READY ",status.version)

func finish():
	view.startup.release()
	bar = {}

# Bảng mà view.gd đang nhận. Khóa tùy chọn chỉ có mặt khi có giá trị, vì view.gd hỏi has().
static func describe(update) -> Dictionary:
	var data := {"phase":update.phase,"version":update.version,"reason":update.reason,"percent":update.percent,
		"progress":update.progress if update.progress else NOTHING,"app":update.app,"background":update.background,"hint":update.hint,
		"minimum":update.minimum,"attempts":update.attempts,"response_code":update.response_code,
		"archive_error":update.archive_error,"opening_zip":update.opening_zip,"web_retry":update.web_retry}
	if update.phase=="ready":
		data.percent = 100
	if update.message:
		data.message = update.message
	if update.pack_retry:
		data.pack_retry = update.pack_retry
	return data
