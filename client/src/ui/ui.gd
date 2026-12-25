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

func _ready():
	if OS.has_feature("qa_load_perf"):
		preload("panel_trace.gd").connect_to(state.view)

func screen() -> Screen:
	return window

func panels() -> Panels:
	return boards

func actions() -> Actions:
	return controls

func read_only() -> void:
	state.watching = true
	state.view.read_only()

func trace_panels() -> void:
	preload("panel_trace.gd").connect_to(state.view)

func _input(event):
	controls.observe(event)

func _unhandled_input(event):
	controls.press(event)
