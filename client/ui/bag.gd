extends PanelContainer

const ItemBox = preload("res://ui/item_box.gd")
var prompt = preload("res://ui/bag_prompt.gd").new()
var balances := []
var events := []
var title := Label.new()
var grid := GridContainer.new()
var scroll := ScrollContainer.new()
var selected := Label.new()

func _ready():
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("151c21f8")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",Color("f7d68b"))
	title.add_theme_font_size_override("font_size",24)
	top.add_child(title)
	var sell := Button.new()
	sell.text = "Bày bán"
	sell.custom_minimum_size = Vector2(110,52)
	sell.pressed.connect(func():events.append({"op":"stall","action":1}))
	top.add_child(sell)
	var sort_button := Button.new()
	sort_button.text = "Sắp xếp"
	sort_button.custom_minimum_size = Vector2(110,52)
	sort_button.pressed.connect(func(): events.append({"op":"sort_bag"}))
	top.add_child(sort_button)
	var close := preload("res://ui/bag_close.gd").new()
	close.custom_minimum_size = Vector2(110,52)
	close.pressed.connect(hide)
	top.add_child(close)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	grid.columns = 6
	scroll.add_child(grid)
	selected.custom_minimum_size.y = 46
	selected.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(selected)
	var funds := GridContainer.new()
	funds.columns = 2
	column.add_child(funds)
	for i in 4:
		var value := Label.new()
		value.clip_text = true
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.add_theme_font_size_override("font_size",15)
		funds.add_child(value)
		balances.append(value)
	add_child(prompt)
	hidden.connect(prompt.hide)
	prompt.ok.pressed.connect(func():
		var request:Dictionary = prompt.result()
		if request:
			events.append(request))

func layout(view:Vector2):
	size = Vector2(minf(view.x-44,558),minf(view.y-60,566))
	position = ((view-size)*0.5).round()

func display(data:Dictionary,textures:Dictionary):
	var refresh := visible
	selected.text = ""
	title.text = "Túi đồ   %d/%d"%[data.used,data.capacity]
	while grid.get_child_count()>data.capacity:
		var last := grid.get_child(-1)
		grid.remove_child(last)
		last.queue_free()
	var background := StyleBoxTexture.new()
	if textures.get("bag_effects"):
		background.texture = textures.bag_effects
		background.region_rect = Rect2(0,0,80,80)
	for i in data.capacity:
		if grid.get_child_count()==i:
			var cell := ItemBox.new()
			grid.add_child(cell)
			cell.pressed.connect(show_item.bind(cell))
		var button:ItemBox = grid.get_child(i)
		if background.texture:
			for state in ["normal","disabled"]:
				button.add_theme_stylebox_override(state,background)
		button.display(data.slots.get(i,{}),textures,refresh)
	if not refresh:
		scroll.scroll_vertical = 0
	show()
	print("BAG_OPEN slots=",data.capacity," visible=",data.slots.size())

func show_item(button:ItemBox):
	var item:Dictionary = button.entry
	if not item or prompt.visible or button.disabled:
		return
	if item.has("source"):
		events.append({"op":"inspect_item","row":item.source,"actions":item.get("actions",[])})
	selected.add_theme_color_override("font_color",item.color)
	selected.text = "%s × %d"%[item.name,item.count]
	print("BAG_SELECTED")

func current(intent:Dictionary) -> Dictionary:
	var index:int = intent.item.index
	if index<0 or index>=grid.get_child_count():
		return {}
	var cell:ItemBox = grid.get_child(index)
	for choice in cell.entry.get("actions",[]):
		if choice.intent.action==intent.action and choice.intent.item==intent.item:
			return cell.entry
	return {}

func act(intent:Dictionary,allowed:bool,whisper:String=""):
	if not visible:
		return
	var item := current(intent)
	selected.add_theme_color_override("font_color",Color.WHITE)
	if not item:
		selected.text = "Vật phẩm không tồn tại!"
		return
	var operations := {"use":"sử dụng vật phẩm","equip":"thay đổi trang bị","discard":"vứt bỏ vật phẩm"}
	if not allowed and operations.has(intent.action):
		selected.text = "Trong trạng thái bị khống chế không thể %s!"%operations[intent.action]
		return
	if not intent.get("confirmed",false):
		match intent.action:
			"equip":
				if intent.item.binding==0:
					prompt.ask(intent,"Trang bị hiện chưa khóa, sau khi mặc lên người sẽ khóa. Xác nhận mặc trang bị lên người?",whisper)
					return
			"discard":
				prompt.ask(intent,"Xác nhận vứt bỏ vật phẩm %s?"%item.name,whisper)
				return
			"split":
				prompt.ask(intent,"Nhập số lượng muốn tách",whisper)
				return
			"share":
				prompt.ask(intent,"Quảng bá "+item.name,whisper)
				return
	match intent.action:
		"use":
			events.append({"op":"use_items","ids":[intent.item.db],"item":intent.item})
		"share":
			events.append({"op":"warehouse","action":"advertise","channel":intent.channel,"to":intent.to,
				"content":intent.content,"db":intent.item.db,"site":0,"item":intent.item})
		"equip","split","discard":
			var request := intent.duplicate()
			request.op = "bag_modify"
			events.append(request)

func wallet(labels:Array):
	for i in balances.size():
		if balances[i].text!=labels[i]:
			balances[i].text = labels[i]
			balances[i].tooltip_text = labels[i]
