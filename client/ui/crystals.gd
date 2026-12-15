extends Panel

var submit := Button.new()
var events := []
var bag := ItemList.new()
var slots := ItemList.new()
var toggle := CheckButton.new()
var estimate := Label.new()
var details := Label.new()
var move := Button.new()
var choice := {}

func _ready():
	hide()
	size = Vector2(900,554)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(hide)
	submit.text = "Ghép Huyền Tinh"
	submit.pressed.connect(func():events.append({"op":"crystals","action":"combine"}))
	toggle.text = "Bạc khóa"
	toggle.toggled.connect(func(value):events.append({"op":"crystals","action":"payment","bound":value}))
	for row in [[bag,20,72,414,240],[slots,454,72,424,240],[toggle,20,10,210,50],[close,750,10,128,50],
			[details,20,324,565,57],[move,650,324,228,50],[estimate,20,391,580,141],[submit,650,454,228,64]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	bag.item_selected.connect(select.bind(false))
	slots.item_selected.connect(select.bind(true))
	move.pressed.connect(func():
		if choice:
			events.append(choice))

func select(index:int,remove:bool):
	var list:ItemList = slots if remove else bag
	details.text = list.get_item_text(index)
	move.text = "Tháo xuống" if remove else "Đặt lên"
	move.visible = list.get_item_metadata(index)!=null
	choice = {"op":"crystals","action":"remove" if remove else "add","id":list.get_item_metadata(index)}

func display(data:Dictionary):
	show()
	details.text = ""
	choice = {}
	move.hide()
	toggle.visible = not data.mode
	submit.text = "Tách Huyền Tinh" if data.mode else "Ghép Huyền Tinh"
	if data.mode==50138:
		submit.text = "Luyện hóa"
	toggle.set_pressed_no_signal(data.bound)
	estimate.text = data.text
	for list in [bag,slots]:
		list.clear()
		for item in (data.bag if list==bag else data.slots):
			var i:int = list.add_item(item[0])
			list.set_item_metadata(i,item[1])
