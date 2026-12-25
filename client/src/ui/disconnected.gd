extends ColorRect

const Countdown = preload("res://ui/countdown.gd")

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

func decorate(sheet:Texture2D):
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
	var factor := preload("res://ui/loading_bar.gd").scale_for(view)
	frame.scale = Vector2.ONE*factor
	frame.position = (view-frame.size*factor)/2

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
	if counting:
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
