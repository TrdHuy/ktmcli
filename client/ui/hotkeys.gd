extends Panel

var events := []
var buttons := []
var list := ItemList.new()
var group := []
var selected := 0
var options := []
var caption := Label.new()

func _ready():
	hide()
	size = Vector2(830,460)
	for i in 6:
		var button := Button.new()
		button.position = Vector2(16,16+i*60)
		button.size = Vector2(365,52)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(button)
		buttons.append(button)
		button.pressed.connect(show_group.bind(i))
	add_child(caption)
	caption.position = Vector2(400,26)
	add_child(list)
	list.position = Vector2(396,66)
	list.size = Vector2(418,299)
	list.item_selected.connect(pick)
	for i in 2:
		var action := Button.new()
		action.position = Vector2(16+597*i,386)
		action.size = Vector2(200,54)
		action.text = "Đặt lại" if i==0 else "Đóng"
		add_child(action)
		if i==1:
			action.pressed.connect(hide)
		else:
			action.pressed.connect(reset)

func open(data:Dictionary,index:int):
	options = data.groups
	for i in 6:
		var prefix:String = ["Đánh chính","Ô 1","Ô 2","Ô 3","Ô 4","Vòng sáng"][i]
		buttons[i].text = "%s • %s"%[prefix,data.names[i]]
	show_group(index)
	show()

func show_group(index:int):
	selected = index
	var kind := 0 if index==0 else (2 if index==5 else 1)
	group = options[kind]
	list.clear()
	caption.text = ["Kỹ năng đánh","Kỹ năng hỗ trợ","Kỹ năng vòng sáng"][kind]
	for entry in group:
		list.add_item(entry.name)

func pick(index:int):
	events.append({"op":"hotkey","index":selected,"id":group[index].id})

func reset():
	events.append({"op":"hotkey","index":-1,"id":-1})
