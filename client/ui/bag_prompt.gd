extends CenterContainer

var pending := {}
var message := Label.new()
var popup := preload("res://ui/number_popup.gd").new()
var panel := PanelContainer.new()
var ok := Button.new()
var cancel := Button.new()

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	add_child(popup)
	popup.dialog.cancel.pressed.connect(hide)
	hidden.connect(popup.close)
	panel.custom_minimum_size = Vector2(456,180)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("151c21")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(message)
	message.custom_minimum_size.y = 44
	var actions := HBoxContainer.new()
	column.add_child(actions)
	ok.text = "Đồng ý"
	cancel.text = "Hủy"
	cancel.pressed.connect(hide)
	for button in [ok,cancel]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		actions.add_child(button)

func ask(intent:Dictionary,title:String):
	pending = intent
	message.text = title
	popup.close()
	panel.visible = intent.action!="split"
	show()
	if intent.action=="split":
		popup.ask(title,1,intent.item.count-1,1)

func result() -> Dictionary:
	if not visible or not pending:
		return {}
	var next := pending.duplicate()
	next.confirmed = true
	if next.action=="split":
		var amount := popup.take()
		if amount.is_empty():
			return {}
		next.amount = amount.to_int()
	hide()
	return next
