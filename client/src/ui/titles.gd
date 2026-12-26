extends Panel

var events := []
var list := ItemList.new()
var detail := Label.new()
var apply := Button.new()
# Chế độ khán giả: chỉ xem danh hiệu.
var locked := false
var known := []
var current := -1
var selected := -1
var data := {}
var pending := -1
# Bảng dựng từ prefab (role_window.gd). Khi có, danh sách ở đây bị ẩn và chỉ giữ trạng thái.
var window:Control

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

# Unity recreates the role panel on close, but keeps the tab while switching views.
func reset():
	hide()
	known.clear()
	current = -1
	selected = -1
	pending = -1
	data = {}
	list.clear()
	detail.text = ""
	apply.visible = false
	apply.disabled = true
	mirror()

func update_list(ids,active:int,records:Dictionary):
	var values:Array = ids if ids is Array else []
	if current==active and known==values and is_same(data,records) and data:
		return
	if current!=active or not values.has(pending):
		pending = -1
	current = active
	known = values.duplicate()
	data = records
	var offset := list.get_v_scroll_bar().value
	list.clear()
	var next := -1
	for id in values:
		var title:Dictionary = records.get(str(id),{})
		if title:
			var index := list.add_item(("✓ " if id==active else "")+title.Text)
			list.set_item_metadata(index,id)
			if id==selected:
				next = index
	apply.visible = not values.is_empty() and not locked
	mirror()
	if list.item_count==0:
		selected = -1
		detail.text = ""
		apply.disabled = true
		describe()
		return
	if next<0:
		next = 0
		offset = 0
	list.select(next)
	select(next)
	list.get_v_scroll_bar().value = offset

func select(index:int):
	if index<0 or index>=list.item_count:
		return
	selected = list.get_item_metadata(index)
	detail.text = data[str(selected)].Description
	apply.disabled = selected==current or selected==pending
	describe()

# Dựng lại các dòng ở bảng prefab theo danh sách hiện có.
func mirror():
	if not window:
		return
	var shown := []
	for index in list.item_count:
		var id:int = list.get_item_metadata(index)
		shown.append({"name":data[str(id)].Text,"current":id==current})
	var buttons:Array = window.show_titles(shown)
	for index in buttons.size():
		buttons[index].pressed.connect(pick.bind(index))
	describe()

func describe():
	if window:
		var index := -1
		for i in list.item_count:
			if list.get_item_metadata(i)==selected:
				index = i
		window.show_title(index,detail.text,{"locked":locked,"shown":apply.visible,"enabled":not apply.disabled})

func pick(index:int):
	list.select(index)
	select(index)

func send():
	if selected==-1:
		detail.text = "Hãy chọn một danh hiệu!"
		describe()
		return
	if selected!=current and not apply.disabled and known.has(selected):
		pending = selected
		apply.disabled = true
		describe()
		events.append({"op":"title","id":selected})
