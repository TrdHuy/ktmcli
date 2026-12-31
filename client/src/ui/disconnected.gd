extends ColorRect

const Countdown = preload("countdown.gd")

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. Hình nằm trong bộ nhớ từ lúc mở nội dung nên mất mạng vẫn hiện.
const ART := ["chung/khung_hop_thoai","chung/bien_tieu_de","chung/nut_chinh","chung/nut_nguy_hiem","chung/nut_khoa",
	"hoat-dong/mat_ket_noi"]
const PLATE := Rect2(150,-28,400,76)
var kit = null
var frame := Panel.new()
var notice := Label.new()
var caption := Label.new()
var timer := Label.new()
var again := Button.new()
var leave := Button.new()
var last_second := -1
var elapsed := 0.0
var events := []
var counting := false
# Rời app ngắn thì tự kết nối lại (KiemTheMobile#350): Android cắt kết nối của app khoảng 5 giây sau khi app ra nền. Tính bằng giờ của máy, vì
# đồng hồ của engine đứng lúc máy ngủ.
const AWAY := 180.0                                          # giây, vắng lâu hơn thì hỏi như thường
const NOTICE := 5.0                                          # giây sau khi quay lại mà mất kết nối thì coi là do rời app
var left_at := INF
var back_at := -INF                                          # chỉ dùng cho một lần tự nối

func _ready():
	color = Color(0,0,0,0.392)
	hide()
	add_child(frame)
	frame.size = Vector2(700,466)
	for item in [caption,notice,timer,again,leave]:
		frame.add_child(item)
		item.add_theme_font_size_override("font_size",30)
	for label in [caption,notice,timer]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.position = Vector2(73.92,162.37)
	caption.size = Vector2(552.17,75.26)
	notice.position = Vector2(221.9,372.39)
	notice.size = Vector2(302.2,37.22)
	notice.text = "Tự thoát trò chơi sau:"
	timer.position = Vector2(519.58,372.39)
	timer.size = Vector2(97.41,37.22)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer.add_theme_color_override("font_color",Color(0.98564,1,0))
	for button in [again,leave]:
		button.size = Vector2(230,65)
	again.position = Vector2(73.91,282.5)
	leave.position = Vector2(396.09,282.5)
	decorate(null)
	again.pressed.connect(choose.bind("reconnect"))
	leave.pressed.connect(choose.bind("exit_game"))

# Tiêu đề của bảng cũ nằm trong ảnh nên phải thêm chữ. Nút giữ nguyên chỗ và cỡ.
func dress(next):
	if kit or not next.ready(ART):
		return
	decorate(null)
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var title := Label.new()
	title.text = "Mất Kết Nối"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(kit.place(title,PLATE))
	kit.headline(kit.dialog(frame,0.6,PLATE),title,PLATE.size.x,46)
	frame.add_child(kit.picture("hoat-dong/mat_ket_noi",Rect2(300,54,100,106)))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for label in [caption,notice,timer]:
		kit.write(label,kit.TEXT,34,kit.ACCENT if label==timer else kit.INK)
	kit.button(again,"chung/nut_chinh",32)
	kit.button(leave,"chung/nut_nguy_hiem",32)

func decorate(sheet:Texture2D):
	if kit:
		return
	for entry in [[frame,Rect2(0,0,700,466)],[again,Rect2(0,468,230,65)],[leave,Rect2(232,468,230,65)]]:
		var node:Control = entry[0]
		var modes := ["panel"] if node==frame else ["normal","hover","pressed","focus"]
		for mode in modes:
			if sheet:
				var style := StyleBoxTexture.new()
				style.texture = sheet
				style.region_rect = entry[1]
				node.add_theme_stylebox_override(mode,style)
			else:
				node.remove_theme_stylebox_override(mode)
	again.text = "" if sheet else "Kết nối lại"
	leave.text = "" if sheet else "Thoát game"

func layout(view:Vector2):
	size = view
	var factor := preload("loading_bar.gd").scale_for(view)
	frame.scale = Vector2.ONE*factor
	frame.position = (view-frame.size*factor)/2

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_PAUSED:
		left_at = now()
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		var away := now()-left_at
		back_at = now() if away>=0 and away<=AWAY else -INF
		left_at = INF

func now() -> float:
	return Time.get_unix_time_from_system()

func display(phase:String):
	visible = phase in ["disconnected","reconnecting"]
	counting = phase=="disconnected"
	events.clear()
	elapsed = 0.0
	caption.text = "Mất kết nối tới máy chủ, có muốn thử kết nối lại không?" if counting else "Đang kết nối lại với máy chủ..."
	notice.visible = counting
	timer.visible = counting
	again.visible = counting
	leave.visible = counting
	if counting and now()-back_at<=NOTICE:                   # nối không được thì bảng hiện lại như thường
		back_at = -INF
		hide()
		choose("reconnect")
	elif counting:
		_process(0)

func choose(op:String):
	if counting:
		counting = false
		events.append({"op":op})

func _process(dt:float):
	if not counting:
		return
	elapsed += dt
	var left := 60-floori(elapsed)
	if left<0:
		choose("exit_game")
	elif left!=last_second:
		last_second = left
		timer.text = Countdown.display(left)
