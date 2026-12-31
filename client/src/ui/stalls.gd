extends Panel

const Spans = preload("name_spans.gd")
const Entry = preload("stall_entry.gd")
const Grid = preload("stall_grid.gd")
var events := []
var purse = preload("money_grid.gd").new(14)
var title := Label.new()
var name_input := preload("stall_name.gd").new()
var inventory := Grid.new()
var sale := ScrollContainer.new()
var rows := GridContainer.new()
var fee := Label.new()
var toggle := Button.new()
var price := preload("number_picker.gd").new()
var quote := Label.new()
var post := Button.new()
var accept := Button.new()
var cancel := Button.new()
var popup := preload("decision_popup.gd").new()
var shade := ColorRect.new()
var frame := Panel.new()
var preview := Entry.new()
var set_price := Button.new()
var back := Button.new()
var items := []
var listed := []
var vendor := 0
var textures := {}
var capacity := 0
var naming := false
var browsing := false
var minimized := false
var revision := 0
var pending := {}
var background:StyleBox
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa","chung/o_nhap",
	"chung/khung_hop_thoai","chung/cuon_nen","chung/cuon_num"]
var kit = null
var ground:Control                                           # nền giấy của bộ, ẩn khi thu gọn cửa hàng

func _ready():
	hide()
	size = Vector2(890,490)
	add_child(purse)
	purse.position = Vector2(24,392)
	purse.size = Vector2(396,74)
	background = get_theme_stylebox("panel")
	for row in [[title,22,23,470,48],[name_input,100,175,680,60],[inventory,24,84,378,302],
			[sale,436,84,432,336],[fee,436,420,432,64],[accept,325,266,230,60],[cancel,700,15,167,52],[toggle,508,15,176,52]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	title.clip_text = true
	fee.text = "Phí với mỗi mặt hàng bán thành công là 10% giá trị bán"
	fee.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fee.add_theme_color_override("font_color",Color("ffdb8c"))
	sale.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sale.add_child(rows)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.pressed.connect(toggle_frame)
	accept.text = "Đồng ý"
	cancel.text = "Đóng"
	accept.pressed.connect(accept_name)
	cancel.pressed.connect(request_close)
	add_child(popup)
	popup.dialog.accept.pressed.connect(resolve)
	popup.dialog.cancel.pressed.connect(clear_review)
	hidden.connect(clear_review)
	add_child(shade)
	shade.color = Color(0,0,0,0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	shade.add_child(frame)
	frame.position = Vector2(145,80)
	frame.size = Vector2(600,330)
	for row in [[preview,24,20,550,80],[set_price,24,110,182,52],[price,228,110,344,52],
			[quote,24,170,550,72],[post,80,254,200,54],[back,320,254,200,54]]:
		frame.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	price.max_value = 10000000
	price.rounded = true
	price.tooltip_text = "Nhập giá bán vật phẩm."
	price.value_changed.connect(update_price)
	price.button.pressed.connect(edit_price)
	price.dialog.accept.pressed.connect(accept_price)
	set_price.text = "Đặt giá"
	set_price.pressed.connect(edit_price)
	back.text = "Đóng"
	back.pressed.connect(clear_review)
	post.pressed.connect(confirm)
	preview.icon.pressed.connect(inspect_preview)

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground = kit.sheet(self,"Cửa Hàng")
	kit.write(title,kit.TITLE,27)
	kit.entry(name_input,26)
	kit.write(fee,kit.TEXT,20,kit.ACCENT)
	fee.add_theme_constant_override("line_spacing",-6)
	for row in [[accept,"nut_chinh"],[post,"nut_chinh"],[toggle,"nut_phu"],[back,"nut_phu"],[set_price,"nut_phu"],[price.button,"o_nhap"]]:
		kit.button(row[0],"chung/"+row[1],25,kit.CREAM if row[1]=="nut_chinh" else kit.INK)
	kit.symbol(cancel,"chung/nut_dong",46)
	kit.scrollbar(sale.get_v_scroll_bar())
	purse.dress(kit)
	inventory.grid.rims = kit.rims()
	inventory.grid.face = kit.font(kit.BRIGHT)
	# Lớp tối phủ cả phần khung nhô ra, hộp ở giữa giữ nguyên chỗ.
	shade.position = ground.position
	shade.size = ground.size*ground.scale
	frame.position -= ground.position
	kit.popup(frame)
	preview.dress(kit)
	kit.write(quote,kit.TEXT,23)
	quote.add_theme_constant_override("line_spacing",-6)

func accept_name():
	if not visible or not naming:
		return
	var attempt := name_input.submit()
	if attempt:
		events.append(attempt)
		if attempt.has("text"):
			hide()

func request_close():
	if not visible or pending:
		return
	if naming or browsing:
		close()
	else:
		pending = {"action":3}
		popup.confirm("Đóng cửa hàng","Xác nhận đóng cửa hàng?",pending)

func close():
	if not visible:
		return
	events.append({"op":"stall","action":0 if browsing else 3})
	clear_review()
	hide()

func clear_review():
	price.close()
	pending = {}
	shade.hide()
	popup.close()
	price.min_value = 0
	price.value = 0
	post.disabled = true

func toggle_frame():
	if not visible or browsing or naming or pending:
		return
	minimized = not minimized
	refresh_frame()

func refresh_frame():
	toggle.visible = not naming and not browsing
	toggle.text = "Hiện cửa hàng" if minimized else "Ẩn cửa hàng"
	add_theme_stylebox_override("panel",StyleBoxEmpty.new() if minimized or kit else background)
	if kit:
		ground.visible = not minimized
	mouse_filter = MOUSE_FILTER_IGNORE if minimized else MOUSE_FILTER_STOP
	title.visible = not minimized
	cancel.visible = not minimized
	inventory.visible = not minimized and not naming and not browsing
	fee.visible = inventory.visible
	purse.visible = inventory.visible
	sale.visible = not minimized and not naming

func edit_price():
	if pending.get("action")!=4:
		return
	price.ask("Nhập giá bán vật phẩm.",1,int(price.max_value),1)

func accept_price():
	var value := price.take()
	if pending.get("action")==4 and not value.is_empty():
		price.value = value.to_int()
		update_price(price.value)

func update_price(value:float):
	var index := inventory.selected
	post.disabled = value<1 or index<0 or index>=items.size() or items[index].locked
	# Both percentages are rounded down independently for the full stack.
	var amount := int(value)
	quote.text = "Giá bán %s bạc\nThuế %s   •   Thực nhận %s"%[
		Entry.Format.money(amount),Entry.Format.money(int(amount*0.1)),Entry.Format.money(int(amount*0.9))]

func set_inventory(stock:Array):
	if naming or browsing:
		return
	revision += 1
	if pending.get("action")==4:
		clear_review()
	items = stock
	inventory.display(items,textures,capacity)
	for index in inventory.slots.size():
		inventory.slots[index].pressed.connect(select_item.bind(index))
	price.value = 0
	update_price(0)

func display(state:Dictionary,images:Dictionary={},limit:=0):
	if visible and naming and state.mode=="name":
		return
	revision += 1
	if not visible or naming:
		inventory.scroll_horizontal = 0
	minimized = visible and minimized and state.mode=="sell"
	naming = state.mode=="name"
	browsing = state.mode=="buy"
	vendor = state.get("vendor",0)
	textures = images
	capacity = limit
	clear_review()
	name_input.visible = naming
	accept.visible = naming
	refresh_frame()
	show()
	if naming:
		title.text = "Đặt tên cửa hàng"
		name_input.clear()
		return
	title.text = Spans.plain(state.title)
	sale.position.x = 24 if browsing else 436
	sale.size = Vector2(840,380) if browsing else Vector2(432,336)
	rows.columns = 2 if browsing else 1
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	set_inventory(state.items)
	listed = state.listed
	for index in listed.size():
		var row := Entry.new()
		row.kit = kit
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(row)
		row.display(listed[index],textures,browsing)
		row.icon.pressed.connect(inspect_listing.bind(index))
		if browsing:
			row.buy.pressed.connect(select_listing.bind(index))

func inspect(row:Dictionary,action:=0):
	var actions := []
	if action:
		var intent := {"op":"stall","action":action,"review":revision,"id":row.id}
		actions.append({"label":"Đặt lên" if action==4 else "Gỡ xuống","intent":intent})
	events.append({"op":"inspect_item","row":row.source,"actions":actions})

func select_item(index:int):
	if not visible or minimized or naming or browsing or pending or index<0 or index>=items.size():
		return
	inventory.select(index)
	var row:Dictionary = items[index]
	inspect(row,0 if row.locked else 4)

func inspect_listing(index:int):
	if not visible or minimized or naming or pending or index<0 or index>=listed.size():
		return
	inspect(listed[index],0 if browsing else 5)

func inspect_preview():
	if pending.has("row"):
		inspect(pending.row)

func review(intent:Dictionary):
	if not visible or naming or minimized or browsing or pending or intent.review!=revision:
		return
	if intent.action==4:
		var index := inventory.selected
		if index<0 or index>=items.size() or items[index].id!=intent.id or items[index].locked:
			return
		show_review(items[index],4)
	elif intent.action==5 and listed.any(func(row):return row.id==intent.id):
		pending = {"action":5,"id":intent.id}
		popup.confirm("Gỡ vật phẩm","Xác nhận gỡ vật phẩm khỏi cửa hàng?",pending)

func select_listing(index:int):
	if not visible or naming or minimized or pending or index<0 or index>=listed.size():
		return
	if browsing:
		show_review(listed[index],8)
	else:
		inspect_listing(index)

func show_review(row:Dictionary,action:int):
	pending = {"action":action,"row":row}
	preview.display(row,textures,false,action==4)
	set_price.visible = action==4
	price.visible = action==4
	quote.visible = action==4
	post.text = "Đặt lên" if action==4 else "Mua"
	post.disabled = action==4
	if action==4:
		price.value = 0
		update_price(0)
	shade.show()

func resolve():
	var decision := popup.confirmed()
	if not visible or not pending or decision.get("action")!=pending.action:
		return
	if pending.action==3:
		close()
	elif pending.action==5 and decision.id==pending.id:
		events.append({"op":"stall","action":5,"id":pending.id})
		clear_review()

func confirm():
	if not visible or pending.get("action") not in [4,8]:
		return
	match pending.action:
		4:
			if price.dialog.visible or post.disabled or not price.visible or price.value<1:
				return
			events.append({"op":"stall","action":4,"id":pending.row.id,"price":int(price.value)})
		8:
			var row:Dictionary = pending.row
			events.append({"op":"stall","action":8,"id":row.id,"vendor":vendor,
				"price":row.price,"kind":row.source[2],"amount":row.amount})
	clear_review()
