extends Panel

const Sale = preload("res://ui/sale_limit.gd")
var sale_start := 0
var next_tick := 0
var events := []

# Reserve the icon area for a two-line title. The price and countdown retain
# native ItemList colors and selection, independent of equipment quality.
class Offers extends ItemList:
	var spacer := PlaceholderTexture2D.new()

	func _init():
		icon_mode = ItemList.ICON_MODE_TOP
		max_text_lines = 3
		fixed_icon_size = Vector2i(1,40)
		fixed_column_width = 316
		add_theme_font_size_override("font_size",14)
		clip_contents = true

	func add_offer(info:Dictionary,price:String):
		var slot := add_item(price,spacer)
		set_item_metadata(slot,info)
		set_item_icon_modulate(slot,Color.TRANSPARENT)
		set_item_tooltip(slot,info.name)

	func _draw():
		var font := get_theme_font("font")
		var points := get_theme_font_size("font_size")
		var scroll := get_v_scroll_bar().value
		for i in item_count:
			var rect := get_item_rect(i,true)
			rect.position.y -= scroll
			if rect.end.y<0:
				continue
			if rect.position.y>=size.y:
				break
			var info:Dictionary = get_item_metadata(i)
			var width := rect.size.x-4
			var top := 13 if font.get_string_size(info.name,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x<=width else 3
			draw_multiline_string(font,rect.position+Vector2(0,font.get_ascent(points)+top),info.name,
				HORIZONTAL_ALIGNMENT_CENTER,width,points,2,info.color)

var rows := Offers.new()
var product := Label.new()
var heading := Label.new()
var detail := Label.new()
var inspect := Button.new()
var buy := Button.new()
var more := Button.new()
var less := Button.new()
var offers := []
var counter = preload("res://ui/npc_counter.gd").new()
var section := 0
var unit := ""
var balance = preload("res://ui/money_box.gd").new(17)
var currency := -1
var amounts := []
var currency_art := {}

func wallet(labels:Array,art:Dictionary):
	amounts = labels
	currency_art = art
	balance.update_amount(currency,amounts,currency_art)

var selected := -1
var count := 1
var input := preload("res://ui/number_picker.gd").new()
var cancel := Button.new()
var preview := preload("res://ui/item_box.gd").new()
var cards := {}
var textures := {}

func _ready():
	hide()
	set_process(false)
	hidden.connect(func():
		set_process(false)
		events.append({"op":"shop","action":"close"}))
	size = Vector2(800,480)
	var close := Button.new()
	for cell in [[heading,24,16,560,46],[close,640,12,135,50],[rows,20,72,350,380],
			[detail,400,100,370,120],[less,400,242,80,54],[more,510,242,80,54],[inspect,620,242,144,54],[buy,400,335,245,64]]:
		add_child(cell[0])
		cell[0].position = Vector2(cell[1],cell[2])
		cell[0].size = Vector2(cell[3],cell[4])
	add_child(balance)
	balance.position = Vector2(400,410)
	balance.size = Vector2(365,44)
	add_child(preview)
	preview.position = Vector2(400,88)
	preview.size = Vector2(80,80)
	preview.pressed.connect(show_details)
	add_child(product)
	product.position = Vector2(490,84)
	product.size = Vector2(282,42)
	product.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	product.add_theme_font_size_override("font_size",14)
	product.add_theme_constant_override("line_spacing",0)
	product.clip_text = true
	detail.position = Vector2(490,127)
	detail.size = Vector2(282,62)
	detail.add_theme_font_size_override("font_size",14)
	detail.add_theme_constant_override("line_spacing",0)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(input)
	input.position = Vector2(400,190)
	input.size = Vector2(190,46)
	input.min_value = 1
	input.step = 1
	input.button.pressed.connect(open_quantity)
	input.dialog.accept.pressed.connect(accept_quantity)
	input.value_changed.connect(enter_quantity)
	add_child(cancel)
	cancel.position = Vector2(657,335)
	cancel.size = Vector2(108,64)
	cancel.text = "Hủy"
	cancel.pressed.connect(dismiss)
	heading.size.x = 215
	add_child(counter)
	for i in 2:
		var tab := Button.new()
		tab.position = Vector2(245+i*127,12)
		tab.size = Vector2(120 if i==0 else 246,50)
		tab.text = ["Mua","Bán / Mua lại"][i]
		tab.pressed.connect(switch_to.bind(i))
		add_child(tab)
	heading.clip_text = true
	detail.clip_text = true
	close.text = "Đóng"
	close.pressed.connect(hide)
	rows.item_selected.connect(select)
	less.text = "−"
	more.text = "+"
	buy.text = "Xác nhận mua"
	less.pressed.connect(change.bind(-1))
	more.pressed.connect(change.bind(1))
	buy.pressed.connect(confirm)
	inspect.text = "Chi tiết"
	inspect.pressed.connect(show_details)

func show_details():
	if section==0 and selected>=0 and selected<offers.size():
		var item:Dictionary = offers[selected]
		events.append({"op":"inspect_item","row":item.source,"shop":item.get("shop",{})})

func display(state:Dictionary):
	# Sell and buyback replies change the stock only. The open buy tab
	# keeps its item selection, quantity and sale deadline.
	if not state.open:
		for i in mini(offers.size(),state.offers.size()):
			if offers[i].id==state.offers[i].id:
				offers[i].maximum = state.offers[i].maximum
		refresh()
		return
	show()
	heading.text = state.name
	offers = state.offers
	sale_start = Time.get_ticks_msec()
	var units := ["bạc khóa","bạc","đồng","đồng khóa"]
	currency = state.currency
	balance.update_amount(currency,amounts,currency_art)
	unit = units[state.currency] if state.currency in [0,1,2,3] else "điểm"
	switch_to(0)

func set_inventory(data:Dictionary,images:Dictionary):
	if data.has("cards"):
		cards = data.cards
		textures = images
	counter.load_items(data,images,visible)

func switch_to(index:int):
	section = index
	counter.visible = section==1
	balance.visible = section==0
	rows.visible = section==0
	detail.visible = section==0
	product.hide()
	for node in [less,more,inspect,buy,cancel,input,preview]:
		node.hide()
	set_process(false)
	if section==1:
		return
	rows.clear()
	for row in offers:
		var card:Dictionary = cards.get(row.id,{})
		if card.get("id")!=row.source[2]:
			card = {}
		var info := {"name":card.get("name",row.name),"color":card.get("color",Color.WHITE)}
		rows.add_offer(info,price_label(row))
		if row.get("duration_ms",0)>0:
			set_process(true)
	next_tick = 0
	select(-1)

func price_label(row:Dictionary,elapsed:int=0) -> String:
	return Sale.label(price_text(row),row,elapsed)

func price_text(row:Dictionary,quantity:int=1,total:bool=false) -> String:
	if row.guild_cost>0:
		return "%d Bang cống"%(row.guild_cost*quantity)
	if row.shop.listing[11]>0:
		return "%d %s"%[row.shop.listing[12]*quantity,row.exchange]
	# Only the unit and crossed-out prices use high denominations.
	if total:
		return "%d %s"%[row.price*quantity,unit]
	var price := "%s %s"%[row.unit_text,unit]
	if row.discount:
		price += " (gốc %s)"%row.old_text
	return price

func _process(_dt:float):
	var elapsed := Time.get_ticks_msec()-sale_start
	if elapsed<next_tick:
		return
	var seconds := floori(elapsed/1000.0)
	next_tick = (seconds+1)*1000
	var live := false
	for i in offers.size():
		var row:Dictionary = offers[i]
		if row.get("duration_ms",0)>0:
			rows.set_item_text(i,price_label(row,seconds))
			if elapsed<row.duration_ms:
				live = true
	set_process(live)

func select(index:int):
	input.close()
	selected = index if index>=0 and index<offers.size() else -1
	count = 1
	refresh()

func dismiss():
	rows.deselect_all()
	select(-1)

func open_quantity():
	if selected>=0:
		input.ask("Nhập số lượng mua",1,maxi(1,offers[selected].maximum),1)

func accept_quantity():
	var text := input.take()
	if text.is_empty() or selected<0:
		return
	if text.to_int()>offers[selected].maximum:
		refresh()
		events.append({"op":"token_notice","text":"Số tiền mang theo không đủ!"})
		return
	enter_quantity(text.to_int())

func enter_quantity(value:float):
	if selected<0:
		return
	var limit:int = offers[selected].maximum
	if limit>0:
		count = clampi(int(value),1,limit)
	refresh()

func change(step:int):
	if selected>=0 and count+step>=1 and (step<0 or count+step<=offers[selected].maximum):
		count += step
		refresh()

func refresh():
	if section!=0:
		return
	for node in [less,more,inspect,buy,cancel,input]:
		node.visible = selected>=0
	preview.hide()
	product.hide()
	if selected<0:
		detail.text = "Chọn vật phẩm"
		return
	var offer:Dictionary = offers[selected]
	var allowed:bool = offer.exists and count>=1 and count<=offer.maximum
	buy.disabled = not allowed
	less.disabled = count<=1
	more.disabled = count>=offer.maximum
	input.set_block_signals(true)
	input.max_value = maxi(count,offer.maximum)
	input.value = count
	input.refresh()
	input.set_block_signals(false)
	if cards.has(offer.id) and cards[offer.id].get("id")==offer.source[2]:
		preview.display(cards[offer.id],textures,false)
		preview.show()
	var total := price_text(offer,count,true) if allowed else "Không đủ"
	var info:Dictionary = rows.get_item_metadata(selected)
	product.text = info.name
	product.add_theme_color_override("font_color",info.color)
	product.show()
	detail.text = "%s\nTổng giá %s"%[price_text(offer),total]

func confirm():
	if input.dialog.visible or section!=0 or selected<0 or buy.disabled:
		return
	events.append({"op":"shop","action":"buy","id":offers[selected].id,"count":count})
	dismiss()
