extends Panel

var events := []
var cells := []
var begin := Button.new()
var claim := Button.new()
var method := OptionButton.new()
var history := ItemList.new()
var award := Label.new()

func _ready():
	hide()
	size = Vector2(1000,580)
	var close := Button.new()
	for row in [[close,842,12,135,50],[method,24,12,228,50],[begin,290,503,175,54],
			[claim,485,503,175,54],[history,774,80,200,388],[award,278,12,546,50]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	for caption in ["Đồng","Đồng khóa","Vật phẩm"]:
		method.add_item(caption)
	close.text = "Đóng"
	close.pressed.connect(hide)
	begin.text = "Rút thăm"
	claim.text = "Nhận thưởng"
	begin.pressed.connect(request.bind(1))
	claim.pressed.connect(request.bind(2))
	award.clip_text = true
	for i in 28:
		var label := Label.new()
		label.clip_text = true
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(24+(i%7)*106,90+floori(i/7.0)*97)
		label.size = Vector2(102,83)
		add_child(label)
		cells.append(label)

func request(action:int):
	events.append({"op":"draw","action":action,"method":method.selected+1})

func display(state:Dictionary,opening:bool=false):
	if opening:
		show()
		method.select(0)
		history.clear()
		for i in cells.size():
			var row:Dictionary = state.rows[i]
			cells[i].text = "%s\n× %d"%[row.name,row.qty]
			cells[i].tooltip_text = row.name
	for i in cells.size():
		cells[i].modulate = Color("ffcf68") if i==state.index else Color("999999")
	begin.disabled = not state.begin
	claim.disabled = not state.claim
	method.disabled = not state.choices
	if not state.running and state.index>=0:
		var prize:Dictionary = state.rows[state.index]
		award.text = "%s × %d"%[prize.name,prize.qty]
	else:
		award.text = "Mỗi lượt quay tiêu hao 1000 Đồng"
	while history.item_count<state.history.size():
		var row:Dictionary = state.history[history.item_count]
		history.add_item("%s × %d"%[row.name,row.qty])
