extends Control

var launch := Button.new()
var panel := Panel.new()
var bet := OptionButton.new()
var status := Label.new()
var award := Label.new()
var actions := []
var cells := []
var history := ItemList.new()
var events := []

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(800,180)
	launch.size = Vector2(126,45)
	launch.text = "Vỏ sò"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.size = Vector2(880,470)
	panel.hide()
	var close := Button.new()
	for row in [[close,730,15,125,48],[bet,20,392,164,54],[status,22,15,686,48],
			[award,22,292,570,78],[history,610,90,245,266]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	for amount in [2,10,50]:
		bet.add_item("%d vỏ sò"%amount,amount)
	actions.append(bet)
	for i in 3:
		var button := Button.new()
		button.text = ["Bắt đầu","Nhận thưởng","Đổi vỏ sò"][i]
		panel.add_child(button)
		button.position = Vector2(204+i*220,392)
		button.size = Vector2(203,54)
		button.pressed.connect(request.bind(i+1))
		actions.append(button)
	for i in 22:
		var label := Label.new()
		label.text = str(i+1)
		label.position = Vector2(26+i%6*94,90+floori(i/6.0)*50)
		panel.add_child(label)
		cells.append(label)

func request(action:int):
	events.append({"op":"shells","action":action,"bet":bet.get_selected_id()})

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func display(data:Dictionary,opening:bool):
	if opening:
		panel.show()
		history.clear()
		bet.select(bet.get_item_index(data.bet))
	for i in 4:
		actions[i].disabled = not data.enabled[i]
	for i in cells.size():
		cells[i].modulate = Color("ffcf68") if i==data.pos else Color("aaaaaa")
	status.text = "Vỏ sò %d    Tích lũy %d    Tầng %d"%[data.owned,data.storage,data.stage+1]
	award.text = data.reward
	while history.item_count<data.history.size():
		history.add_item(data.history[history.item_count])
