extends Range

# Keep the displayed value until the caller accepts the separate number prompt.
var button := Button.new()
var popup := preload("res://ui/number_popup.gd").new()
var dialog = popup.dialog

func _ready():
	step = 1
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	add_child(popup)
	hidden.connect(close)
	value_changed.connect(func(_value): refresh())
	refresh()

func refresh():
	button.text = str(int(value))

func ask(label:String,minimum:int,maximum:int,initial:int):
	if is_visible_in_tree():
		popup.ask(label,minimum,maximum,initial)

func take() -> String:
	return popup.take()

func close():
	popup.close()
