extends Control

var launch := Button.new()
var panel := Panel.new()
var tabs := HBoxContainer.new()
var list := ItemList.new()
var points := Label.new()
var more := Button.new()
var less := Button.new()
var apply := Button.new()
var prompt := ConfirmationDialog.new()
var rows := []
var events := []
var pending := {}

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(410,130)
	launch.size = Vector2(126,45)
	launch.text = "Kỹ năng"
	launch.pressed.connect(emit.bind("open"))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(900,490)
	add_child(prompt)
	prompt.title = "Xác nhận"
	prompt.ok_button_text = "Đồng ý"
	prompt.cancel_button_text = "Hủy"
	prompt.confirmed.connect(func():events.append(pending))
	prompt.canceled.connect(func():pending = {})
	for node in [tabs,points,list]:
		panel.add_child(node)
	tabs.position = Vector2(20,17)
	tabs.size = Vector2(380,48)
	points.position = Vector2(399,26)
	list.position = Vector2(20,80)
	list.size = Vector2(860,300)
	list.item_selected.connect(select)
	for row in [[Button.new(),"Gán phím",550,17,"keys"],[Button.new(),"Đóng",720,17,"close"],
			[less,"−",20,404,"less"],[more,"+",190,404,"more"],[apply,"Đồng ý",710,404,"save"]]:
		var button:Button = row[0]
		panel.add_child(button)
		button.text = row[1]
		button.position = Vector2(row[2],row[3])
		button.size = Vector2(155,56)
		button.pressed.connect(emit.bind(row[4]))

func emit(action:String,value:=-1):
	if value==-1 and list.is_anything_selected():
		value = list.get_selected_items()[0]
	events.append({"op":"tree","action":action,"index":value})

func ask(intent:Dictionary,message:String,original:int):
	mark(original)
	pending = intent.duplicate()
	pending.confirmed = true
	prompt.dialog_text = message
	prompt.popup_centered()

func select(index:int):
	more.disabled = index<0 or not rows[index].more
	less.disabled = index<0 or not rows[index].less

func display(data:Dictionary,index:=-1):
	panel.show()
	for child in tabs.get_children():
		tabs.remove_child(child)
		child.queue_free()
	for title in data.names:
		var button := Button.new()
		button.custom_minimum_size = Vector2(120,48)
		button.text = title
		button.pressed.connect(emit.bind("tab",tabs.get_child_count()))
		tabs.add_child(button)
	mark(data.selected)
	points.text = "Điểm còn lại %d"%data.remaining
	apply.disabled = not data.changed
	rows = data.rows
	list.clear()
	for row in rows:
		var bonus := " (+%d)"%row.bonus if row.bonus>0 else ""
		list.add_item("%s     •     Cấp %d%s"%[row.name,row.level,bonus])
	if rows:
		index = clampi(index,0,rows.size()-1)
		list.select(index)
		list.ensure_current_is_visible()
	else:
		index = -1
	select(index)

func mark(index:int):
	for i in tabs.get_child_count():
		tabs.get_child(i).disabled = i==index
