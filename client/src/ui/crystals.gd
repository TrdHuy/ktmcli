extends Panel

const ItemBox = preload("item_box.gd")
const REFINE := 50138
var submit := Button.new()
var close := Button.new()
var events := []
var purse = preload("money_grid.gd").new(23)
var board := TextureRect.new()
var scroll := ScrollContainer.new()
var bag := preload("bag_slots.gd").new()
var slots := []
var products := []
var chances := []
var payments := []
var fee:Label
var state := {}
var sheet:Texture2D
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/duong_ke","chung/nut_dong","chung/nut_chinh",
	"chung/nut_khoa","chung/o_tron","chung/o_tron_co","chung/dong","chung/bac","chung/khoa","nhan-vat/mui_ten_luyen"]
var kit = null

func _ready():
	hide()
	size = Vector2(1920,1080)*2/3
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(board)
	board.scale = Vector2.ONE*2/3
	board.size = Vector2(1920,1080)
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	submit.pressed.connect(send)
	close.pressed.connect(hide)
	scroll.add_child(bag)
	for node in [scroll,close,submit,purse]:
		board.add_child(node)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	bag.rims = kit.rims()
	bag.face = kit.font(kit.BRIGHT)
	purse.dress(kit)

func region(x:int,y:int,w:int,h:int) -> Texture2D:
	if not sheet:
		return null
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = Rect2(x,y,w,h)
	return image

func place(node:Control,x:int,y:int,w:int,h:int):
	board.add_child(node)
	node.size = Vector2(w,h)
	node.position = Vector2(x,y)-node.size/2

func skin(button:Button,caption:String,image:Texture2D):
	if kit:
		button.text = caption
		if button==close:
			kit.symbol(close,"chung/nut_dong",close.size.y)
		else:
			kit.button(button,"chung/nut_chinh",34)
		return
	button.text = "" if image else caption
	for mode in ["normal","hover","pressed","disabled"]:
		if not image:
			button.remove_theme_stylebox_override(mode)
			continue
		var style := StyleBoxTexture.new()
		style.texture = image
		button.add_theme_stylebox_override(mode,style)

func label(text:String,x:int,y:int,w:int,h:int,font:=28,tint:="ffffff") -> Label:
	var line := Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size",font)
	line.add_theme_color_override("font_color",Color(tint))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(line,x,y,w,h)
	if kit:
		kit.relabel(line,text if text else "0")
	return line

func box(x:int,y:int,source:bool):
	var button := ItemBox.new()
	if kit:
		kit.cell(button)
	place(button,x,y,120,120)
	if source:
		button.pressed.connect(inspect.bind(true,slots.size()))
		slots.append(button)
	else:
		button.pressed.connect(inspect_product.bind(button))
		products.append(button)

func build_refine():
	place(close,1665,74,60,60)
	skin(close,"Đóng",region(834,2044,60,60))
	place(submit,1511,954,312,66)
	skin(submit,"Xác nhận" if kit else "Luyện hóa",region(894,2044,312,66))
	label("Trang bị chế (không khóa) từ cấp 7 trở lên và Phi Phong thời hạn còn lại trên 1 ngày có thể được tách thành một số lượng nhất định [Ngũ Hành Hồn Thạch].\nVới Phi Phong thì lượng [Ngũ Hành Hồn Thạch] nhận lại sẽ tương ứng số ngày còn lại có thể sử dụng Phi Phong.",606,291,646,250,24)
	label("Trang bị chế hoặc Phi Phong",430,548,250,74,26,"ffdd00")
	label("Ngũ Hành Hồn Thạch",751,565,300,40,26,"ffdd00")
	label("Chú ý: [Ngũ Hành Hồn Thạch] nhận được từ trang bị chế sẽ không khóa trong khi nhận được từ Phi Phong thì sẽ khóa.",596,907,627,115,24)
	box(430,693,true)
	box(751,693,false)
	if kit:
		board.add_child(kit.picture("nhan-vat/mui_ten_luyen",Rect2(540,643,104,90)))

func build_forge(mode:int):
	place(close,1704,48,64,64)
	skin(close,"Đóng",region(0,2044,64,64))
	if not kit:
		label("Tách Huyền Tinh" if mode else "Ghép Huyền Tinh",960,48,455,50,32,"fff261")
	if mode:
		place(submit,1156,990,320,65)
		skin(submit,"Tách Huyền Tinh",region(394,2044,320,65))
		label("Đặt vào trang bị muốn phân tách Huyền Tinh" if mode==-1 else "Đặt vào Huyền Tinh muốn tách",576,142,768,50)
		box(576,266,true)
		var source := "trang bị" if mode==-1 else "Huyền Tinh cấp cao"
		label("Chú ý: Tách từ %s đã khóa sẽ nhận Huyền Tinh khóa, chưa khóa sẽ nhận Huyền Tinh không khóa. Quá trình tách không mất phí."%source,576,410,646,112,26)
	else:
		place(submit,1168,992,330,70)
		skin(submit,"Ghép" if kit else "Ghép Huyền Tinh",region(64,2044,330,70))
		label("Sau khi ghép có tỷ lệ đạt được",576,142,768,50)
		var group := ButtonGroup.new()
		for i in 2:
			box(423+306*i,240,false)
			chances.append(label("",429+307*i,324,200,50,28,"00ff00"))
			var option := CheckBox.new()
			option.text = "Dùng bạc khóa" if i else "Dùng bạc thường"
			option.toggle_mode = true
			option.button_group = group
			option.add_theme_font_size_override("font_size",25)
			if sheet:
				option.add_theme_icon_override("radio_unchecked",region(714,2044,60,60))
				option.add_theme_icon_override("radio_checked",region(774,2044,60,60))
			if kit:
				kit.choice(option,30,50)
			option.pressed.connect(pay.bind(i==1))
			place(option,398+i*350,404,326,63)
			payments.append(option)
		label("Bạc cần:",411,470,239,40)
		fee = label("0",724,470,347,40,28,"ffff00")
		label("Chú ý: Khi sử dụng Bạc khóa hoặc Huyền Tinh Khóa, huyền tinh sau khi ghép cũng sẽ khóa.",576,546,646,96,26)
	for i in 15:
		box((300 if not mode else 296)+140*(i%5),(686 if not mode else 584)+140*(i/5),not mode)

func rebuild(mode:int,textures:Dictionary):
	for child in board.get_children():
		board.remove_child(child)
		if child not in [scroll,close,submit,purse]:
			child.free()
	slots.clear()
	products.clear()
	chances.clear()
	payments.clear()
	sheet = textures.get("crystals")
	close.icon = null                                        # hình của lần mở trước không được nới nút
	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.texture = region(0,1022 if mode==REFINE else 0,1501,1022) if not kit else null
	if not sheet and not kit:
		var backing := ColorRect.new()
		backing.color = Color("192332")
		place(backing,960,540,1588,1080)
	if mode==REFINE:
		place(bg,960,540,1501,1022)
		build_refine()
		place(purse,1335,826,660,130)
		place(scroll,1335,413,660,545)
	else:
		place(bg,960,540,1588,1080)
		build_forge(mode)
		place(purse,1358,847,705,137)
		place(scroll,1358,398,710,599)
	if kit:
		var area := Rect2(210,50,1501,1001) if mode==REFINE else Rect2(166,22,1588,1056)
		kit.backdrop(board,"Tách Trang Bị Chế" if mode==REFINE else ("Tách Huyền Tinh" if mode else "Ghép Huyền Tinh"),area,520.0)
		kit.rule(board,Rect2(968,area.position.y+80,22,area.size.y-120))
		kit.rule(board,Rect2(1000,738 if mode==REFINE else 736,area.end.x-1040,22))
	scroll.scroll_horizontal = 0

func inspect_product(button:ItemBox):
	var event := button.preview()
	if visible and event:
		events.append(event)

func inspect(input:bool,index:int):
	var entries:Dictionary = state.slots if input else state.bag
	if entries.has(index):
		events.append(entries[index].inspect)

func pay(bound:bool):
	events.append({"op":"crystals","action":"payment","owner":state.owner,"mode":state.mode,"bound":bound})

func send():
	events.append({"op":"crystals","action":"combine","owner":state.owner,"mode":state.mode,"keys":state.keys,"bound":state.bound})

func display(data:Dictionary,textures:Dictionary={},opening:=false):
	if opening or not visible or state.get("mode")!=data.mode:
		rebuild(data.mode,textures)
	state = data
	show()
	submit.disabled = not data.enabled
	submit.modulate = Color.WHITE if data.enabled or kit else Color("999999")
	if not data.mode:
		fee.text = data.fee
		payments[int(data.bound)].button_pressed = true
	for i in slots.size():
		slots[i].display(data.slots[i].cell if data.slots.has(i) else {},textures,false)
	for i in products.size():
		var product:Dictionary = data.products[i] if i<data.products.size() else {}
		products[i].display(product,textures,false)
		if i<chances.size():
			chances[i].text = product.get("chance","")
	var items := {}
	for index in data.bag:
		items[index] = data.bag[index].cell
	for button in bag.display(data.capacity,items,textures,false):
		button.pressed.connect(inspect.bind(false,button.get_index()))
