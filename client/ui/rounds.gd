extends Panel

var events := []
var cells := ItemList.new()
var prize := Label.new()
var confirm := ConfirmationDialog.new()
var actions := {}
var stage := -1
var pool := []

func _ready():
	hide()
	size = Vector2(900,540)
	add_child(cells)
	cells.position = Vector2(24,74)
	cells.size = Vector2(850,290)
	cells.max_columns = 4
	cells.fixed_column_width = 198
	var close := Button.new()
	add_child(close)
	close.text = "Đóng"
	close.position = Vector2(756,12)
	close.size = Vector2(118,48)
	close.pressed.connect(hide)
	add_child(prize)
	prize.position = Vector2(24,380)
	prize.size = Vector2(850,50)
	prize.clip_text = true
	for i in 5:
		var code:int = [0,2,3,4,-1][i]
		var button := Button.new()
		add_child(button)
		button.position = Vector2(24+170*i,454)
		button.size = Vector2(160,58)
		button.text = ["Nhận thưởng","Đổi tiền","Thử lại","Vòng tiếp","Thoát"][i]
		button.pressed.connect(choose.bind(code))
		actions[code] = button
	add_child(confirm)
	confirm.title = "Thông báo"
	confirm.dialog_text = "Xác nhận thoát khỏi Du Long Các?"
	confirm.ok_button_text = "Đồng ý"
	confirm.cancel_button_text = "Hủy"
	confirm.confirmed.connect(leave)

func leave():
	if visible and stage==2:
		events.append({"op":"rounds","action":-1})

func choose(code:int):
	if not visible or actions[code].disabled:
		return
	if code==-1:
		confirm.popup_centered()
	else:
		events.append({"op":"rounds","action":stage if code==0 else code})

func display(data:Dictionary,items:Dictionary):
	if data.step!=0 and not visible:
		return
	stage = data.step
	prize.text = ""
	confirm.hide()
	match stage:
		0:
			show()
			pool.clear()
			cells.clear()
			for pair in data.rows:
				if items.has(str(pair[0])) and pool.size()<20:
					pool.append(pair)
					cells.add_item("%s × %d"%[items[str(pair[0])].Name,pair[1]])
			while cells.item_count<20:
				cells.add_item("—")
		1:
			if items.has(str(data.row[0])):
				prize.text = "%s × %d     Đổi tiền %d"%[items[str(data.row[0])].Name,data.row[1],data.coins]
				var index := pool.find(data.row)
				if data.remove and index>=0:
					pool[index] = []
					cells.set_item_text(index,"—")
		2:
			pass
		_:
			hide()
			return
	for code in actions:
		actions[code].disabled = not (code in [[0],[0,2],[3,4,-1]][stage])
