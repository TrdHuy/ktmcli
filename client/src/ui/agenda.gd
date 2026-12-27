extends Control

var open := Button.new()
var panel := Panel.new()
var days := HBoxContainer.new()
var list := VBoxContainer.new()
var events := []
var rows := []
const ItemBox = preload("item_box.gd")
var scroll := ScrollContainer.new()
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_phu","chung/nut_chinh","chung/nut_khoa",
	"chung/tab_ngang","chung/tab_ngang_chon","chung/dong_ds","chung/cuon_nen","chung/cuon_num"]
var kit = null

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	open.text = "Hoạt động"
	open.position = Vector2(412,130)
	open.size = Vector2(122,45)
	open.pressed.connect(select.bind(0))
	add_child(open)
	add_child(panel)
	panel.hide()
	panel.hidden.connect(clear_rows)
	panel.size = Vector2(1000,560)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	panel.add_child(close)
	close.size = Vector2(108,51)
	close.position = Vector2(860,21)
	panel.add_child(days)
	days.position = Vector2(28,21)
	var group := ButtonGroup.new()
	for day in range(2,9):
		var button := Button.new()
		button.text = "Chủ nhật" if day==8 else "Thứ %d"%day
		button.custom_minimum_size = Vector2(111,51)
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(select.bind(day))
		days.add_child(button)
	panel.add_child(scroll)
	scroll.position = Vector2(24,94)
	scroll.size = Vector2(952,442)
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func dress(next:Kit):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.sheet(panel,"Hoạt Động")
	for button in panel.get_children():
		if button is Button:
			kit.button(button,"chung/nut_phu",25,Kit.INK)
	for day in days.get_children():
		kit.tab(day,23)
	kit.scrollbar(scroll.get_v_scroll_bar())

# Một dòng của danh sách. Chữ đứng giữa dòng, cột đầu lùi vào cho khỏi đè viền.
func ink(row:Dictionary):
	kit.lining(row.line,"chung/dong_ds",0.45,1)
	for text in [row.title,row.time,row.level,row.state]:
		kit.write(text,Kit.TEXT,20)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var margin := StyleBoxEmpty.new()
	margin.content_margin_left = 34
	row.title.add_theme_stylebox_override("normal",margin)
	kit.button(row.button,"chung/nut_chinh",22)
	kit.scrollbar(row.goods.get_h_scroll_bar())

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func select(day:int):
	if day==0 and (panel.visible or events.has({"op":"agenda","day":0})):
		return
	events.append({"op":"agenda","day":day})

func join(index:int):
	var entry:Dictionary = rows[index].data
	if entry and entry.state==0:
		events.append({"op":"world_travel","activity":entry.id,"destination":entry.map,"npc":entry.npc})

func inspect(cell:ItemBox):
	if cell.entry:
		events.append({"op":"inspect_item","row":cell.entry.source})

func label(width:int) -> Label:
	var text := Label.new()
	text.custom_minimum_size = Vector2(width,60)
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.clip_text = true
	return text

func add_row():
	var line := HBoxContainer.new()
	list.add_child(line)
	var goods := ScrollContainer.new()
	goods.custom_minimum_size = Vector2(220,60)
	goods.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cells := HBoxContainer.new()
	goods.add_child(cells)
	var button := Button.new()
	button.custom_minimum_size = Vector2(132,54)
	button.text = "Tham gia"
	button.pressed.connect(join.bind(rows.size()))
	var row := {"line":line,"title":label(246),"time":label(150),"level":label(154),
		"goods":goods,"cells":cells,"state":label(132),"button":button,"data":{},"items":[]}
	row.state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for child in [row.title,row.time,row.level,goods,row.state,button]:
		line.add_child(child)
	rows.append(row)
	if kit:
		ink(row)

func add_item(row:Dictionary):
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(44,44)
	row.cells.add_child(slot)
	var cell := ItemBox.new()
	slot.add_child(cell)
	cell.size = Vector2(80,80)
	cell.scale = Vector2(0.55,0.55)
	cell.pressed.connect(inspect.bind(cell))
	if kit:
		kit.cell(cell)
	row.items.append(cell)

func clear_rows():
	for row in rows:
		row.data = {}
		row.line.hide()
		for cell in row.items:
			cell.display({},{},false)
			cell.hide()
		for slot in row.cells.get_children():
			slot.hide()

func show_day(data:Dictionary,textures:Dictionary={}):
	clear_rows()
	panel.show()
	days.get_child(data.day-2).button_pressed = true
	scroll.scroll_vertical = 0
	for index in data.entries.size():
		if index==rows.size():
			add_row()
		var entry:Dictionary = data.entries[index]
		var row:Dictionary = rows[index]
		row.data = entry
		row.title.text = entry.name
		row.title.tooltip_text = entry.name
		row.time.text = entry.time
		row.level.text = "Yêu cầu cấp %d"%entry.level
		row.level.remove_theme_color_override("font_color")
		if entry.level>data.level:
			row.level.add_theme_color_override("font_color",Kit.ACCENT if kit else Color.RED)
		elif kit:
			row.level.add_theme_color_override("font_color",Kit.INK)
		row.button.visible = entry.state==0
		row.state.visible = not row.button.visible
		row.state.text = ["","Đang mở","Đã kết thúc","Chưa mở"][entry.state]
		var tint:Color = [Color.WHITE,Color.GREEN,Color.GRAY,Color.ORANGE][entry.state]
		row.state.add_theme_color_override("font_color",Kit.tone(tint) if kit else tint)
		row.goods.scroll_horizontal = 0
		for i in entry.rewards.size():
			if i==row.items.size():
				add_item(row)
			var cell:ItemBox = row.items[i]
			row.cells.get_child(i).show()
			cell.show()
			cell.display(entry.rewards[i],textures,false)
			cell.tooltip_text = entry.rewards[i].name
		row.line.show()
