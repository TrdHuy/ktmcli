extends Button

var graphic := Button.new()
var held := false
var outside := false
var tween:Tween

func _ready():
	flat = true
	graphic.text = "Đóng"
	graphic.focus_mode = Control.FOCUS_NONE
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(graphic)
	resized.connect(center)
	center()
	button_down.connect(hold)
	button_up.connect(release)
	mouse_exited.connect(exit_pointer)
	mouse_entered.connect(enter_pointer)
	visibility_changed.connect(reset)

func center():
	graphic.pivot_offset = size/2

func hold():
	held = true
	outside = false
	refresh()

func release():
	held = false
	refresh()

func exit_pointer():
	outside = true
	refresh()

func enter_pointer():
	outside = false
	refresh()

func refresh():
	if tween:
		tween.kill()
	var pressed_now := held and not outside
	graphic.set_pressed_no_signal(pressed_now)
	tween = create_tween().set_ignore_time_scale(true)
	tween.tween_property(graphic,"scale",Vector2.ONE*(0.9 if pressed_now else 1.0),0.06)

func reset():
	if tween:
		tween.kill()
	held = false
	outside = false
	graphic.set_pressed_no_signal(false)
	graphic.scale = Vector2.ONE

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset()

func _input(event):
	if held and event.is_action_pressed("ui_cancel"):
		reset()
