extends Panel

var events := []
var rows := preload("guild_table.gd").new()
var heading := Label.new()
var castle := Button.new()
var change := Button.new()
var close := Button.new()
var popup := preload("decision_popup.gd").new()
var current := {}
var state := {}

var kit = null

func dress(next):
	kit = next
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	rows.kit = kit
	kit.write(heading,kit.TEXT,25,kit.ACCENT)
	kit.symbol(close,"chung/nut_dong",46)
	kit.button(change,"chung/nut_phu",24,kit.INK)
	kit.button(castle,"chung/nut_chinh",24)

func _ready():
	hide()
	size = Vector2(800,480)
	for node in [heading,rows,close,castle,change]:
		add_child(node)
	heading.position = Vector2(20,15)
	heading.size = Vector2(575,65)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.position = Vector2(20,95)
	rows.size = Vector2(760,285)
	close.position = Vector2(620,10)
	close.size = Vector2(160,50)
	close.text = "Đóng"
	close.pressed.connect(func():
		events.append({"op":"guild","action":"leave_land"})
		hide())
	add_child(popup)
	popup.dialog.accept.pressed.connect(apply_tax)
	popup.dialog.cancel.pressed.connect(reset)
	hidden.connect(popup.close)
	change.position = Vector2(170,408)
	change.size = Vector2(180,50)
	change.pressed.connect(edit_tax)
	castle.position = Vector2(550,408)
	castle.size = Vector2(230,50)
	castle.pressed.connect(ask)

func edit_tax():
	if not current or not state.edit or popup.dialog.visible:
		return
	castle.disabled = true
	var name_tag := "[%s]"%current[3]
	popup.ask("Thiết lập % thuế lên "+name_tag+".",1,5,1)
	popup.dialog.highlight([["%","00ff00"],[name_tag,"42e3ff"]])

func apply_tax():
	var order := popup.confirmed()
	if order:
		if visible and current and state.edit and current[8]!=1 and current[2]==order.id:
			events.append(order)
		return
	var value := popup.take()
	if not value.is_empty() and current and state.edit:
		events.append({"op":"guild","action":"tax","tax":value.to_int(),"id":current[2]})
		reset()

func ask():
	if not current or not state.edit or current[8]==1 or popup.dialog.visible:
		return
	var name_tag := "[%s]"%current[3]
	popup.confirm("Xác nhận","Thiết lập %s làm thành chính cần tiêu hao 200 vạn Bạc quỹ bang, xác nhận không?"%name_tag,
		{"op":"guild","action":"castle","id":current[2]},[[name_tag,"42e3ff"],["200 vạn Bạc","00ff00"]])

func select(index:int):
	rows.select(index)
	current = state.rows[index]
	reset()

func reset():
	popup.close()
	change.text = "Đặt thuế"
	castle.text = "Đặt thành chính"
	castle.disabled = not current or current[8]==1
	change.disabled = not current
	heading.text = "Lãnh thổ %d"%maxi(0,state.total)
	if current:
		heading.text += "    •    "+str(current[3])

func display(data:Dictionary):
	show()
	state = data
	current = {}
	rows.clear()
	change.visible = data.edit
	castle.visible = data.edit
	for row in data.rows:
		var cells := [row[3],"%d sao"%row[5],"Thuế %d%%"%row[6],"Thành chính "+("Có" if row[8]==1 else "Không")]
		var button := rows.add(cells,[262,104,156,204])
		button.pressed.connect(select.bind(rows.item_count-1))
	if rows.item_count:
		select(0)
	else:
		reset()
