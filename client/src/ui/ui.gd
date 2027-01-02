# File lắp ráp của ui: view.gd giữ mọi Control, ba cửa bọc lại nó và dùng chung ui_state.gd.
extends "contract/ui.gd"

var state = preload("ui_state.gd").new()
var profile = preload("profile_panel.gd").new(state)
var dialogs = preload("dialog_queue.gd").new(state)
var window = preload("screen.gd").new(state,profile,dialogs)
var boards = preload("panels.gd").new(state,profile,dialogs)
var controls = preload("actions.gd").new(state,profile)

func _init():
	add_child(state.view)
	state.view.clicks.follow(state.view.layers)
	for part in [state.view.bottom,state.view.auto_panel.launch]:
		part.lit.connect(state.view.clicks.glow)
	state.view.notifications.appeared.connect(state.view.clicks.bloom.turn.bind(false,"thong_bao"))
	state.view.clicks.bloom.landed.connect(result.bind(state.view.clicks.table.hien.con_dau.am))
	state.view.rewards.began.connect(result.bind(state.view.clicks.table.nut.thuong.am))
	state.view.team.mini.fulfilled.connect(result.bind(preload("motion_table.gd").FULFILLED))
	state.view.settings.felt.connect(feel)

func screen() -> Screen:
	return window

# Tiếng của một kết quả. Đang xem bot thì im: đó là việc của bot.
func result(sound:String):
	if not state.watching:
		state.view.clicks.say(sound)

func panels() -> Panels:
	return boards

func actions() -> Actions:
	return controls

func read_only() -> void:
	state.spectator = true
	state.watching = true

func feel(vibration:bool,calm:bool) -> void:
	state.vibration = vibration
	state.calm = calm
	state.view.calm(calm)
	state.view.settings.feel(vibration,calm)

func trace_panels() -> void:
	preload("panel_trace.gd").connect_to(state.view)

func _input(event):
	controls.observe(event)

func _unhandled_input(event):
	controls.press(event)
