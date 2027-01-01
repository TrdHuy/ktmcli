extends Panel

const Spans = preload("name_spans.gd")
const ItemBox = preload("item_box.gd")
var events := []
var purse = preload("money_grid.gd").new(13)
var inventory := preload("bag_slots.gd").new(4,66.0)
var offer := GridContainer.new()
var received := GridContainer.new()
var scroll := ScrollContainer.new()
var mine := Label.new()
var partner := Label.new()
var own_money := Label.new()
var their_money := Label.new()
var tax := Label.new()
var change := Button.new()
var confirm := Button.new()
var finish := Button.new()
var cancel := Button.new()
var popup := preload("number_popup.gd").new()
var dialog = popup.dialog
var available := 0
var state := {}
var title := Label.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa","chung/nut_nguy_hiem"]
var kit = null

func _ready():
	hide()
	size = Vector2(960,490)
	add_child(purse)
	purse.position = Vector2(20,393)
	purse.size = Vector2(303,74)
	title.text = "Túi đồ"
	for row in [[title,22,15,298,52],[mine,342,15,242,52],[partner,342,218,390,46],[cancel,770,15,170,52],
			[scroll,20,76,303,310],[offer,342,72,360,140],[received,342,265,360,140],
			[own_money,730,76,215,60],[their_money,730,265,215,60],[tax,730,333,215,60],
			[change,730,152,190,52],[confirm,521,420,200,52],[finish,740,420,200,52]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(inventory)
	offer.columns = 5
	received.columns = 5
	partner.clip_text = true
	for amount in [own_money,their_money,tax]:
		amount.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cancel.text = "Đóng"
	change.text = "Đặt bạc"
	confirm.text = "Xác nhận"
	finish.text = "Giao dịch"
	cancel.pressed.connect(func(): send(4); hide())
	change.pressed.connect(input_money)
	confirm.pressed.connect(lock)
	finish.pressed.connect(exchange)
	add_child(popup)
	dialog.accept.pressed.connect(set_money)
	hidden.connect(popup.close)

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.sheet(self,"Giao Dịch")
	kit.rule(self,Rect2(325,72,16,390))
	kit.rule(self,Rect2(342,208,590,14))
	for line in [title,mine,partner]:
		kit.write(line,kit.TITLE,24)
	for line in [own_money,their_money,tax]:
		kit.write(line,kit.TEXT,21)
		line.add_theme_constant_override("line_spacing",-6)
	kit.button(change,"chung/nut_phu",24,kit.INK)
	kit.button(confirm,"chung/nut_chinh",25)
	kit.button(finish,"chung/nut_nguy_hiem",25)
	kit.symbol(cancel,"chung/nut_dong",46)
	purse.dress(kit)
	inventory.rims = kit.rims()
	inventory.face = kit.font(kit.BRIGHT)

func input_money():
	if not change.disabled and is_visible_in_tree():
		popup.ask("Nhập số tiền bạc giao dịch.",0,available,0)

func set_money():
	var text := popup.take()
	if text.is_empty() or change.disabled:
		return
	if text.to_int()>available:
		notice("Số bạc mang theo không đủ!")
	else:
		send(7,{"amount":text.to_int()})

func notice(text:String):
	events.append({"op":"trade","warning":text})

func lock():
	if not state.get("valid"):
		notice("Dữ liệu phiên giao dịch không tồn tại!")
	elif not confirm.disabled:
		send(9)
		confirm.disabled = true
		change.disabled = true

func exchange():
	if not state.get("valid"):
		notice("Dữ liệu phiên giao dịch không tồn tại!")
	elif not state.ready:
		notice("Cần cả 2 bên xác nhận mới có thể tiến hành giao dịch!")
	elif not finish.disabled:
		send(11)
		finish.disabled = true

func send(action:int,data:Dictionary={}):
	if state.has("ticket"):
		events.append({"op":"trade","action":action,"ticket":state.ticket}.merged(data))

func fill(grid:GridContainer,data:Dictionary,textures:Dictionary,action:int):
	while grid.get_child_count()>data.capacity:
		grid.get_child(-1).free()
	for index in data.capacity:
		if index==grid.get_child_count():
			var slot := Control.new()
			slot.custom_minimum_size = Vector2(66,66)
			grid.add_child(slot)
			var cell := ItemBox.new()
			slot.add_child(cell)
			if kit:
				kit.cell(cell)
			cell.size = Vector2(80,80)
			cell.scale = Vector2(0.825,0.825)
			cell.pressed.connect(inspect.bind(cell,action))
		var button:ItemBox = grid.get_child(index).get_child(0)
		button.display(data.slots.get(index,{}),textures,false)
		button.tooltip_text = button.entry.get("name","")

func inspect(cell:ItemBox,action:int):
	if not cell.entry or not state:
		return
	var source:Dictionary = cell.entry.source
	var actions := []
	if action==6 or (action==5 and source[10]!=1):
		var item := {"id":source[1],"amount":source[9],"locked":source[10]==1}
		var order := {"op":"trade","action":action,"ticket":state.ticket,"row":item}
		actions.append({"label":"Đặt lên" if action==5 else "Gỡ xuống","intent":order})
	events.append({"op":"inspect_item","row":source,"actions":actions})

func set_inventory(data:Dictionary,textures:Dictionary={}):
	state.bag = data
	for cell in inventory.display(data.capacity,data.slots,textures,false):
		cell.pressed.connect(inspect.bind(cell,5))
	for cell in inventory.get_children():
		cell.tooltip_text = cell.entry.get("name","")

func item_warning(intent:Dictionary) -> String:
	if visible and intent.ticket==state.ticket:
		var current:Dictionary = state.bag if intent.action==5 else state.mine
		for cell in current.slots.values():
			if cell.source[1]!=intent.row.id or cell.source[9]<=0:
				continue
			if intent.action==5 and cell.source[10]==1:
				return "Vật phẩm đã khóa, không thể đặt lên!"
			return ""
	return "Vật phẩm không tồn tại!"

func display(data:Dictionary,textures:Dictionary={}):
	if not data.open:
		state = {}
		hide()
		return
	if not visible or data.ticket!=state.get("ticket"):
		scroll.scroll_horizontal = 0
		popup.close()
	state = data
	available = data.available
	mine.text = "Bạn đặt"+("    ✓ Đã xác nhận" if data.confirmed else "")
	partner.text = Spans.plain(data.name)+("    ✓ Đã xác nhận" if data.other else "")
	own_money.text = "Bạn đặt "+data.labels[0]+" bạc"
	their_money.text = "Nhận "+data.labels[1]+" bạc"
	tax.text = "Thuế "+data.labels[2]+" bạc"
	set_inventory(data.bag,textures)
	fill(offer,data.mine,textures,6)
	fill(received,data.theirs,textures,0)
	if data.full:
		notice("Danh sách vật phẩm giao dịch đã đầy!")
	change.disabled = data.fixed
	confirm.disabled = data.fixed
	finish.disabled = not data.ready
	if data.fixed:
		popup.close()
	show()
