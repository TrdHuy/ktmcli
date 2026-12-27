extends Panel

const Spans = preload("name_spans.gd")
const Table = preload("guild_table.gd")
var heading := Label.new()
var rows := Table.new()
var vote := Button.new()
var previous := Button.new()
var forward := Button.new()
var offices := Button.new()
var close := Button.new()
var detail := Label.new()
var school := Label.new()
var selected := {}
var events := []
var view := {}
var factions := {}

var kit = null

func dress(next):
	kit = next
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	rows.kit = kit
	kit.write(heading,kit.TEXT,23,kit.ACCENT)
	kit.write(detail,kit.TEXT,23)
	kit.write(school,kit.TEXT,23)
	kit.symbol(close,"chung/nut_dong",46)
	for button in [previous,forward,offices]:
		kit.button(button,"chung/nut_phu",21,kit.INK)
	kit.button(vote,"chung/nut_chinh",23)

func _ready():
	hide()
	size = Vector2(800,480)
	for node in [heading,rows,detail,school]:
		add_child(node)
	heading.position = Vector2(18,13)
	heading.size = Vector2(590,54)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.position = Vector2(18,75)
	detail.position = Vector2(18,350)
	detail.size = Vector2(515,40)
	detail.clip_text = true
	school.position = Vector2(545,350)
	for entry in [[close,"Đóng",620,12],[previous,"Trang trước",18,406],[forward,"Trang sau",620,406],
			[vote,"Bỏ phiếu",315,406],[offices,"Quan hàm",315,406]]:
		add_child(entry[0])
		entry[0].text = entry[1]
		entry[0].position = Vector2(entry[2],entry[3])
		entry[0].size = Vector2(158,52)
	close.pressed.connect(func():
		events.append({"op":"guild","action":"leave_board"})
		hide())
	offices.pressed.connect(func():
		events.append({"op":"guild","action":"offices"})
		hide())
	previous.pressed.connect(page.bind(-1))
	forward.pressed.connect(page.bind(1))
	vote.pressed.connect(submit)

func submit():
	if visible and not vote.disabled and view.mode=="vote" and selected:
		events.append({"op":"guild","action":"ballot","id":selected[1]})

func page(delta:int):
	var button := previous if delta<0 else forward
	if not visible or not button.visible or button.disabled:
		return
	button.disabled = true
	events.append({"op":"guild","action":view.mode,"page":view.page+delta})

func choose(index:int):
	rows.select(index)
	selected = view.rows[index]
	var faction := Table.faction(selected,factions)
	detail.text = "Hạng %d     %s     Cấp %d     %d phiếu"%[selected[14],Spans.plain(selected[2]),selected[5],selected[13]]
	school.text = faction.name
	school.add_theme_color_override("font_color",kit.tone(faction.color) if kit else faction.color)
	vote.disabled = view.data[4]!=null and view.data[4]!=""

func display(state:Dictionary,schools:Dictionary={}):
	view = state
	factions = schools
	selected = {}
	show()
	rows.clear()
	var data:Dictionary = state.data
	previous.visible = state.mode!="offices"
	forward.visible = previous.visible
	previous.disabled = state.page<=1
	forward.disabled = state.page>=state.total
	offices.visible = state.mode=="shares"
	vote.visible = state.mode=="vote"
	vote.disabled = true
	rows.size = Vector2(765,257 if vote.visible else 304)
	detail.text = ""
	school.text = ""
	match state.mode:
		"vote":
			heading.text = "Tuần %d    %s - %s    %d/%d"%[data[1],data[2] if data[2] else "",data[3] if data[3] else "",state.page,state.total]
			if data[4]:
				heading.text += "    Đã chọn "+Spans.plain(data[4])
			for row in state.rows:
				var button := rows.add([row[14],row[2],row[9],"%d phiếu"%row[13]],[80,260,260,135])
				button.pressed.connect(choose.bind(rows.item_count-1))
			if rows.item_count:
				choose(0)
		"shares":
			heading.text = "Cổ tức    %d/%d"%[state.page,state.total]
			for row in state.rows:
				var share := str(int(row[7]*100)/100.0).trim_suffix(".0")+"%"
				rows.add([row[1],row[8],row[4],Table.rank_name(row[9]),share],[60,210,190,170,100],{},false)
		"offices":
			heading.text = "Quan hàm    Cấp %d"%maxi(0,data[1])
			for row in state.rows:
				rows.add([row[2],row[3],row[4]],[260,240,235],{},false)
