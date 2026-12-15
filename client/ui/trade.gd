extends Panel

var events := []
var title := Label.new()
var inventory := ItemList.new()
var offer := ItemList.new()
var received := ItemList.new()
var summary := Label.new()
var cash := SpinBox.new()
var change := Button.new()
var confirm := Button.new()
var finish := Button.new()
var put := Button.new()
var take := Button.new()
var cancel := Button.new()
var bag := []
var listed := []

func _ready():
	hide()
	size = Vector2(960,490)
	for row in [[title,22,15,720,52],[cancel,770,15,170,52],[inventory,20,76,300,215],
			[offer,330,76,300,215],[received,640,76,300,215],[summary,22,300,915,42],
			[cash,22,349,181,52],[change,210,349,140,52],[put,22,420,200,52],
			[take,236,420,200,52],[confirm,521,420,200,52],[finish,740,420,200,52]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	for pair in [[cancel,"Đóng"],[put,"Đặt lên"],[take,"Gỡ xuống"],[change,"Đặt bạc"],
			[confirm,"Xác nhận"],[finish,"Giao dịch"]]:
		pair[0].text = pair[1]
	cancel.pressed.connect(func():send(4);hide())
	put.pressed.connect(func():item(inventory,bag,5))
	take.pressed.connect(func():item(offer,listed,6))
	change.pressed.connect(func():send(7,{"amount":int(cash.value)}))
	confirm.pressed.connect(func():
		send(9)
		confirm.disabled = true
		change.disabled = true)
	finish.pressed.connect(func():
		send(11)
		finish.disabled = true)

func send(action:int,data:Dictionary={}):
	events.append({"op":"trade","action":action}.merged(data))

func item(grid:ItemList,rows:Array,action:int):
	var index := grid.get_selected_items()
	if not index.is_empty():
		var row:Dictionary = rows[index[0]]
		if row.amount>0 and (action==6 or not row.locked):
			send(action,{"row":row})

func fill(grid:ItemList,rows:Array):
	grid.clear()
	for row in rows:
		grid.add_item("%s × %d%s"%[row.name,row.amount," (khóa)" if row.locked else ""])

func set_inventory(rows:Array):
	bag = rows
	fill(inventory,bag)

func display(data:Dictionary):
	if not data.open:
		hide()
		return
	listed = data.mine
	title.text = "Túi đồ                                         Bạn đặt                                     %s%s"%[
		data.name," ✓" if data.other else ""]
	set_inventory(data.bag)
	fill(offer,listed)
	fill(received,data.theirs)
	cash.max_value = data.available
	cash.value = data.offer
	summary.text = "Bạn đặt %d bạc                       Đối phương đặt %d bạc                      Thuế %d bạc"%[
		data.offer,data.receive,data.tax]
	change.disabled = data.fixed
	confirm.disabled = not data.valid or data.fixed
	finish.disabled = not data.ready
	show()
