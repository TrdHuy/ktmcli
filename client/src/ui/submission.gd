extends Control

const Box = preload("item_box.gd")
const Markup = preload("markup.gd")

var events := []
var panel := Panel.new()
var heading := RichTextLabel.new()
var description := RichTextLabel.new()
var detail := RichTextLabel.new()
var code := LineEdit.new()
var bag := ScrollContainer.new()
var cells := preload("bag_slots.gd").new()
var placed := Control.new()
var equipment:Box
var message_box := TextureRect.new()
var close := Button.new()
var send := Button.new()
var funds := []
var revision := 0
var preview := false
var textures := {}
var background := StyleBoxTexture.new()
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_khoa",
	"chung/khung_noi_dung","chung/duong_ke","chung/o_nhap","chung/bac","chung/dong","chung/khoa"]
var kit = null
var boards := []                                             # nền của bảng nộp vật phẩm, rồi của GiftCode

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _ready():
	hide()
	add_child(panel)
	close.text = "Đóng"
	close.pressed.connect(hide)
	send.text = "Đồng ý"
	send.pressed.connect(confirm)
	code.placeholder_text = "GiftCode"
	message_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(panel,message_box,Rect2(17,82,791,317))
	panel.add_child(heading)
	panel.add_child(close)
	panel.add_child(send)
	place(panel,description,Rect2(37,92,751,297))
	panel.add_child(detail)
	for label in [heading,description,detail]:
		label.bbcode_enabled = true
		label.add_theme_font_size_override("normal_font_size",30)
	place(panel,code,Rect2(80,180,675,65))
	bag.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	place(panel,bag,Rect2(846.5,128.3,688.38,544.56))
	bag.add_child(cells)
	place(panel,placed,Rect2(41.5,445,742,430))
	for index in 15:
		slot(placed,Vector2(index%5,floori(index/5.0))*155,index)
	equipment = slot(panel,Vector2(352.73,415.5),-1)
	for i in 4:
		var label = preload("money_box.gd").new(24)
		place(panel,label,Rect2(847 if i in [1,2] else 1205,760 if i>=2 else 842,337,60))
		funds.append(label)

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for extent in [Vector2(1588,1081),Vector2(834,505)]:
		var board := Control.new()
		panel.add_child(board)
		panel.move_child(board,0)
		kit.place(board,Rect2(Vector2.ZERO,extent))
		kit.backdrop(board,"",Rect2(-20,0 if boards else 14,extent.x+40,extent.y+(20 if boards else -14)),620 if not boards else 360)
		boards.append(board)
	kit.rule(boards[0],Rect2(816,100,20,920))
	boards[0].add_child(kit.panel("chung/khung_noi_dung",message_box.get_rect()))
	message_box.hide()
	for label in [description,detail]:
		kit.write(label,Kit.TEXT,34)
		label.add_theme_constant_override("line_separation",-4)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit.button(send,"chung/nut_chinh",34)
	kit.entry(code,28)
	cells.rims = kit.rims()
	cells.face = kit.font(Kit.TEXT)
	for button in placed.get_children()+[equipment]:
		kit.cell(button)
	for i in funds.size():
		funds[i].largest = 30
		funds[i].shared = 30
		kit.write(funds[i].value,Kit.TEXT,30)
		if i in [0,3]:                                       # bạc khóa, đồng khóa
			funds[i].picture.add_child(kit.picture("chung/khoa",Rect2(14,11,18,20)))

func ink(words) -> String:
	var written := Markup.colors(words if words else "")
	return Kit.on_paper(written) if kit else written

func slot(parent:Control,point:Vector2,index:int) -> Box:
	var button := Box.new()
	place(parent,button,Rect2(point,Vector2(120,120)))
	for state in ["normal","disabled"]:
		button.add_theme_stylebox_override(state,background)
	button.pressed.connect(inspect.bind(button,index,parent==cells))
	return button

func inspect(button:Box,index:int,put:bool):
	if not visible or code.visible or button.entry.is_empty():
		return
	var source:Dictionary = button.entry.source
	var action := {"op":"submission","action":"put" if put else "remove","id":source[1] if put else index,
		"submit_revision":revision}
	events.append({"op":"inspect_item","row":source,"submit_revision":revision,
		"actions":[{"label":"Đặt lên" if put else "Tháo xuống","intent":action}]})

func accepts(intent:Dictionary) -> bool:
	return visible and revision==intent.submit_revision

func confirm():
	events.append({"op":"submission","action":"send","gift":code.visible,"value":code.text,"submit_revision":revision})

func wallet(labels:Array):
	var pictures:Dictionary = textures.merged(kit.coins(),true) if kit else textures
	for i in funds.size():
		funds[i].update_amount(i,labels,pictures)

func layout(view:Vector2):
	size = view
	var ratio := 1.0 if code.visible else minf(view.x/2230.0,view.y/1080.0)
	panel.scale = Vector2.ONE*ratio
	panel.position = (view-panel.size*ratio)/2

func region(box:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = textures.submission
	image.region = box
	return image

func decorate(gift:bool):
	if kit:
		boards[0].visible = not gift
		boards[1].visible = gift
		send.text = "Đồng ý" if gift else "Xác nhận"
		return
	var skin:Texture2D = textures.get("submission")
	if gift or not skin:
		panel.remove_theme_stylebox_override("panel")
		close.icon = null
		send.icon = null
		close.text = "Đóng"
		send.text = "Đồng ý"
		close.flat = false
		send.flat = false
		message_box.hide()
		return
	var style := StyleBoxTexture.new()
	style.texture = skin
	style.region_rect = Rect2(0,0,1416,964)
	panel.add_theme_stylebox_override("panel",style)
	message_box.texture = region(Rect2(0,964,626,214))
	message_box.show()
	for button in [close,send]:
		button.flat = true
		button.text = ""
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.icon = region(Rect2(626,964,57,57))
	send.icon = region(Rect2(683,964,294,62))

func display(data:Dictionary,fresh:=false):
	var gift := data.is_empty()
	if gift and visible and code.visible:
		return
	revision += 1
	var gear:bool = data.get("include_gear",false)
	code.clear()
	code.visible = gift
	decorate(gift)
	panel.size = Vector2(834,505) if gift else Vector2(1588,1081)
	heading.position = Vector2(24,12) if gift else Vector2(196,17.54)
	heading.size = Vector2(600,48) if gift else Vector2(1192,57.46)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gift else HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("normal_font_size",22 if gift else 36)
	heading.add_theme_color_override("default_color",Color.WHITE if gift else Color("00ffa4"))
	heading.text = Markup.colors(data.get("title","GiftCode") if data.get("title","GiftCode") else "")
	if kit:
		kit.symbol(close,"chung/nut_dong",48 if gift else 64)   # hình lớn hơn nút thì nút phình ra
	close.position = Vector2(690,12) if gift else Vector2(1488,0)
	close.size = Vector2(122,48) if gift else Vector2(100,100)
	send.position = Vector2(597,432) if gift else Vector2(1207.5,934.5)
	send.size = Vector2(215,54) if gift else Vector2(330,70)
	if kit:                                                  # tiêu đề nằm trên biển, có thể nhiều màu do server gửi
		heading.size = Vector2(300 if gift else 520,82)
		heading.position = Vector2((panel.size.x-heading.size.x)/2,-20 if gift else -6)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kit.write(heading,Kit.TITLE,36 if gift else 42,Kit.CREAM)
	equipment.visible = gear
	for node in [description,detail,bag,placed]+funds:
		node.visible = not gift
	layout(size)
	if fresh or not visible:
		bag.scroll_horizontal = 0
	show()
	if gift:
		return
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL if gear else HORIZONTAL_ALIGNMENT_LEFT
	description.text = ink(data.get("message"))
	detail.position = Vector2(41.55,990.5 if gear else 929.9)
	detail.size = Vector2(742,50 if gear else 102)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gear else HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_color_override("default_color",Kit.INK if kit else (Color.WHITE if gear else Color("fffc00")))
	detail.text = ink(data.get("detail"))
	placed.position.y = 551.5 if gear else 445.7
	if textures.get("bag_effects"):
		background.texture = textures.bag_effects
		background.region_rect = Rect2(0,0,80,80)
	for cell in cells.display(data.capacity,data.bag,textures,false):
		cell.pressed.connect(inspect.bind(cell,cell.get_index(),true))
	for i in 15:
		placed.get_child(i).display(data.placed.get(i,{}),textures,false)
	equipment.display(data.placed.get(-1,{}),textures,false)
