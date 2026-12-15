extends Panel

var events := []
var rows := ItemList.new()
var heading := Label.new()
var castle := Button.new()
var change := Button.new()
var tax := SpinBox.new()
var current := {}
var editing := false

func _ready():
	hide()
	size = Vector2(800,480)
	var close := Button.new()
	for node in [heading,rows,close,castle,change,tax]:
		add_child(node)
	heading.position = Vector2(20,15)
	heading.size = Vector2(575,65)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.position = Vector2(20,95)
	rows.size = Vector2(760,285)
	rows.item_selected.connect(select)
	close.position = Vector2(620,10)
	close.size = Vector2(160,50)
	close.text = "Đóng"
	close.pressed.connect(func():
		events.append({"op":"guild","action":"leave_land"})
		hide())
	tax.position = Vector2(20,408)
	tax.size = Vector2(135,50)
	tax.min_value = 1
	tax.max_value = 5
	tax.suffix = "%"
	change.position = Vector2(170,408)
	change.size = Vector2(180,50)
	change.text = "Đặt thuế"
	change.pressed.connect(func(): events.append({"op":"guild","action":"tax","tax":int(tax.value),"id":current[2]}))
	castle.position = Vector2(550,408)
	castle.size = Vector2(230,50)
	castle.pressed.connect(ask)

func ask():
	if not editing:
		heading.text = "Thiết lập [%s] làm thành chính cần tiêu hao 200 vạn Bạc quỹ bang, xác nhận không?"%current[3]
		castle.text = "Xác nhận"
		editing = true
		return
	events.append({"op":"guild","action":"castle","id":current[2],"confirmed":true})
	select(rows.get_selected_items()[0])

func select(index:int):
	editing = false
	current = rows.get_item_metadata(index)
	heading.text = "Lãnh thổ %d    •    %s"%[rows.item_count,current[3]]
	castle.text = "Đặt thành chính"
	castle.disabled = current[8]==1
	tax.value = current[6]

func display(data:Dictionary):
	show()
	rows.clear()
	heading.text = "Lãnh thổ %d"%data.total
	for node in [change,tax,castle]:
		node.visible = data.edit and not data.rows.is_empty()
	for row in data.rows:
		var entry := rows.add_item("%s    %d sao    Thuế %d%%    Thành chính %s"%[row[3],row[5],row[6],"Có" if row[8]==1 else "Không"])
		rows.set_item_metadata(entry,row)
	if rows.item_count:
		rows.select(0)
		select(0)
