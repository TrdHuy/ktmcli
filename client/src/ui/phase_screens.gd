# Đổi màn theo phase: đăng nhập, chọn server, chọn và tạo nhân vật, vào map.
extends RefCounted

const LOADING := ["loading_region","entering"]
const ROSTER := ["roster","creation"]
# Hai bước này giữ nguyên màn trước, chỉ thêm hộp thoại của flow.
# Ở các bước này chưa bảng nào trong game mở được, nên view.fit() còn làm dở cũng không sao.
const QUIET := ["guest","servers"]
const SILENT := ["creating","entering","role_error"]

const SIGNING := ["guest","authenticating","lost"]
var accounts                                             # danh sách đang hiện ở thẻ Tài khoản nhanh
var state
var view
var profile
var previous := ""
var login_wait := ""
var waiting_skins := {}
var map_name := ""

func _init(shared,profile_panel):
	state = shared
	view = shared.view
	profile = profile_panel

func update():
	var frame = state.frame
	if frame.phase in LOADING:
		observe_map(frame.link.loading)
		view.cover.report(frame.link.loading)
	if previous!=frame.phase:
		change()
	elif state.reconnecting and frame.phase=="disconnected":
		# Server từ chối ngay thì phase không đổi, bảng mất kết nối phải hiện lại.
		view.offline.display(frame.phase)
	state.reconnecting = false
	if frame.phase in SIGNING and not is_same(accounts,frame.link.saved):
		accounts = frame.link.saved
		view.quick.show_accounts(accounts,state.factions())
	if frame.phase=="authenticating":
		wait(frame.link.login_wait if frame.link.login_wait else "login")
	else:
		login_wait = ""

func change():
	var frame = state.frame
	previous = frame.phase
	if frame.phase not in QUIET:
		view.fit(false)
	state.visit += 1
	login_wait = ""
	view.form.set_factions(state.factions())
	if frame.phase=="playing":
		view.board.enter_map(state.map_id)
	else:
		profile.forget()
	if frame.phase not in SILENT:
		view.show_session(session())
	if frame.phase=="playing":
		view.cover.report({"name":map_name,"actors":true})
		view.cover.show()

# Bảng mà view.show_session() đang nhận.
func session() -> Dictionary:
	var link = state.frame.link
	return {"phase":state.frame.phase,"riding":state.frame.hero.riding,"role":link.role,"name":link.name,
		"enabled":link.enabled,"failure":link.failure,"failure_title":link.failure_title,"choices":link.choices,
		"servers":link.servers,"recent":link.recent if link.recent!=null else -1,"options":villages(link.villages)}

func villages(ids:Array) -> Array:
	var choices := []
	if state.frame.phase=="creation":
		for id in ids:
			var map:Dictionary = state.tables.get("maps",{}).get(str(id),{})
			if map:
				choices.append({"id":id,"label":map.Name})
	return choices

# Frame không có mã map. Lấy theo dữ liệu map đang vào, chưa có thì theo tên map.
func observe_map(loading:Dictionary):
	var region:Dictionary = loading.get("region",{})
	if region:
		state.map_id = int(region.ID)
		map_name = region.Name
	elif loading.get("name","")!="" and loading.name!=map_name:
		map_name = loading.name
		var maps:Dictionary = state.tables.get("maps",{})
		for id in maps:
			if maps[id].Name==map_name:
				state.map_id = int(id)
				break

func wait(stage:String):
	if stage==login_wait:
		return
	login_wait = stage
	if stage in ["directory","server"]:
		view.form.hide_login()
		view.access.hide()
	show_waiting()

# Khung chọn nhân vật hiện trước, danh sách tới sau.
func keep_waiting(skins:Dictionary):
	waiting_skins = skins
	show_waiting()

func show_waiting():
	if login_wait in ["roster","role_list_sent"] and waiting_skins and view.form.show_waiting_roster(waiting_skins):
		waiting_skins = {}

func decorate(art:Dictionary):
	view.form.set_roster_art(art)
	if art.is_empty():
		return
	view.cover.logo = art.get("skins",{}).get("logo")
	# Ảnh tới sau khi màn đã mở thì vẽ lại màn đó.
	if previous in ROSTER:
		var data := session()
		view.form.show_phase(previous,data.choices,data.options)
