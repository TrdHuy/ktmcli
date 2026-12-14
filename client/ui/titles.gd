extends Panel

var events := []
var list := ItemList.new()
var detail := Label.new()
var apply := Button.new()
var known := []
var current := -1
var selected := -1
var data := {}

func _ready():
	size = Vector2(638,465)
	hide()
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(hide)
	apply.text = "Đặt danh hiệu"
	apply.pressed.connect(send)
	apply.disabled = true
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for row in [[list,18,70,602,203],[detail,18,286,601,100],[apply,388,395,232,49],[close,500,10,114,48]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	list.item_selected.connect(select)

func update_list(ids,active:int,records:Dictionary):
	var values:Array = ids if ids is Array else []
	if current==active and known==values and data:
		return
	current = active
	known = values.duplicate()
	data = records
	list.clear()
	var next := -1
	for id in values:
		var title:Dictionary = records.get(str(id),{})
		if title:
			var index := list.add_item(("✓ " if id==active else "")+title.Text)
			list.set_item_metadata(index,id)
			if id==selected:
				next = index
	apply.visible = list.item_count>0
	if next<0:
		selected = -1
		detail.text = ""
		apply.disabled = true
	else:
		list.select(next)
		select(next)

func select(index:int):
	selected = list.get_item_metadata(index)
	detail.text = data[str(selected)].Description
	apply.disabled = selected==current

func send():
	if selected!=-1 and selected!=current and not apply.disabled:
		apply.disabled = true
		events.append({"op":"title","id":selected})
