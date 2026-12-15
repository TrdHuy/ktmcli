extends Panel

var events := []
var title := Label.new()
var name_input := preload("res://ui/stall_name.gd").new()
var inventory := ItemList.new()
var sale := ItemList.new()
var price := SpinBox.new()
var quote := Label.new()
var post := Button.new()
var take := Button.new()
var accept := Button.new()
var cancel := Button.new()
var dialog := ConfirmationDialog.new()
var items := []
var listed := []
var naming := false
var browsing := false
var buy_id := 0

func _ready():
	hide()
	size = Vector2(890,490)
	for row in [[title,22,23,530,48],[name_input,100,175,680,60],[inventory,18,78,418,230],
			[sale,450,78,418,230],[price,20,324,215,52],[quote,254,336,600,48],[post,230,401,206,60],
			[take,451,401,206,60],[accept,325,266,230,60],[cancel,700,15,167,52]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	price.max_value = 10000000
	price.value_changed.connect(update_price)
	post.text = "Đặt lên"
	take.text = "Gỡ xuống"
	accept.text = "Đồng ý"
	cancel.text = "Đóng"
	add_child(dialog)
	dialog.title = "Đóng cửa hàng"
	dialog.dialog_text = "Xác nhận đóng cửa hàng?"
	dialog.ok_button_text = "Đồng ý"
	dialog.cancel_button_text = "Hủy"
	dialog.confirmed.connect(confirm)
	cancel.pressed.connect(func():
		if naming or browsing:
			close()
		else:
			dialog.popup_centered())
	accept.pressed.connect(accept_name)
	inventory.item_selected.connect(func(_index):
		price.value = 0
		update_price(0))
	sale.item_selected.connect(select_listing)
	post.pressed.connect(func():
		if not post.disabled:
			events.append({"op":"stall","action":4,"id":items[inventory.get_selected_items()[0]].id,"price":int(price.value)}))
	take.pressed.connect(func():
		if browsing:
			select_listing(sale.get_selected_items()[0])
			return
		if not take.disabled:
			events.append({"op":"stall","action":5,"id":listed[sale.get_selected_items()[0]].id}))

func accept_name():
	if not visible or not naming:
		return
	var attempt := name_input.submit()
	if attempt:
		events.append(attempt)
		if attempt.has("text"):
			hide()

func close():
	events.append({"op":"stall","action":0 if browsing else 3})
	hide()

func update_price(value:float):
	post.disabled = value<1 or not inventory.is_anything_selected() or items[inventory.get_selected_items()[0]].locked
	quote.text = "Thuế %d   •   Thực nhận %d"%[int(value*10/100),int(value*90/100)]

func set_inventory(rows:Array):
	if naming or browsing:
		return
	inventory.clear()
	items = rows
	for entry in items:
		inventory.add_item("%s × %d%s"%[entry.name,entry.amount," • Khóa" if entry.locked else ""])
	price.value = 0
	update_price(0)

func display(state:Dictionary):
	if visible and naming and state.mode=="name":
		return
	naming = state.mode=="name"
	browsing = state.mode=="buy"
	buy_id = 0
	dialog.hide()
	dialog.title = "Đóng cửa hàng"
	dialog.dialog_text = "Xác nhận đóng cửa hàng?"
	for node in [name_input,accept]:
		node.visible = naming
	for node in [inventory,sale,price,quote,post,take]:
		node.visible = not naming and not browsing
	show()
	if naming:
		title.text = "Đặt tên cửa hàng"
		name_input.clear()
		return
	title.text = state.title
	sale.visible = true
	sale.position.x = 18 if browsing else 450
	sale.size.x = 850 if browsing else 418
	sale.clear()
	set_inventory(state.items)
	listed = state.listed
	for entry in listed:
		sale.add_item("%s × %d    •    %d bạc"%[entry.name,entry.amount,entry.price])
	take.disabled = true

func select_listing(index:int):
	if not browsing:
		take.disabled = false
		return
	var row:Dictionary = listed[index]
	buy_id = row.id
	dialog.title = "Xác nhận mua"
	dialog.dialog_text = "%s × %d • %d bạc"%[row.name,row.amount,row.price]
	sale.deselect_all()
	dialog.popup_centered()

func confirm():
	if browsing:
		if buy_id>0:
			events.append({"op":"stall","action":8,"id":buy_id})
		buy_id = 0
	else:
		close()
