# Client thật cho test bấm từng thao tác: không kiểm bản cập nhật, không chạy vòng khung.
# view, field và link là phần bên trong của ui, game và infra; chỉ test được với tới.
extends "res://src/client_app.gd"

var view = ui.state.view
var field = game.field
var link = infra.services.gateway.link

# driver: bản giả giữ lại gói gửi đi, thay cho kết nối thật.
func _init(driver:Node=null):
	super()
	if driver:
		link.driver.free()
		link.driver = driver

func _ready():
	opened = true
	ui.state.opened = true
	game.desk.opened = true

func _process(_delta:float):
	pass

func step(delta:float):
	super._process(delta)

# Đặt phiên vào một phase rồi cho flow, ui và game đọc, như một khung hình không có tin mới.
# Đang chơi thì phải có nhân vật, không thì flow bỏ mọi thao tác. Test cần mã nhân vật nào thì tự đặt lại.
func enter_phase(name:String):
	if name=="playing" and not link.driver.role_id:
		link.driver.role_id = 1
		link.driver.active = true
		# Không có kết nối thật: để driver tự chạy thì nó coi là mất mạng và xóa phiên.
		link.driver.set_process(false)
	link.phase = name
	take_frame()

func take_frame():
	frame = infra.connection().poll()
	flow.observe(frame,infra.content().failed_pack())
	ui.screen().update(0,frame)
	game.desk.read(frame)
	game.desk.phase = frame.phase
	phase = frame.phase
	send_dialogs()

# Một thao tác của người chơi, đi hết đường: ui, flow, game, rồi lệnh gửi và bảng cập nhật.
func act(action:Dictionary):
	view.events.append(action.duplicate())
	flush()

func flush():
	for intent in ui.actions().drain():
		route(intent.op,intent.data)
	settle()

func settle():
	game.desk.surface = surface()
	game.world.answer()
	send_orders()
	fetch_loads()
	send_views()
	send_dialogs()

# Màn chờ đăng nhập theo từng bước, kèm ảnh nền của màn chọn nhân vật.
func wait_login():
	read(0)
	phase = frame.phase
	send_dialogs()
