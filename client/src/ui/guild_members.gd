extends Panel

const Table = preload("guild_table.gd")
const RANK = Table.RANK
var families := Table.new()
var players := Table.new()
var heading := Label.new()
var back := Button.new()
var forward := Button.new()
var kick := Button.new()
var close := Button.new()
var options := HBoxContainer.new()
var outside := preload("outside_press.gd").new()
var change := Button.new()
var picker := HBoxContainer.new()
var ranks := OptionButton.new()
var confirm := Button.new()
var events := []
var view := {}
var selected := {}
var family := {}
var popup := preload("decision_popup.gd").new()

func button(node:Button,label:String,point:Vector2):
	add_child(node)
	node.position = point
	node.size = Vector2(145,48)
	node.text = label

var kit = null

func dress(next):
	kit = next
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	families.kit = kit
	players.kit = kit
	kit.write(heading,kit.TEXT,24,kit.ACCENT)
	kit.symbol(close,"chung/nut_dong",46)
	for button in [back,forward]:
		kit.button(button,"chung/nut_phu",20,kit.INK)
	kit.button(kick,"chung/nut_nguy_hiem",20)
	ranks.size = ranks.custom_minimum_size                   # mũi tên vẽ theo chiều cao của ô
	kit.menu(ranks,21)
	for button in options.get_children()+[confirm,picker.get_child(-1)]:
		kit.snug(button)

func _ready():
	hide()
	size = Vector2(800,480)
	add_child(heading)
	heading.position = Vector2(20,24)
	heading.size = Vector2(605,44)
	heading.clip_text = true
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
	button(back,"Trang trước",Vector2(15,415))
	button(forward,"Trang sau",Vector2(635,415))
	button(kick,"Trục xuất tộc",Vector2(295,415))
	back.pressed.connect(page.bind(-1))
	forward.pressed.connect(page.bind(1))
	kick.pressed.connect(ask)
	add_child(popup)
	popup.dialog.accept.pressed.connect(confirm_kick)
	hidden.connect(popup.close)
	for bar in [options,picker]:
		add_child(bar)
		bar.position = Vector2(15,339)
	for label in ["Thông tin","Chat riêng","Kết bạn"]:
		var choice := Button.new()
		options.add_child(choice)
		choice.text = label
		choice.custom_minimum_size = Vector2(130,50)
		choice.pressed.connect(interact.bind(label))
	options.add_child(change)
	change.text = "Đổi chức vụ"
	change.pressed.connect(func():
		options.hide()
		picker.show())
	picker.add_child(ranks)
	ranks.custom_minimum_size = Vector2(230,50)
	confirm.text = "Bổ nhiệm"
	picker.add_child(confirm)
	confirm.pressed.connect(func():
		if picker.visible and selected and not change.disabled and ranks.selected>=0:
			events.append({"op":"guild","action":"rank","rank":ranks.get_selected_id(),"id":selected[1]})
		cancel())
	for bar in [options,picker]:
		var dismiss := Button.new()
		dismiss.text = "Đóng"
		bar.add_child(dismiss)
		dismiss.pressed.connect(cancel)

func _input(event:InputEvent):
	if options.is_visible_in_tree():
		outside.inspect(event,options.get_global_rect())

func _process(dt:float):
	if options.is_visible_in_tree() and outside.expired(dt):
		options.hide()
		selected = {}

func page(delta:int):
	var trigger := back if delta<0 else forward
	if not visible or trigger.disabled:
		return
	trigger.disabled = true
	events.append({"op":"guild","action":"members","page":view.members[3]+delta})

func cancel():
	popup.close()
	selected = {}
	heading.text = "Gia tộc %d     Trang %d/%d"%[view.members[1].size(),view.members[3],view.members[4]]
	options.hide()
	picker.hide()

func ask():
	if view.rank!=1:
		heading.text = "Chỉ có bang chủ mới có quyền trục xuất gia tộc!"
		return
	if not family:
		heading.text = "Hãy chọn một gia tộc!"
		return
	if popup.dialog.visible:
		return
	cancel()
	var label := "[%s]"%family[2]
	popup.confirm("Thông báo","Xác nhận trục xuất gia tộc %s ra khỏi bang hội?"%label,
		{"op":"guild","action":"kick","id":family[1]},[[label,"ffb442"]])

func confirm_kick():
	var order := popup.confirmed()
	if order and visible and family and view.rank==1 and family[1]==order.id:
		events.append(order)

func select_family(index:int):
	cancel()
	families.select(index)
	family = view.members[1][index]

func select(index:int):
	cancel()
	players.select(index)
	var person:Dictionary = view.members[2][index]
	if person[1]==view.me:
		return
	selected = person
	outside.arm()
	options.show()
	change.disabled = view.rank not in [1,2]
	ranks.clear()
	for rank in ([2,3,4,0] if view.rank==1 else [3,4,0]):
		ranks.add_item(RANK[rank],rank)

func interact(choice:String):
	if selected.is_empty():
		return
	match choice:
		"Thông tin":
			events.append({"op":"people","action":"info","role":selected[1]})
		"Chat riêng":
			events.append({"op":"whisper","name":selected[2]})
		"Kết bạn":
			events.append({"op":"guild","action":"ask","id":selected[1]})
	cancel()

func display(data:Dictionary,schools:Dictionary={}):
	show()
	view = data
	cancel()
	family = {}
	families.clear()
	players.clear()
	for row in view.members[1]:
		var entry := families.add([row[2],row[3],Table.prestige(row[4])],[85,35,80])
		entry.pressed.connect(select_family.bind(families.item_count-1))
	if families.item_count:
		select_family(0)
	for row in view.members[2]:
		var school := Table.faction(row,schools)
		var online:bool = row[11]==1
		var cells := [row[2],row[5],school.name,Table.rank_name(row[4]),row[9],"[ONL]" if online else "[OFF]"]
		var entry := players.add(cells,[122,33,91,113,98,52],{2:school.color,5:Color.GREEN if online else Color.RED})
		entry.pressed.connect(select.bind(players.item_count-1))
	back.disabled = view.members[3]<=1
	forward.disabled = view.members[3]>=view.members[4]
	kick.visible = view.rank in [1,2]
	kick.disabled = not families.item_count
