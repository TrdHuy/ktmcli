extends Control

var launch := Button.new()
var panel := Panel.new()
var purse = preload("money_grid.gd").new(15,[2,3])
var tabs := OptionButton.new()
const Shelf = preload("token_shelf.gd")
const Fit = preload("fit_text.gd")
var offers := Shelf.new()
var scroll := ScrollContainer.new()
var textures := {}
var preview := preload("item_box.gd").new()
var unit:RichTextLabel
var less := Button.new()
var more := Button.new()
var details := Button.new()
var picker = preload("select_item.gd").new()
var picked := {}
var coupon_changed := false
var blocker := Control.new()
var counter := Label.new()
var prev := Button.new()
var next := Button.new()
var events := []
var catalog := {}
var section := 1
var page := 0
var order := Panel.new()
var count := preload("number_picker.gd").new()
var coupon := Button.new()
var total := Label.new()
var total_icon := TextureRect.new()
var purchase := Button.new()
var item := {}
var store := 0
# Khung dựng từ prefab, null khi gói nội dung chưa có: lúc đó dùng bảng vẽ bằng code.
var window
var plain := []                                             # phần của bảng cũ, ẩn khi có khung mới
var backing:Button
# Hình của bộ Thủy Mặc hộp mua cần, xem kit.gd. Khung lớn có danh sách riêng ở token_window.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/khung_hop_thoai","chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/nut_them","chung/nut_tru",
	"chung/o_nhap","chung/dong","chung/bac","chung/khoa","chung/nut_dong"]
var kit:Kit
var coins := {}
var shown := 0                                              # số món hoặc gói nạp đang hiện

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Kỳ trân các"
	launch.position = Vector2(670,230)
	launch.size = Vector2(126,45)
	launch.pressed.connect(func():events.append({"op":"shop","action":"catalog"}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(900,480)
	panel.add_child(purse)
	purse.position = Vector2(15,410)
	purse.size = Vector2(870,43)
	purse.add_theme_constant_override("h_separation",454)
	for entry in [[1,"Đồng",15],[2,"Đồng khóa",160],[3,"Gói nạp",305],[0,"Đóng",750]]:
		var button := Button.new()
		panel.add_child(button)
		button.text = entry[1]
		button.position = Vector2(entry[2],12)
		button.size = Vector2(135,48)
		button.pressed.connect(change.bind(entry[0]))
		plain.append(button)
	for node in [tabs,scroll,counter,prev,next]:
		panel.add_child(node)
	plain.append_array([purse,tabs,scroll,counter,prev,next])
	tabs.position = Vector2(460,12)
	tabs.size = Vector2(262,48)
	tabs.item_selected.connect(func(_index):display(0))
	scroll.position = Vector2(15,75)
	scroll.size = Vector2(870,320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	offers.columns = 3
	scroll.add_child(offers)
	prev.position = Vector2(245,406)
	next.position = Vector2(520,406)
	counter.position = Vector2(425,420)
	prev.size = Vector2(130,48)
	next.size = prev.size
	prev.text = "Trang trước"
	next.text = "Trang sau"
	prev.pressed.connect(func():display(page-1))
	next.pressed.connect(func():display(page+1))
	panel.add_child(blocker)
	blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	blocker.hide()
	panel.add_child(order)
	order.position = Vector2(170,82)
	order.size = Vector2(560,308)
	order.hide()
	order.visibility_changed.connect(func():blocker.visible = order.visible)
	var cancel := Button.new()
	backing = cancel
	for node in [preview,less,more,count,coupon,details,total,purchase,cancel]:
		order.add_child(node)
	preview.position = Vector2(24,16)
	preview.pressed.connect(func():inspect(item,true))
	unit = Shelf.cost_label(order,Vector2(124,22),410)
	count.position = Vector2(178,55)
	count.size = Vector2(148,44)
	count.min_value = 1
	count.tooltip_text = "Nhập số lượng mua"
	count.button.pressed.connect(func():count.ask("Nhập số lượng mua",1,maxi(1,item.maximum),1))
	count.dialog.accept.pressed.connect(func():
		var text := count.take()
		if text:
			submit_quantity(text))
	count.value_changed.connect(func(_value):refresh())
	for pair in [[less,"−",124,-1],[more,"+",332,1]]:
		var button:Button = pair[0]
		button.position = Vector2(pair[2],55)
		button.size = Vector2(48,44)
		button.text = pair[1]
		button.pressed.connect(adjust.bind(pair[3]))
	coupon.position = Vector2(24,114)
	coupon.size = Vector2(338,46)
	coupon.tooltip_text = "Chọn phiếu giảm giá"
	coupon.clip_text = true
	coupon.expand_icon = true
	coupon.pressed.connect(open_coupons)
	order.add_child(picker)
	picker.scale = Vector2.ONE*0.75
	picker.position = (order.size-picker.size*picker.scale)/2
	order.hidden.connect(picker.hide)
	details.position = Vector2(370,114)
	details.size = Vector2(162,46)
	details.text = "Xem phiếu"
	details.pressed.connect(inspect_coupon)
	order.add_child(total_icon)
	total_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	total_icon.position = Vector2(24,176)
	total_icon.size = Vector2(28,28)
	total.position = Vector2(60,176)
	total.size = Vector2(476,50)
	total.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	purchase.position = Vector2(292,234)
	purchase.size = Vector2(244,54)
	purchase.text = "Đồng ý"
	purchase.pressed.connect(confirm)
	cancel.position = Vector2(24,234)
	cancel.size = purchase.size
	cancel.text = "Hủy"
	cancel.pressed.connect(order.hide)
	panel.visibility_changed.connect(func():
		if not panel.visible:
			close())

# Đổi sang khung dựng từ prefab. Hộp xác nhận mua giữ nguyên, đặt giữa khung.
func dress(layout_data:Dictionary,next:Kit=null):
	if window or layout_data.is_empty():
		return
	var frame := preload("token_window.gd").new()
	frame.ink(next)
	if not frame.build(layout_data):
		push_warning("Bố cục Kỳ Trân Các trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		frame.free()
		return
	window = frame
	if frame.kit and next.ready(ART):
		ink(next)
	for node in plain:
		node.hide()
	purse = window
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.add_child(window)
	panel.move_child(window,0)
	var shade := ColorRect.new()
	shade.color = Color(0,0,0,0.51)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	blocker.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	window.press(window.CLOSE).pressed.connect(change.bind(0))
	for key in window.SECTIONS:
		window.press(window.SECTIONS[key]).pressed.connect(change.bind(key))
	window.press(window.PREV).pressed.connect(func():display(page-1))
	window.press(window.NEXT).pressed.connect(func():display(page+1))
	layout(get_viewport_rect().size)

# Hộp mua theo bộ Thủy Mặc, không đổi chỗ hay cỡ của nút và ô.
func ink(next:Kit):
	kit = next
	coins = kit.coins()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.popup(order)
	kit.cell(preview)
	kit.write(unit,Kit.TEXT,18)
	kit.symbol(less,"chung/nut_tru",44)
	kit.symbol(more,"chung/nut_them",44)
	for row in [[count.button,"o_nhap",24],[coupon,"nut_phu",18],[details,"nut_phu",21],[purchase,"nut_chinh",26],[backing,"nut_phu",26]]:
		kit.button(row[0],"chung/"+row[1],row[2],Kit.CREAM if row[1]=="nut_chinh" else Kit.INK)
	kit.write(total,Kit.TEXT,20)
	total_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picker.dress(kit)

func layout(view:Vector2):
	if not window:
		panel.position = (view-panel.size)/2
		return
	panel.position = Vector2.ZERO
	panel.size = view
	window.layout(view)
	order.position = (view-order.size)/2

func open(data:Dictionary,images:Dictionary={}):
	catalog = data
	textures = images.merged(coins,true)
	panel.show()
	change(1)

func close():
	if catalog:
		events.append({"op":"shop","action":"close_catalog"})
	order.hide()
	offers.clear()
	shown = 0
	if window:
		window.empty_all()
	picked = {}
	coupon.icon = null
	preview.icon = null
	total_icon.texture = null
	item = {}
	catalog = {}
	textures = {}

func change(value:int):
	order.hide()
	if not value:
		panel.hide()
		if catalog:
			close()
		return
	section = value
	tabs.clear()
	for node in [tabs,counter,prev,next]:
		node.visible = section!=3 and not window
	if section!=3:
		for tab in catalog[section]:
			tabs.add_item(tab.name)
	if window:
		window.show_section(section)
		var buttons:Array = window.show_shops([] if section==3 else catalog[section].map(func(tab):return tab.name))
		for i in buttons.size():
			buttons[i].pressed.connect(open_shop.bind(i))
		window.choose_shop(tabs.selected)
	display(0)

func open_shop(index:int):
	tabs.select(index)
	if window:
		window.choose_shop(index)
	display(0)

func display(index:int):
	order.hide()
	offers.clear()
	shown = 0
	scroll.scroll_vertical = 0
	if section==3:
		shown = catalog[3].size()
		if window:
			window.empty(window.packs)
		for i in shown:
			var row = catalog[3][i]
			if row:
				var pack:Button = window.add_pack(row,textures) if window else offers.product(row,textures)
				pack.pressed.connect(select.bind(i))
		return
	var rows:Array = [] if tabs.selected<0 else catalog[section][tabs.selected].offers
	var pages := ceili(float(rows.size())/9)
	page = clampi(index,0,maxi(0,pages-1))
	prev.disabled = page==0
	next.disabled = page+1>=pages
	counter.text = "%d/%d"%[page+1,pages]
	shown = mini(rows.size()-page*9,9)
	if window:
		window.show_page(page,pages)
	for i in shown:
		var row:Dictionary = rows[page*9+i]
		if window and not row.exists:                       # Unity ẩn món không có trong bảng vật phẩm, các món sau dồn lên
			continue
		var parts := []
		if window:
			parts = window.add_offer(row,textures)
		else:
			var card := offers.offer(row,textures)
			parts = [card.get_child(0),card] if row.exists else []
		if parts:
			parts[0].pressed.connect(inspect.bind(row,false))
			parts[1].pressed.connect(select.bind(i))

func inspect(row:Dictionary,confirmation:bool):
	if not row:
		return
	var source:Dictionary = row.source.duplicate()
	if confirmation and row.limit not in [-1,3]:
		source[9] = mini(1,row.remaining)
	events.append({"op":"inspect_item","row":source,"shop":row.shop})

func inspect_coupon():
	if coupon_id()<0:
		return
	var choice:Dictionary = picked
	var action := {"op":"token_remove","id":choice.id}
	events.append({"op":"inspect_item","row":choice.source,"actions":[{"label":"Gỡ xuống","intent":action}]})

func remove_coupon(id:int):
	if order.visible and coupon_id()==id:
		picked = {}
		coupon_changed = true
		refresh()

func select(index:int):
	if not catalog or index<0:
		return
	if section==3:
		if index>=catalog[3].size() or not catalog[3][index]:
			events.append({"op":"token_notice","text":"Gói hàng không tồn tại!"})
			return
		events.append({"op":"shop","action":"pack","id":catalog[3][index].id})
		return
	if tabs.selected<0 or index>=shown:
		return
	var tab:Dictionary = catalog[section][tabs.selected]
	item = tab.offers[page*9+index]
	if not item.exists:
		order.hide()
		events.append({"op":"token_notice","text":"Vật phẩm không tồn tại trong hệ thống!"})
		return
	store = tab.id
	picker.hide()
	picked = {}
	coupon_changed = false
	count.close()
	count.set_value_no_signal(1)
	preview.display(item.card,textures,false)
	order.show()
	refresh()

func open_coupons():
	if not order.visible:
		return
	if picked:
		inspect_coupon()
		return
	picker.move_to_front()
	picker.open("Chọn phiếu giảm giá",catalog.coupons,textures)
	for i in catalog.coupons.size():
		picker.list.get_child(i).pressed.connect(choose_coupon.bind(catalog.coupons[i]))

func choose_coupon(entry:Dictionary):
	if not picker.visible or not order.visible:
		return
	picker.hide()
	picked = entry
	coupon_changed = true
	refresh()

func coupon_id() -> int:
	return picked.get("id",-1)

func submit_quantity(text:String):
	if not order.visible:
		return
	var value := int(text)
	if value<1 or value>item.maximum:
		events.append({"op":"token_notice","text":"Số tiền mang theo không đủ!"})
		return
	count.value = value

func adjust(delta:int):
	var value := int(count.value)+delta
	if value>0 and value<=item.maximum:
		count.value = value

func refresh():
	if not item or not order.visible:
		return
	var id := coupon_id()
	if not item.prices.has(id):
		# Do not submit at full price if the selected coupon left the bag.
		order.hide()
		return
	count.max_value = maxi(1,item.maximum)
	count.refresh()
	var amount := int(count.value)
	purchase.disabled = not item.exists or amount>item.maximum
	more.disabled = amount>=item.maximum
	less.disabled = amount<=1
	coupon.icon = Shelf.atlas(picked.icon,textures) if picked else null
	coupon.text = picked.name if picked else "Chọn phiếu giảm giá"
	coupon.add_theme_font_size_override("font_size",Fit.points(coupon.get_theme_font("font"),coupon.text,
		Vector2(coupon.size.x-coupon.size.y-16,INF),19 if kit else 16,8,false))   # tên phiếu có mức giảm, không được cắt
	details.disabled = id<0
	Shelf.draw_price(unit,item,textures,id,not coupon_changed and id<0,kit!=null)
	total_icon.texture = null if purchase.disabled else Shelf.payment_icon(item,textures)
	var bill:String = "Không đủ" if purchase.disabled else "%s × %d    •    %s"%[item.name,amount,Shelf.price(item,amount,id)]
	Fit.fit(total,bill,20 if kit else 16)
	var tint := Color("ff0f0f") if purchase.disabled else Color("ffdf3d")
	total.add_theme_color_override("font_color",Kit.shade(tint,Kit.GOLD) if kit else tint)

func confirm():
	if count.dialog.visible or not order.visible:
		return
	refresh()
	if purchase.disabled or not order.visible:
		return
	events.append({"op":"shop","action":"purchase","group":section,"store":store,"id":item.id,"count":int(count.value),"coupon":coupon_id()})
	order.hide()
