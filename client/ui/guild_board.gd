extends Panel

var heading := Label.new()
var rows := ItemList.new()
var vote := Button.new()
var previous := Button.new()
var forward := Button.new()
var events := []
var view := {}

func _ready():
	hide()
	size = Vector2(800,480)
	add_child(heading)
	heading.position = Vector2(18,21)
	add_child(rows)
	rows.position = Vector2(18,75)
	rows.size = Vector2(765,304)
	var close := Button.new()
	for entry in [[close,"Đóng",620,12],[previous,"Trang trước",18,406],[forward,"Trang sau",620,406],[vote,"Bình chọn",315,406]]:
		add_child(entry[0])
		entry[0].text = entry[1]
		entry[0].position = Vector2(entry[2],entry[3])
		entry[0].size = Vector2(158,52)
	close.pressed.connect(func():
		events.append({"op":"guild","action":"leave_board"})
		hide())
	previous.pressed.connect(page.bind(-1))
	forward.pressed.connect(page.bind(1))
	vote.pressed.connect(submit)

func submit():
	if not vote.disabled and view.mode=="vote" and rows.is_anything_selected():
		events.append({"op":"guild","action":"ballot","id":view.rows[rows.get_selected_items()[0]][1]})

func page(delta:int):
	events.append({"op":"guild","action":view.mode,"page":view.page+delta})

func display(state:Dictionary):
	view = state
	show()
	rows.clear()
	var data:Dictionary = state.data
	previous.visible = state.mode!="offices"
	forward.visible = previous.visible
	previous.disabled = state.page<=1
	forward.disabled = state.page>=state.total
	vote.visible = state.mode=="vote"
	vote.disabled = not vote.visible or state.rows.is_empty() or (data.get(4)!=null and data.get(4)!="")
	match state.mode:
		"vote":
			heading.text = "Tuần %d    %s – %s    %d/%d"%[data[1],data[2],data[3],state.page,state.total]
			if data[4]:
				heading.text += "    Đã chọn "+data[4]
			for row in state.rows:
				rows.add_item("%d    %s    %s    Cấp %d    %d phiếu"%[row[14],row[2],row[9],row[5],row[13]])
			if rows.item_count:
				rows.select(0)
		"shares":
			heading.text = "Cổ tức    %d/%d"%[state.page,state.total]
			for row in state.rows:
				var ranks := preload("res://ui/guild_members.gd").RANK
				var rank:String = ranks[row[9]] if row[9]>=0 and row[9]<ranks.size() else "Không rõ"
				rows.add_item("%d    %s    %s    %s    %s%%"%[row[1],row[8],row[4],rank,str(int(row[7]*100)/100.0)])
		"offices":
			heading.text = "Quan hàm    Hạng bang %d"%data[1]
			for row in state.rows:
				rows.add_item("%s    %s    %s"%[row[2],row[3],row[4]])
