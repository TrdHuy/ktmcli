extends Panel

const ItemBox = preload("res://ui/item_box.gd")
var events := []
var purse = preload("res://ui/money_grid.gd").new(13)
var grids := []
var scrolls := []
var headers := []
var note := Label.new()
var controls := HBoxContainer.new()
var advertisement = preload("res://ui/advertise_item.gd").new()
var pictures := {}
var amount := SpinBox.new()
var ok := Button.new()
var cancel := Button.new()
var selected := {}
var state := {}
var recipient := ""
var direction := 0

func action(text:String,x:int) -> Button:
	var button := Button.new()
	button.text = text
	button.size = Vector2(122,50)
	button.position = Vector2(x,10)
	add_child(button)
	return button

func _ready():
	hide()
	size = Vector2(1056,590)
	add_child(purse)
	purse.position = Vector2(22,8)
	purse.size = Vector2(470,56)
	action("Gửi bạc",511).pressed.connect(money.bind(1))
	action("Rút bạc",641).pressed.connect(money.bind(-1))
	action("Sắp xếp",771).pressed.connect(func(): events.append({"op":"warehouse","action":"sort"}))
	action("Đóng",901).pressed.connect(hide)
	for site in 2:
		var heading := Label.new()
		heading.position = Vector2(23+site*512,68)
		heading.add_theme_color_override("font_color",Color("f7d68b"))
		headers.append(heading)
		add_child(heading)
		var scroll := ScrollContainer.new()
		scrolls.append(scroll)
		scroll.position = Vector2(23+site*512,101)
		scroll.size = Vector2(496,387)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation",0)
		grids.append(grid)
		scroll.add_child(grid)
		add_child(scroll)
	note.position = Vector2(22,493)
	note.size = Vector2(1012,28)
	note.clip_text = true
	add_child(note)
	controls.position = Vector2(22,527)
	controls.size = Vector2(1012,48)
	add_child(controls)
	for widget in [amount,ok,cancel]:
		widget.custom_minimum_size = Vector2(125,48)
		controls.add_child(widget)
	amount.custom_minimum_size.x = 224
	amount.min_value = 1
	ok.text = "Xác nhận"
	cancel.text = "Hủy"
	cancel.pressed.connect(reset)
	ok.pressed.connect(confirm)
	add_child(advertisement)
	advertisement.ok.pressed.connect(send_advertisement)
	advertisement.close.pressed.connect(reset)
	hidden.connect(reset)
	reset()

func options(widgets:Array):
	for widget in controls.get_children():
		widget.visible = widget in widgets

func reset():
	advertisement.dismiss()
	selected = {}
	direction = 0
	options([])
	note.text = ""

func display(data:Dictionary,textures:Dictionary,whisper:String):
	state = data
	if data.open and not visible:
		reset()
		for scroll in scrolls:
			scroll.scroll_vertical = 0
		show()
	pictures = textures
	advertisement.refresh_private(whisper)
	recipient = whisper
	headers[0].text = "Túi đồ    ·    Bạc  "+data.hand_label
	headers[1].text = "Thương khố    ·    Bạc  "+data.store_label
	if data.has("store"):
		fill(0,data.bag,textures)
		fill(1,data.store,textures)
		if selected and not matches(selected):
			reset()

func fill(site:int,data:Dictionary,textures:Dictionary):
	var grid:GridContainer = grids[site]
	while grid.get_child_count()>data.capacity:
		grid.get_child(-1).free()
	for index in data.capacity:
		if grid.get_child_count()<=index:
			var cell := ItemBox.new()
			cell.pressed.connect(choose.bind(site,index))
			grid.add_child(cell)
		var button:ItemBox = grid.get_child(index)
		var animate:bool = site==0 and not state.open and not state.get("reload",false)
		if not animate and site==0:
			button.display({},{},false)
		button.display(data.slots.get(index,{}).duplicate(),textures,animate)

func identity(site:int,index:int,item:Dictionary) -> Dictionary:
	return {"owner":state.owner,"site":site,"index":index,"db":item.db,"id":item.id,"count":item.count}

func matches(key:Dictionary) -> bool:
	if not visible or key.is_empty():
		return false
	var grid:GridContainer = grids[key.site]
	if key.index<0 or key.index>=grid.get_child_count():
		return false
	var item:Dictionary = grid.get_child(key.index).entry
	return not item.is_empty() and identity(key.site,key.index,item)==key

func choose(site:int,index:int):
	var item:Dictionary = grids[site].get_child(index).entry
	if item.is_empty():
		return
	reset()
	var key := identity(site,index,item)
	var actions := []
	for action in ["transfer","share"]:
		var caption := ("Lấy ra" if site else "Cất vào") if action=="transfer" else "Quảng bá"
		actions.append({"label":caption,"intent":{"op":"bag_action","action":action,"warehouse":true,"key":key}})
	events.append({"op":"inspect_item","row":item.source,"actions":actions})

func act(intent:Dictionary):
	if not matches(intent.key):
		note.text = "Vật phẩm không tồn tại!"
		return
	reset()
	selected = intent.key
	if intent.action=="share":
		var item:Dictionary = grids[selected.site].get_child(selected.index).entry
		advertisement.present(intent,item,pictures,recipient)
	elif intent.action=="transfer":
		if not state.can_move:
			note.text = "Trong trạng thái bị khống chế không thể sử dụng vật phẩm!"
			return
		events.append({"op":"warehouse","action":"transfer","db":selected.db,"site":selected.site,"key":selected})
		reset()

func money(sign:int):
	reset()
	var available:int = state.money if sign>0 else state.silver
	if available<=0:
		note.text = "Không có bạc, không thể gửi vào thương khố!" if sign>0 else "Không có bạc, không thể rút ra khỏi thương khố!"
		return
	direction = sign
	note.text = "Nhập số tiền cần gửi vào thương khố." if sign>0 else "Nhập số tiền muốn rút ra khỏi thương khố."
	amount.max_value = available
	amount.value = 1
	options([amount,ok,cancel])

func send_advertisement():
	if not advertisement.visible:
		return
	if not matches(selected):
		reset()
		note.text = "Vật phẩm không tồn tại!"
		return
	var result:Dictionary = advertisement.result()
	if result:
		events.append({"op":"warehouse","action":"advertise","channel":result.channel,"to":result.to,
			"content":result.content,"key":selected,"db":selected.db,"site":selected.site})
	if not advertisement.visible:
		reset()

func confirm():
	if direction!=0:
		if amount.get_line_edit().has_focus():
			amount.apply()
		events.append({"op":"warehouse","action":"money","amount":direction*int(amount.value)})
	reset()
