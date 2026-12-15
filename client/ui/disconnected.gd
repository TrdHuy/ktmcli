extends ColorRect

const Countdown = preload("res://ui/countdown.gd")

var caption := Label.new()
var timer := Label.new()
var again := Button.new()
var leave := Button.new()
var last_second := -1
var elapsed := 0.0
var events := []
var counting := false

func _ready():
	color = Color("0c121ddf")
	hide()
	for item in [caption,timer,again,leave]:
		add_child(item)
		item.add_theme_font_size_override("font_size",26)
	for label in [caption,timer]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(760,58)
	for button in [again,leave]:
		button.size = Vector2(225,70)
	again.text = "Kết nối lại"
	leave.text = "Thoát game"
	again.pressed.connect(choose.bind("reconnect"))
	leave.pressed.connect(choose.bind("exit_game"))

func layout(view:Vector2):
	size = view
	caption.position = view/2-Vector2(380,132)
	timer.position = view/2-Vector2(380,68)
	again.position = view/2+Vector2(-248,24)
	leave.position = view/2+Vector2(23,24)

func display(phase:String):
	visible = phase in ["disconnected","reconnecting"]
	counting = phase=="disconnected"
	events.clear()
	elapsed = 0.0
	caption.text = "Mất kết nối với máy chủ" if counting else "Đang kết nối lại với máy chủ..."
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
		timer.text = "Tự thoát sau %s"%Countdown.display(left)
