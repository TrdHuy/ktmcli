extends Panel

const RANK := ["Bang chúng","Bang chủ","Phó bang chủ","Trưởng lão","Tinh anh"]
var families := ItemList.new()
var players := ItemList.new()
var heading := Label.new()
var back := Button.new()
var forward := Button.new()
var kick := Button.new()
var options := HBoxContainer.new()
var ranks := OptionButton.new()
var confirm := Button.new()
var events := []
var view := {}
var selected := {}
var target := 0

func button(node:Button,label:String,point:Vector2):
	add_child(node)
	node.position = point
	node.size = Vector2(145,48)
	node.text = label

func _ready():
	hide()
	size = Vector2(800,480)
	add_child(heading)
	heading.position = Vector2(20,24)
	var close := Button.new()
	button(close,"Đóng",Vector2(640,10))
	close.pressed.connect(func():
		events.append({"op":"guild","action":"leave_list"})
		hide())
	for list in [families,players]:
		add_child(list)
	families.position = Vector2(15,72)
	families.size = Vector2(225,247)
	players.position = Vector2(248,72)
	players.size = Vector2(535,247)
	players.item_selected.connect(select)
	families.item_selected.connect(func(_index): cancel())
	button(back,"Trang trước",Vector2(15,415))
	button(forward,"Trang sau",Vector2(635,415))
	button(kick,"Trục xuất tộc",Vector2(295,415))
	back.pressed.connect(page.bind(-1))
	forward.pressed.connect(page.bind(1))
	kick.pressed.connect(ask)
	add_child(options)
	options.position = Vector2(15,339)
	for label in ["Thông tin","Chat riêng","Kết bạn"]:
		var choice := Button.new()
		options.add_child(choice)
		choice.text = label
		choice.custom_minimum_size = Vector2(130,50)
		choice.pressed.connect(interact.bind(label))
	options.add_child(ranks)
	confirm.text = "Bổ nhiệm"
	options.add_child(confirm)
	confirm.pressed.connect(func():
		events.append({"op":"guild","action":"rank","rank":ranks.get_selected_id(),"id":selected[1]})
		cancel())

func page(delta:int):
	events.append({"op":"guild","action":"members","page":view.members[3]+delta})

func cancel():
	target = 0
	kick.text = "Trục xuất tộc"
	heading.text = "Gia tộc %d     Trang %d/%d"%[view.members[1].size(),view.members[3],view.members[4]]
	options.hide()

func ask():
	if not families.is_anything_selected() or view.rank!=1:
		return
	var row:Dictionary = families.get_item_metadata(families.get_selected_items()[0])
	if target==row[1]:
		events.append({"op":"guild","action":"kick","confirmed":true,"id":target})
		cancel()
		return
	options.hide()
	target = row[1]
	heading.text = "Xác nhận trục xuất gia tộc [%s]?"%row[2]
	kick.text = "Xác nhận"

func select(index:int):
	cancel()
	selected = players.get_item_metadata(index)
	if selected[1]==view.me:
		return
	options.show()
	ranks.visible = view.rank in [1,2]
	confirm.visible = ranks.visible
	ranks.clear()
	for rank in ([2,3,4,0] if view.rank==1 else [3,4,0]):
		ranks.add_item(RANK[rank],rank)

func interact(choice:String):
	match choice:
		"Thông tin":
			events.append({"op":"people","action":"info","role":selected[1]})
		"Chat riêng":
			events.append({"op":"whisper","name":selected[2]})
		"Kết bạn":
			events.append({"op":"guild","action":"ask","id":selected[1]})
	cancel()

func display(data:Dictionary):
	show()
	view = data
	cancel()
	families.clear()
	players.clear()
	for row in view.members[1]:
		var index := families.add_item("%s  •  %d  •  %d"%[row[2],row[3],row[4]])
		families.set_item_metadata(index,row)
	if families.item_count:
		families.select(0)
	for row in view.members[2]:
		var rank:String = RANK[row[4]] if row[4]>=0 and row[4]<RANK.size() else "Không rõ"
		var index := players.add_item("%s   Cấp %d   %s   %s   %s"%[row[2],row[5],rank,row[9],"[ONL]" if row[11]==1 else "[OFF]"])
		players.set_item_metadata(index,row)
	back.disabled = view.members[3]<=1
	forward.disabled = view.members[3]>=view.members[4]
	kick.visible = view.rank==1 and families.item_count>0
