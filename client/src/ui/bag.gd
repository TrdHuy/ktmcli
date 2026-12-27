extends Panel

const ItemBox = preload("item_box.gd")
var prompt = preload("bag_prompt.gd").new()
var advertisement = preload("advertise_item.gd").new()
var pictures := {}
var balances := []
var deposits := {}
var count_refresh := Timer.new()
var count_text := ""
var events := []
var title := Label.new()
const CANVAS := Vector2(2230,1080)
const FRAME := Vector2(1090,1080)
var grid := preload("bag_slots.gd").new()
var sort_button := Button.new()
var sell := Button.new()
var close := preload("bag_close.gd").new()
var window:Texture2D
var scroll := ScrollContainer.new()
var selected := Label.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. RIMS theo phẩm chất: món thường, rồi trang bị xanh lá, lam, tím, từ cam trở lên.
const RIMS := ["chung/o_thuong","chung/o_tot","chung/o_hiem","chung/o_tran_quy","chung/o_tuyet_pham"]
const ART := RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_cong",
	"chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/dong","chung/bac","chung/khoa"]
const COINS := {"token_Icon_Bac":"chung/bac","token_Icon_BacKhoa":"chung/bac","token_Icon_Gold":"chung/dong","token_Icon_GoldKhoa":"chung/dong"}
var kit = null
var coins := {}

func _ready():
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("151c21f8")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)
	size = FRAME
	title.position = Vector2(70,107)
	title.size = Vector2(365,48)
	title.add_theme_color_override("font_color",Color("f7d68b"))
	title.add_theme_font_size_override("font_size",30)
	add_child(title)
	for action in [sell,sort_button]:
		add_child(action)
		action.position = Vector2(315 if action==sell else 70,980)
		action.size = Vector2(225,60)
		action.add_theme_font_size_override("font_size",28)
		action.text = "Bày bán" if action==sell else "Sắp xếp"
		action.accessibility_name = action.text
	sell.pressed.connect(func():events.append({"op":"stall","action":1}))
	sort_button.pressed.connect(func(): events.append({"op":"sort_bag"}))
	add_child(close)
	close.position = Vector2(960,0)
	close.size = Vector2(130,130)
	close.accessibility_name = "Đóng"
	close.pressed.connect(hide)
	add_child(scroll)
	scroll.position = Vector2(70,216.2467)
	scroll.size = Vector2(950,544.5568)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(grid)
	selected.position = Vector2(337,107)
	selected.size = Vector2(665,70)
	selected.add_theme_font_size_override("font_size",26)
	selected.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(selected)
	add_child(count_refresh)
	count_refresh.wait_time = 1.0
	count_refresh.timeout.connect(update_count)
	hidden.connect(close_grid)
	var origins := [Vector2(570,846),Vector2(570,774),Vector2(70,774),Vector2(70,846)]
	for i in 4:
		var value = preload("money_box.gd").new(28)
		var amount := HBoxContainer.new()
		amount.position = origins[i]
		amount.size = Vector2(450,60)
		add_child(amount)
		amount.add_child(value)
		balances.append(value)
		if i in [1,2]:
			# Both add-currency actions are dormant in the game controller.
			var add := Button.new()
			add.text = "+"
			add.custom_minimum_size = Vector2(60,60)
			add.tooltip_text = "Thêm bạc" if i==1 else "Thêm đồng"
			amount.add_child(add)
			deposits[i] = add
	add_child(advertisement)
	hidden.connect(advertisement.dismiss)
	advertisement.ok.pressed.connect(func():
		var action:Dictionary = advertisement.result()
		if action:
			events.append(action))
	add_child(prompt)
	hidden.connect(prompt.hide)
	prompt.popup.dialog.accept.pressed.connect(confirm_prompt)

# Chế độ khán giả: không bày bán, sắp xếp hay nạp tiền.
func read_only():
	for button in [sell,sort_button,deposits[1],deposits[2]]:
		button.hide()

func confirm_prompt():
	var request:Dictionary = prompt.result()
	if request:
		events.append(request)

# Thay hình và font, không đổi chỗ hay cỡ của nút, ô và vùng cuộn. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var heading := Label.new()
	heading.text = "Hành Trang"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit.write(heading,kit.TITLE,44,kit.CREAM)
	var paper = kit.picture("chung/nen",Rect2(20,46,1050,1012),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	paper.clip_contents = true
	var back := [paper,kit.panel("chung/khung",Rect2(0,22,1090,1056),0.5),kit.panel("chung/bien_tieu_de",Rect2(315,2,460,82)),
		kit.place(heading,Rect2(315,2,460,82)),kit.picture("chung/day_treo",Rect2(-14,104,46,168))]
	for i in back.size():
		add_child(back[i])
		move_child(back[i],i)
	kit.write(title,kit.TITLE,38)
	kit.write(selected,kit.TEXT,33,kit.ACCENT)
	kit.button(sort_button,"chung/nut_chinh",31)
	kit.button(sell,"chung/nut_phu",31,kit.INK)
	kit.symbol(close.graphic,"chung/nut_dong",74)
	for i in deposits:
		kit.symbol(deposits[i],"chung/nut_cong",56)
	for i in balances.size():
		kit.write(balances[i].value,kit.TEXT,33)
	for i in [0,3]:                                          # bạc khóa, đồng khóa
		balances[i].picture.add_child(kit.picture("chung/khoa",Rect2(18,14,22,24)))
	for key in COINS:
		coins[key] = kit.image(COINS[key])
	grid.rims = RIMS.map(func(key): return kit.box(key,0.36))
	grid.face = kit.font(kit.TEXT)

func style(rect:Rect2) -> StyleBoxTexture:
	var result := StyleBoxTexture.new()
	result.texture = window
	result.region_rect = rect
	return result

func artwork(sheet:Texture2D):
	if kit or not sheet or sheet==window or sheet.get_size()!=Vector2(972,1024):
		return
	window = sheet
	add_theme_stylebox_override("panel",style(Rect2(0,0,972,963)))
	for key in [sort_button,sell]:
		key.text = ""
		var texture := style(Rect2(0 if key==sort_button else 203,965,201,54))
		for state in ["normal","hover","pressed"]:
			key.add_theme_stylebox_override(state,texture)
	for button in [close.graphic,deposits[1],deposits[2]]:
		var icon := AtlasTexture.new()
		icon.atlas = sheet
		icon.region = Rect2(406,965,57,57) if button==close.graphic else Rect2(465,965,54,54)
		icon.filter_clip = true
		button.icon = icon
		button.flat = true
		button.text = ""
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

func layout(view:Vector2):
	var factor := minf(view.x/CANVAS.x,view.y/CANVAS.y)
	scale = Vector2.ONE*factor
	position = (view-FRAME*factor)/2

func close_grid():
	count_refresh.stop()
	clear_cells()

func clear_cells():
	grid.clear()

func before_update(changes:Array):
	for change in changes:
		if change.get("reload",false):
			# Reload empties every Unity slot before assigning the new bag order.
			clear_cells()
			return

func update_count():
	title.text = count_text

func display(data:Dictionary,textures:Dictionary):
	pictures = textures
	var refresh := visible
	selected.text = ""
	count_text = "Số ô:   %d/%d"%[data.used,data.capacity]
	artwork(textures.get("bag_window"))
	for cell in grid.display(data.capacity,data.slots,textures,refresh):
		cell.pressed.connect(show_item.bind(cell))
	if advertisement.visible and not current(advertisement.pending):
		advertisement.dismiss()
	if not refresh:
		update_count()
		count_refresh.start()
		scroll.scroll_horizontal = 0
	show()
	print("BAG_OPEN slots=",data.capacity," visible=",data.slots.size())

func show_item(button:ItemBox):
	var item:Dictionary = button.entry
	if not item or prompt.visible or advertisement.visible or button.disabled:
		return
	if item.has("source"):
		events.append({"op":"inspect_item","row":item.source,"actions":item.get("actions",[])})
	selected.text = ""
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
	selected.add_theme_color_override("font_color",kit.ACCENT if kit else Color.WHITE)
	if not item:
		selected.text = "Vật phẩm không tồn tại!"
		return
	# The unbound equipment prompt belongs to the item click. The action
	# permission is evaluated by the equip handler after confirmation.
	if intent.action=="equip" and intent.item.binding==0 and not intent.get("confirmed",false):
		prompt.ask(intent,"Trang bị hiện chưa khóa, sau khi mặc lên người sẽ khóa. Xác nhận mặc trang bị lên người?")
		return
	var operations := {"use":"sử dụng vật phẩm","equip":"thay đổi trang bị","discard":"vứt bỏ vật phẩm"}
	if not allowed and operations.has(intent.action):
		selected.text = "Trong trạng thái bị khống chế không thể %s!"%operations[intent.action]
		return
	if not intent.get("confirmed",false):
		match intent.action:
			"discard":
				prompt.ask(intent,item.name)
				return
			"split":
				prompt.ask(intent,"Nhập số lượng muốn tách")
				return
			"share":
				advertisement.present(intent,item,pictures,whisper)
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

func wallet(labels:Array,textures:Dictionary={}):
	for i in balances.size():
		balances[i].update_amount(i,labels,textures.merged(coins,true))
