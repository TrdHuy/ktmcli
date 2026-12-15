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
	build_stages()
	for i in 22:
		var label := Label.new()
		label.text = str(i+1)
		label.position = Vector2(26+i%6*44,90+floori(i/6.0)*50)
		label.size = Vector2(40,36)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var light := ColorRect.new()
		light.color = Color("b77e2a")
		light.position = label.position
		light.size = label.size
		light.modulate.a = 0
		panel.add_child(light)
		highlights.append(light)
		flashes.append(null)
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
	highlight(data.pos,data.get("turning",false))
	labels = data.get("stages",[])
	current = data.stage
	rates = data.get("rates",{})
	refresh_stages(bet.selected)
	status.text = "Vỏ sò %d    Tích lũy %d    Tầng %d"%[data.owned,data.storage,data.stage+1]
	award.text = data.reward
	while history.item_count<data.history.size():
		history.add_item(data.history[history.item_count])

var highlights := []
var flashes := []
var prizes := []
var labels := []
var rates := {}
var current := -1

func build_stages():
	for i in 6:
		var line := Label.new()
		line.position = Vector2(300,79+i*35)
		line.size = Vector2(302,33)
		line.clip_text = true
		panel.add_child(line)
		prizes.append(line)
	bet.item_selected.connect(refresh_stages)

func refresh_stages(_index:int):
	var quantity:int = rates.get("Bet_%d"%bet.get_selected_id(),1)
	for i in prizes.size():
		var line:Label = prizes[i]
		line.visible = i<labels.size()
		if line.visible:
			line.text = "%s%s x%d"%["▶ " if i==current else "",labels[i],quantity]
			line.modulate = Color("ffcf68") if i==current else Color.WHITE

func highlight(index:int,turning:bool):
	for i in cells.size():
		var chosen := i==index and not turning
		cells[i].modulate = Color("ffcf68") if chosen else Color("eeeeee")
		var light:ColorRect = highlights[i]
		if not turning or i==index:
			if flashes[i]!=null and flashes[i].is_valid():
				flashes[i].kill()
			light.modulate.a = 0.6 if chosen else 0.0
		if i==index and turning:
			light.modulate.a = 1
			flashes[i] = light.create_tween()
			flashes[i].tween_property(light,"modulate:a",0.0,0.5)
