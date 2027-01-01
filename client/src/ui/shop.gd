extends Panel

# The frame is laid out in the reference units and scaled like the forge panels.
const Art = preload("shop_art.gd")
const Fit = preload("fit_text.gd")
const Money = preload("money_box.gd")
const Sale = preload("sale_limit.gd")
const TABS := [["Btn_MuaVp","Mua VP"],["Btn_MuaLai","Bán VP"]]
var sale_start := 0
var next_tick := 0
var events := []

var board := Control.new()
var backdrop:TextureRect
var rows := preload("shop_shelf.gd").new()
var heading:Label
var close := Button.new()
var tabs := []
var offers := []
var counter = preload("npc_counter.gd").new()
var section := 0
var unit := ""
var balance = Money.new(32)
var balance_box := Panel.new()
var currency := -1
var amounts := []
var currency_art := {}

# Purchase prompt over the shelf.
var order := Control.new()
var order_frame := Panel.new()
var order_back:TextureRect
var order_title:Label
var product:Label
var unit_price:RichTextLabel
var total_price:RichTextLabel
var buy := Button.new()
var more := Button.new()
var less := Button.new()
var cancel := Button.new()
var input := preload("number_picker.gd").new()
var preview := preload("item_box.gd").new()

var selected := -1
var count := 1
var cards := {}
var textures := {}
var sheet:Texture2D
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa","chung/o_nhap",
	"chung/khung_hop_thoai","chung/cuon_nen","chung/cuon_num","chung/nut_nho","chung/o_dang_chon","chung/nut_them","chung/nut_tru",
	"chung/dong_ds","hoat-dong/the_hang","hoat-dong/dong_ho"]
var kit = null
var coins := {}

func _ready():
	hide()
	set_process(false)
	hidden.connect(func():
		set_process(false)
		events.append({"op":"shop","action":"close"}))
	add_child(board)
	board.size = Vector2(1588,1002)
	board.scale = Vector2.ONE*2/3
	size = board.size*board.scale
	backdrop = Art.picture(board,Rect2(0,0,1588,1002))
	heading = Art.caption(board,Rect2(170,11,1240,75),Color("08ff00"),40)
	heading.uppercase = true
	for i in TABS.size():
		var tab := Button.new()
		tab.focus_mode = FOCUS_NONE
		tab.pressed.connect(switch_to.bind(i))
		tab.add_theme_font_size_override("font_size",26)
		Art.place(board,tab,Rect2(51,112+i*155,95,152))
		tabs.append(tab)
	Art.place(board,rows,Rect2(197,108,1366,758))
	var tray := StyleBoxFlat.new()
	tray.bg_color = Color("0d0d0d")
	tray.border_color = Color("1f302a")
	tray.set_border_width_all(2)
	balance_box.add_theme_stylebox_override("panel",tray)
	Art.place(board,balance_box,Rect2(199,896,446,58))
	Art.place(balance_box,balance,Rect2(10,6,426,46))
	Art.place(board,counter,Rect2(178,86,1390,890))
	Art.place(board,close,Rect2(1506,20,64,64))
	close.pressed.connect(hide)
	build_order()
	artwork({})

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	backdrop.hide()
	kit.backdrop(board,"",Rect2(0,22,1588,980),760.0)
	kit.rule(board,Rect2(150,104,18,860))
	heading.uppercase = false
	heading.position = Vector2(494,2)                        # tên tiệm nằm trên biển
	heading.size = Vector2(600,82)
	kit.write(heading,kit.TITLE,44,kit.CREAM)
	coins = kit.coins()
	rows.kit = kit
	kit.scrollbar(rows.get_v_scroll_bar())
	balance_box.add_theme_stylebox_override("panel",kit.box("chung/o_nhap"))
	balance.largest = 36
	kit.write(balance.value,kit.TEXT,36)
	counter.dress(kit)
	kit.symbol(close,"chung/nut_dong",70)
	order_back.hide()
	kit.dialog(order_frame,0.55,Rect2(150,-24,400,76))
	order_title.position.y = -24
	order_title.size.y = 76
	kit.write(order_title,kit.TITLE,38,kit.CREAM)
	kit.cell(preview)
	for line in [unit_price,total_price]:
		kit.write(line,kit.TEXT,32)
	kit.write(product,kit.TEXT,34)
	kit.symbol(less,"chung/nut_tru",64)
	kit.symbol(more,"chung/nut_them",64)
	kit.symbol(cancel,"chung/nut_dong",64)
	kit.button(input.button,"chung/o_nhap",36,kit.INK)
	kit.button(buy,"chung/nut_chinh",42)
	buy.text = "Mua"
	mark_tab()

func build_order():
	Art.place(board,order,Rect2(0,0,1588,1002))
	var shade := ColorRect.new()
	shade.color = Color(0,0,0,0.4627451)
	Art.place(order,shade,Rect2(0,0,1588,1002))
	Art.place(order,order_frame,Rect2(444,268,700,466))
	order_back = Art.picture(order_frame,Rect2(0,0,700,466))
	order_title = Art.caption(order_frame,Rect2(180,12,340,56),Color("00ff5a"),36)
	order_title.text = "Mua Vật Phẩm"
	Art.place(order_frame,preview,Rect2(72,122,150,150))
	preview.pressed.connect(show_details)
	product = Art.caption(order_frame,Rect2(254,104,400,76),Color.WHITE,30,HORIZONTAL_ALIGNMENT_LEFT)
	unit_price = rows.price_line(order_frame,Rect2(254,186,410,42))
	total_price = rows.price_line(order_frame,Rect2(254,230,410,42))
	Art.place(order_frame,less,Rect2(80,296,70,70))
	Art.place(order_frame,input,Rect2(154,296,130,70))
	Art.place(order_frame,more,Rect2(288,296,70,70))
	Art.place(order_frame,buy,Rect2(402,281,220,100))
	Art.place(order_frame,cancel,Rect2(623,13,64,64))
	for button in [less,more,buy,cancel,close]:
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size",36)
	input.min_value = 1
	input.step = 1
	input.button.add_theme_font_size_override("font_size",36)
	input.button.pressed.connect(open_quantity)
	input.dialog.accept.pressed.connect(accept_quantity)
	input.value_changed.connect(enter_quantity)
	less.pressed.connect(change.bind(-1))
	more.pressed.connect(change.bind(1))
	buy.pressed.connect(confirm)
	cancel.pressed.connect(dismiss)
	order.hide()

func artwork(images:Dictionary):
	sheet = images.get("shop")
	if kit:
		return
	backdrop.texture = Art.image(images,"Background")
	order_back.texture = Art.image(images,"Background__Show_VP")
	order_title.visible = sheet==null
	if sheet:
		add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		order_frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	elif not order_frame.has_theme_stylebox_override("panel"):
		var plain := StyleBoxFlat.new()
		plain.bg_color = Color("24221d")
		plain.border_color = Color("aa8850")
		plain.set_border_width_all(3)
		order_frame.add_theme_stylebox_override("panel",plain)
	Art.skin(close,images,"Btn_Close","×")
	Art.skin(cancel,images,"Btn_Close","×")
	Art.skin(less,images,"Icon_mins_active","−","Icon_mins")
	Art.skin(more,images,"Icon_plus_active","+","Icon_plus")
	Art.skin(buy,images,"Btn_Mua","Mua")
	if sheet:
		Art.skin(input.button,images,"Input_SL_VP","")
		input.refresh()
	counter.artwork(images)
	mark_tab()

func mark_tab():
	for i in tabs.size():
		var active := i==section
		if kit:
			tabs[i].text = TABS[i][1].replace(" ","\n")
			kit.button(tabs[i],"chung/o_dang_chon" if active else "chung/nut_nho",30,Color("ffe38a") if active else kit.CREAM)
			continue
		Art.skin(tabs[i],{"shop":sheet} if sheet else {},TABS[i][0]+("_Active" if active else ""),TABS[i][1])
		tabs[i].add_theme_color_override("font_color",Color("fff600") if active else Color.WHITE)

func wallet(labels:Array,art:Dictionary):
	amounts = labels
	currency_art = art.merged(coins,true)
	if art.get("shop")!=sheet:
		artwork(art)
	balance.update_amount(currency,amounts,currency_art)
	counter.purse.wallet(labels,art)

func show_details():
	if section==0:
		inspect_offer(selected)

func inspect_offer(index:int):
	if index>=0 and index<offers.size():
		var item:Dictionary = offers[index]
		events.append({"op":"inspect_item","row":item.source,"shop":item.get("shop",{})})

func display(state:Dictionary):
	# Sell and buyback replies change the stock only. The open buy tab
	# keeps its item selection, quantity and sale deadline.
	if not state.open:
		for i in mini(offers.size(),state.offers.size()):
			if offers[i].id==state.offers[i].id:
				offers[i].maximum = state.offers[i].maximum
				offers[i].goal = state.offers[i].get("goal",0)       # vừa mua đủ hoặc vừa bán mất món cần mua
		refresh()
		return
	show()
	Fit.fit(heading,state.name,44 if kit else 40)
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
	mark_tab()
	counter.visible = section==1
	balance.visible = section==0
	balance_box.visible = section==0
	rows.visible = section==0
	set_process(false)
	if section==1:
		select(-1)
		return
	var images := pictures()
	rows.clear()
	for row in offers:
		rows.add_offer(row,card_of(row),images,price_parts(row,images))
		if row.get("duration_ms",0)>0:
			set_process(true)
	next_tick = 0
	select(-1)
	rows.show_goal()

# Hình món và hình tiền dùng trên kệ và trong hộp mua.
func pictures() -> Dictionary:
	return currency_art.merged(textures,true).merged(coins,true)

# A listing number can return with another item before its preview arrives.
func card_of(row:Dictionary) -> Dictionary:
	var card:Dictionary = cards.get(row.id,{})
	if card and card.get("id")==row.source[2]:
		return card
	return {"id":row.source[2],"name":row.name,"color":Color.WHITE,"count":1,"icon":[]}

# Only the unit and crossed-out prices use high denominations. A quantity asks for the total.
func price_parts(row:Dictionary,images:Dictionary,quantity:=0) -> Dictionary:
	if row.guild_cost>0:
		return {"now":str(row.guild_cost*maxi(1,quantity)),"unit":"Bang cống","old":"","icon":null}
	if row.shop.listing[11]>0:
		var box:Array = card_of(row).get("payment",[])
		var item := preload("token_shelf.gd").atlas(box,images)
		return {"now":str(row.shop.listing[12]*maxi(1,quantity)),"unit":"" if item else row.exchange,"old":"","icon":item}
	var coin:Texture2D = Money.sprite(currency,images)
	return {"now":str(row.price*quantity) if quantity else row.unit_text,"unit":"" if coin else unit,
		"old":row.old_text if row.discount and not quantity else "","icon":coin}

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
			rows.advance(i,seconds)
			if elapsed<row.duration_ms:
				live = true
	set_process(live)

func handle_shelf():
	var taps:Array = rows.events
	rows.events = []
	for tap in taps:
		if tap.op=="pick":
			select(tap.index)
		else:
			inspect_offer(tap.index)

func select(index:int):
	input.close()
	selected = index if index>=0 and index<offers.size() else -1
	count = 1
	refresh()

func dismiss():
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

# Đang chọn món nhiệm vụ mà số lượng còn thiếu.
func lacking() -> bool:
	return selected>=0 and count<offers[selected].get("goal",0)

func change(step:int):
	if selected>=0 and count+step>=1 and (step<0 or count+step<=offers[selected].maximum):
		count += step
		refresh()

func refresh():
	order.visible = section==0 and selected>=0
	if not order.visible:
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
	var card := card_of(offer)
	preview.display(card,textures,false)
	preview.visible = card.has("source")
	Fit.fit(product,card.name,34 if kit else 30)
	product.add_theme_color_override("font_color",kit.tone(card.color) if kit else card.color)
	var images := pictures()
	var total := price_parts(offer,images,count) if allowed else {"now":"Không đủ","unit":"","old":"","icon":null,"color":Color("ff0f0f")}
	rows.draw_price(unit_price,"Đơn giá: ",price_parts(offer,images),32 if kit else 28,HORIZONTAL_ALIGNMENT_LEFT,rows.PAPERED if kit else rows.ORIGINAL)
	rows.draw_price(total_price,"Tổng tiền: ",total,32 if kit else 28,HORIZONTAL_ALIGNMENT_LEFT,rows.PAPERED if kit else rows.ORIGINAL)

func quote() -> String:
	return unit_price.get_parsed_text()+"\n"+total_price.get_parsed_text()

func confirm():
	if input.dialog.visible or section!=0 or selected<0 or buy.disabled:
		return
	events.append({"op":"shop","action":"buy","id":offers[selected].id,"count":count})
	dismiss()
