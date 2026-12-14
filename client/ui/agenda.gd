extends Control

var open := Button.new()
var panel := Panel.new()
var days := HBoxContainer.new()
var list := VBoxContainer.new()
var events := []
var feedback := Label.new()
var scroll := ScrollContainer.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	open.text = "Hoạt động"
	open.position = Vector2(412,116)
	open.size = Vector2(122,45)
	open.pressed.connect(select.bind(0))
	add_child(open)
	add_child(panel)
	panel.hide()
	panel.size = Vector2(1000,560)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	panel.add_child(close)
	close.size = Vector2(108,51)
	close.position = Vector2(860,21)
	panel.add_child(days)
	days.position = Vector2(28,21)
	var group := ButtonGroup.new()
	for day in range(2,9):
		var button := Button.new()
		button.text = "Chủ nhật" if day==8 else "Thứ %d"%day
		button.custom_minimum_size = Vector2(111,51)
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(select.bind(day))
		days.add_child(button)
	panel.add_child(scroll)
	scroll.position = Vector2(24,94)
	scroll.size = Vector2(952,380)
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(feedback)
	feedback.position = Vector2(24,485)
	feedback.size = Vector2(952,62)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_color_override("font_color",Color("ffdc88"))

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func select(day:int):
	events.append({"op":"agenda","day":day})

func join(row:Dictionary):
	if not row.tip.is_empty():
		feedback.text = row.tip
	else:
		panel.hide()
		events.append({"op":"world_travel","destination":row.map,"npc":row.npc})

func show_day(data:Dictionary):
	panel.show()
	feedback.text = ""
	days.get_child(data.day-2).button_pressed = true
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	scroll.scroll_vertical = 0
	for entry in data.entries:
		var row := HBoxContainer.new()
		list.add_child(row)
		for part in [[entry.name,246],[entry.time,150],["Yêu cầu cấp %d"%entry.level,154],[entry.rewards,220]]:
			var text := Label.new()
			text.text = part[0]
			text.custom_minimum_size = Vector2(part[1],60)
			text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			text.clip_text = true
			text.tooltip_text = text.text
			if row.get_child_count()==2 and entry.level>data.level:
				text.add_theme_color_override("font_color",Color("ff6868"))
			row.add_child(text)
		var button := Button.new()
		button.custom_minimum_size = Vector2(132,54)
		button.text = ["Tham gia","Đang mở","Đã kết thúc","Chưa mở"][entry.state]
		button.disabled = entry.state!=0
		button.pressed.connect(join.bind(entry))
		row.add_child(button)
