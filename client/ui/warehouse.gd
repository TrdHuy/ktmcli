extends Panel

const CHANNELS := {5:"Lân cận",6:"Môn phái",2:"Bang hội",8:"Thế giới"}
var events := []
var grids := []
var headers := []
var note := Label.new()
var controls := HBoxContainer.new()
var move_item := Button.new()
var inspect := Button.new()
var advertise := Button.new()
var channel := OptionButton.new()
var draft := LineEdit.new()
var amount := SpinBox.new()
var ok := Button.new()
var cancel := Button.new()
var selected := {}
var state := {}
var recipient := ""
var direction := 0
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")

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
		scroll.position = Vector2(23+site*512,101)
		scroll.size = Vector2(496,387)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var grid := GridContainer.new()
		grid.columns = 6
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
	for widget in [move_item,advertise,inspect,channel,draft,amount,ok,cancel]:
		widget.custom_minimum_size = Vector2(125,48)
		controls.add_child(widget)
	draft.placeholder_text = "Nội dung quảng bá"
	draft.size_flags_horizontal = SIZE_EXPAND_FILL
	amount.custom_minimum_size.x = 224
	amount.min_value = 1
	inspect.text = "Chi tiết"
	inspect.pressed.connect(func():events.append({"op":"inspect_item","row":selected.source}))
	advertise.text = "Quảng bá"
	ok.text = "Xác nhận"
	cancel.text = "Hủy"
	cancel.pressed.connect(reset)
	advertise.pressed.connect(compose)
	ok.pressed.connect(confirm)
	move_item.pressed.connect(transfer)
	hidden.connect(reset)
	reset()

func options(widgets:Array):
	for widget in controls.get_children():
		widget.visible = widget in widgets

func reset():
	selected = {}
	direction = 0
	options([])
	note.text = ""
	draft.text = ""

func display(data:Dictionary,textures:Dictionary,whisper:String):
	state = data
	recipient = whisper
	if data.open:
		reset()
		show()
	headers[0].text = "Túi đồ    ·    Bạc  "+data.hand_label
	headers[1].text = "Thương khố    ·    Bạc  "+data.store_label
	if data.has("store"):
		fill(0,data.bag,textures)
		fill(1,data.store,textures)
		if selected:
			var slots:Dictionary = data.store.slots if selected.site else data.bag.slots
			if not slots.has(selected.index) or slots[selected.index].db!=selected.db:
				reset()

func fill(site:int,data:Dictionary,textures:Dictionary):
	var grid:GridContainer = grids[site]
	while grid.get_child_count()>data.capacity:
		grid.get_child(-1).free()
	for index in data.capacity:
		if grid.get_child_count()<=index:
			var cell := Button.new()
			cell.custom_minimum_size = Vector2(74,74)
			cell.clip_text = true
			cell.expand_icon = true
			cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.pressed.connect(choose.bind(site,index))
			grid.add_child(cell)
			var amount_label := Label.new()
			amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			amount_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			amount_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			amount_label.add_theme_constant_override("outline_size",6)
			cell.add_child(amount_label)
			amount_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var button:Button = grid.get_child(index)
		var item:Dictionary = data.slots.get(index,{})
		button.set_meta("item",item)
		button.disabled = item.is_empty()
		button.text = ""
		button.icon = null
		button.get_child(0).text = ""
		if button.disabled:
			continue
		var box:Array = item.icon
		if box and textures.has("items%d"%int(box[0])):
			var atlas := AtlasTexture.new()
			atlas.atlas = textures["items%d"%int(box[0])]
			atlas.region = Rect2(box[1],box[2],box[3],box[4])
			button.icon = atlas
		else:
			button.text = item.name
		button.get_child(0).text = str(item.count)

func choose(site:int,index:int):
	var item:Dictionary = grids[site].get_child(index).get_meta("item")
	if item.is_empty():
		return
	reset()
	selected = {"source":item.get("source",{}),"site":site,"db":item.db,"index":index}
	note.text = "%s × %d"%[item.name,item.count]
	move_item.text = "Lấy ra" if site else "Cất vào"
	options([move_item,advertise,cancel,inspect])

func transfer():
	if not state.can_move:
		note.text = "Trong trạng thái bị khống chế không thể sử dụng vật phẩm!"
		return
	events.append({"op":"warehouse","action":"transfer","db":selected.db,"site":selected.site})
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

func compose():
	channel.clear()
	for id in CHANNELS:
		channel.add_item(CHANNELS[id],id)
	if not recipient.is_empty():
		channel.add_item("Mật - [%s]"%recipient,7)
	channel.select(0)
	options([channel,draft,ok,cancel])

func confirm():
	if direction!=0:
		if amount.get_line_edit().has_focus():
			amount.apply()
		events.append({"op":"warehouse","action":"money","amount":direction*int(amount.value)})
	elif selected:
		if draft.text.is_empty():
			note.text = "Hãy nhập vào nội dung quảng bá!"
			return
		var id := channel.get_selected_id()
		events.append({"op":"warehouse","action":"advertise","channel":id,"to":recipient if id==7 else "",
			"content":tags.sub(draft.text,"",true),"db":selected.db,"site":selected.site})
	reset()
