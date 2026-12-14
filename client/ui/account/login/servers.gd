extends ColorRect

const GOLD := Color("ffdf92")
const STATUS := {"Tốt":Color("00ff00"),"Bận":Color("ffa333"),"Đầy":Color("ff2e2e")}
var group := OptionButton.new()
var list := VBoxContainer.new()
var back := Button.new()
var events := []
var groups := []
var previous := {}

func _ready():
	color = Color("121a22fa")
	size = Vector2(650,500)
	hide()
	for item in [group,list,back]:
		add_child(item)
	group.position = Vector2(20,18)
	group.size = Vector2(420,48)
	group.item_selected.connect(show_group)
	list.position = Vector2(20,82)
	list.size = Vector2(610,390)
	back.text = "Quay lại"
	back.position = Vector2(478,18)
	back.size = Vector2(150,48)
	back.pressed.connect(cancel)

func cancel():
	events.append({"op":"back_login"})

func open(data:Dictionary):
	groups = data.servers
	group.clear()
	previous = {}
	for entry in groups:
		group.add_item(entry.title)
	show()
	if data.recent>=0:
		for i in range(1,groups.size()):
			for row in groups[i].rows:
				if row.id==data.recent:
					previous = row
					show_recent()
					return
	show_group(0)

func reset():
	for item in list.get_children():
		list.remove_child(item)
		item.queue_free()

func add_line(text:String,height:float,tint:Color):
	var caption := Label.new()
	caption.custom_minimum_size = Vector2(610,height)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.clip_text = true
	caption.text = text
	caption.add_theme_color_override("font_color",tint)
	caption.add_theme_font_size_override("font_size",24)
	list.add_child(caption)

func add_button(text:String,height:float,id:int,tint:Color=Color.WHITE):
	var button := Button.new()
	button.custom_minimum_size = Vector2(610,height)
	button.clip_text = true
	button.text = text
	button.add_theme_color_override("font_color",tint)
	button.add_theme_font_size_override("font_size",18)
	if id<0:
		button.pressed.connect(show_group.bind(0))
	else:
		button.pressed.connect(choose.bind(id))
	list.add_child(button)

func show_recent():
	reset()
	group.hide()
	add_line(previous.name,88,GOLD)
	add_line("Trạng thái: "+previous.status,64,STATUS.get(previous.status,Color("adadad")))
	add_button("Chơi ngay",58,previous.id,GOLD)
	add_button("Chọn máy chủ",58,-1)

func show_group(index:int):
	reset()
	group.show()
	if index<0 or index>=groups.size():
		return
	group.select(index)
	for row in groups[index].rows:
		var title := "%s    %s    %s"%[row.name,row.status,row.message]
		add_button(title,35,row.id,STATUS.get(row.status,Color("adadad")))

func choose(id:int):
	events.append({"op":"server","id":id})

func drain() -> Array:
	var result := events
	events = []
	return result
