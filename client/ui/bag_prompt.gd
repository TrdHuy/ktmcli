extends CenterContainer

const CHANNELS := {5:"Lân cận",6:"Môn phái",2:"Bang hội",8:"Thế giới"}
var pending := {}
var message := Label.new()
var amount := SpinBox.new()
var channel := OptionButton.new()
var content := LineEdit.new()
var ok := Button.new()
var cancel := Button.new()
var recipient := ""
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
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
	for child in [message,amount,channel,content]:
		column.add_child(child)
		child.custom_minimum_size.y = 44
	var actions := HBoxContainer.new()
	column.add_child(actions)
	ok.text = "Đồng ý"
	cancel.text = "Hủy"
	cancel.pressed.connect(hide)
	for button in [ok,cancel]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		actions.add_child(button)

func ask(intent:Dictionary,title:String,whisper:String):
	pending = intent
	message.text = title
	amount.visible = intent.action=="split"
	channel.visible = intent.action=="share"
	content.visible = channel.visible
	if intent.action=="split":
		amount.min_value = 1
		amount.max_value = intent.item.count-1
		amount.value = 1
	elif intent.action=="share":
		recipient = whisper
		channel.clear()
		for id in CHANNELS:
			channel.add_item(CHANNELS[id],id)
		if recipient:
			channel.add_item("Mật - [%s]"%recipient,7)
		channel.select(0)
		content.clear()
	show()

func result() -> Dictionary:
	if not visible or not pending:
		return {}
	var next := pending.duplicate()
	next.confirmed = true
	if next.action=="split":
		if amount.get_line_edit().has_focus():
			amount.apply()
		next.amount = int(amount.value)
	elif next.action=="share":
		next.content = tags.sub(content.text,"",true)
		if next.content.is_empty():
			message.text = "Hãy nhập vào nội dung quảng bá!"
			return {}
		next.channel = channel.get_selected_id()
		next.to = recipient if next.channel==7 else ""
	hide()
	return next
