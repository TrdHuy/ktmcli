extends Panel

var events := []
var purse = preload("money_grid.gd").new(13)
var grids := []
var scrolls := []
var headers := []
var note := Label.new()
var popup := preload("number_popup.gd").new()
var advertisement = preload("advertise_item.gd").new()
var pictures := {}
var selected := {}
var state := {}
var recipient := ""
var direction := 0
var close:Button
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa"]
var kit = null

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
	close = action("Đóng",901)
	close.pressed.connect(hide)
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
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var grid := preload("bag_slots.gd").new(5,68.0)
		grids.append(grid)
		scroll.add_child(grid)
		add_child(scroll)
	note.position = Vector2(22,493)
	note.size = Vector2(1012,28)
	note.clip_text = true
	add_child(note)
	add_child(popup)
	popup.dialog.cancel.pressed.connect(reset)
	popup.dialog.accept.pressed.connect(confirm)
	add_child(advertisement)
	advertisement.ok.pressed.connect(send_advertisement)
	advertisement.close.pressed.connect(reset)
	hidden.connect(reset)
	reset()

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.sheet(self,"Thương Khố")
	kit.rule(self,Rect2(519,101,16,387))
	for button in get_children():
		if button is Button and button!=close:
			kit.button(button,"chung/nut_phu" if button.text=="Sắp xếp" else "chung/nut_chinh",23,kit.INK if button.text=="Sắp xếp" else kit.CREAM)
	kit.symbol(close,"chung/nut_dong",46)
	for heading in headers:
		kit.write(heading,kit.TITLE,22)
		heading.position.y -= 5
	kit.write(note,kit.TEXT,20,kit.ACCENT)
	purse.dress(kit)
	for grid in grids:
		grid.rims = kit.rims()
		grid.face = kit.font(kit.BRIGHT)

func reset():
	advertisement.dismiss()
	selected = {}
	direction = 0
	popup.close()
	note.text = ""

func display(data:Dictionary,textures:Dictionary,whisper:String):
	state = data
	if data.open and not visible:
		reset()
		for scroll in scrolls:
			scroll.scroll_horizontal = 0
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
	var grid = grids[site]
	var animate:bool = site==0 and not state.open and not state.get("reload",false)
	if not animate and site==0:
		grid.clear()
	for cell in grid.display(data.capacity,data.slots,textures,animate):
		cell.pressed.connect(choose.bind(site,cell.get_index()))

func identity(site:int,index:int,item:Dictionary) -> Dictionary:
	return {"owner":state.owner,"site":site,"index":index,"db":item.db,"id":item.id,"count":item.count}

func matches(key:Dictionary) -> bool:
	if not visible or key.is_empty():
		return false
	var grid:Control = grids[key.site]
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
	if intent.action!="share" or not advertisement.visible:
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
	if not is_visible_in_tree():
		return
	reset()
	var available:int = state.money if sign>0 else state.silver
	if available<=0:
		note.text = "Không có bạc, không thể gửi vào thương khố!" if sign>0 else "Không có bạc, không thể rút ra khỏi thương khố!"
		return
	direction = sign
	var label := "Nhập số tiền cần gửi vào thương khố." if sign>0 else "Nhập số tiền muốn rút ra khỏi thương khố."
	popup.ask(label,1,available,1)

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
	var text := popup.take()
	if direction!=0 and not text.is_empty():
		events.append({"op":"warehouse","action":"money","amount":direction*text.to_int()})
		reset()
