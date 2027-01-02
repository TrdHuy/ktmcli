extends Control

var launch := Button.new()
var panel := Panel.new()
var board := TextureRect.new()
var tabs := HBoxContainer.new()
var list := ScrollContainer.new()
var grid := GridContainer.new()
var points:Label
var apply := Button.new()
var keys := Button.new()
var close := Button.new()
var prompt := preload("decision_popup.gd").new()
var cells := []
const Fit = preload("fit_text.gd")
const Kit = preload("kit.gd")
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu",
	"chung/nut_khoa","chung/nut_tru","chung/nut_them","chung/tab_ngang","chung/tab_ngang_chon","chung/dong_ds","hud/vong_ky_nang"]
var kit = null
var caption:Label
var events := []
var sheet:Texture2D
var art := {}
var icons := {}
var last_scroll := 1.0
var selected := -1
# Chế độ khán giả: xem cấp kỹ năng, không cộng điểm hay đặt phím tắt.

func place(container:Control,node:Control,x:int,y:int,w:int,h:int):
	container.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)

func label(container:Control,x:int,y:int,width:int,height:int,font_size:int,color:String) -> Label:
	var text := Label.new()
	text.add_theme_font_size_override("font_size",font_size)
	text.add_theme_color_override("font_color",Color(color))
	text.clip_text = true
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(container,text,x,y,width,height)
	return text

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	place(self,launch,540,230,126,45)
	launch.text = "Kỹ năng"
	launch.pressed.connect(emit.bind("open"))
	add_child(panel)
	panel.hide()
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(panel,board,0,0,1588,999)
	board.scale = Vector2.ONE*2/3
	panel.size = board.size*board.scale
	add_child(prompt)
	prompt.dialog.accept.pressed.connect(confirm)
	place(board,tabs,72,107,1448,70)
	tabs.add_theme_constant_override("separation",10)
	caption = label(board,53,902,216,40,29,"d6d3a4")
	caption.text = "Điểm kỹ năng:"
	points = label(board,274,902,120,40,30,"ffe700")
	place(board,list,72,223,1448,612)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	list.add_child(grid)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",25)
	grid.add_theme_constant_override("v_separation",25)
	place(board,close,1506,17,64,64)
	place(board,keys,960,887,330,70)
	place(board,apply,1315,887,230,70)
	close.pressed.connect(emit.bind("close"))
	keys.pressed.connect(emit.bind("keys"))
	apply.pressed.connect(emit.bind("save"))
	panel.visibility_changed.connect(reset_if_hidden)

# Thay hình và font, không đổi chỗ hay cỡ của nút và vùng cuộn. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	board.texture = null
	kit.backdrop(board,"Kỹ Năng Môn Phái",Rect2(0,22,1588,977),520.0)
	kit.write(caption,kit.TEXT,34)
	caption.position.x += 22                                 # tránh góc khung
	kit.write(points,kit.TEXT,38,kit.ACCENT)
	kit.symbol(close,"chung/nut_dong",64)
	keys.text = "Thiết lập kỹ năng tay"
	kit.button(keys,"chung/nut_phu",32,kit.INK)
	apply.text = "Xác nhận"
	kit.button(apply,"chung/nut_chinh",34)

func reset_if_hidden():
	if not panel.visible:
		last_scroll = 1.0
		selected = -1
		prompt.close()

func emit(action:String,value:=-1):
	if action=="save":
		var bar := list.get_v_scroll_bar()
		last_scroll = 1.0-list.scroll_vertical/maxf(1,bar.max_value-bar.page)
	events.append({"op":"tree","action":action,"index":value})

func confirm():
	var decision := prompt.confirmed()
	if decision and panel.visible:
		events.append(decision)

func ask(intent:Dictionary,original:int,branch:=""):
	mark(original)
	if intent.action=="save":
		var prefix := "Xác nhận chọn nhánh phái "
		prompt.confirm("Thông báo",prefix+branch+"?",intent,[[branch,"ffff00",prefix.length()]])
		return
	var changing:bool = intent.action=="tab"
	var action := "chuyển Tab" if changing else "thoát"
	var warning := "Điểm cộng vào kỹ năng vẫn chưa được lưu, nếu xác nhận %s bạn sẽ mất toàn bộ số điểm đã phân phối. Xác nhận %s?"%[action,"chuyển" if changing else "thoát"]
	var parts := [["chưa được lưu","ffff00"],[action,"ffff00"],["mất toàn bộ","00ff00"],["đã phân phối","ffa500"]]
	if not changing:
		parts.append(["thoát","ffff00"])
	prompt.confirm("Thông báo",warning,intent,parts)

func region(x:int,y:int,w:int,h:int) -> Texture2D:
	if not sheet:
		return null
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = Rect2(x,y,w,h)
	return image

func skin(button:Button,normal:Texture2D,disabled:Texture2D,caption:String):
	button.text = "" if normal else caption
	if not normal:
		return
	for mode in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = disabled if disabled and mode=="disabled" else normal
		button.add_theme_stylebox_override(mode,style)
	if not disabled:
		button.add_theme_color_override("font_disabled_color",Color.WHITE)

func configure(textures:Dictionary,regions:Dictionary):
	icons = regions
	art = textures
	sheet = textures.get("skill_tree")
	if kit:
		return
	board.texture = region(0,0,1588,999)
	if sheet:
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	skin(close,region(1270,999,64,64),null,"Đóng")
	skin(keys,region(710,999,330,70),null,"Thiết lập kỹ năng tay")
	skin(apply,region(1040,999,230,70),null,"Xác nhận")

func build_tabs(names:Array):
	for child in tabs.get_children():
		child.free()
	for title in names:
		var button := Button.new()
		button.custom_minimum_size = Vector2(220,70)
		button.add_theme_font_size_override("font_size",30)
		button.add_theme_color_override("font_disabled_color",Color.WHITE)
		if kit:
			kit.button(button,"chung/tab_ngang",33,kit.INK)
			button.add_theme_stylebox_override("disabled",kit.box("chung/tab_ngang_chon"))
			button.add_theme_color_override("font_disabled_color",kit.ACCENT)
		else:
			skin(button,region(710,1069,220,70),region(930,1069,220,70),"")
		button.text = title
		button.pressed.connect(emit.bind("tab",tabs.get_child_count()))
		tabs.add_child(button)

func build_cell(row:Dictionary,index:int):
	var bg := TextureRect.new()
	bg.custom_minimum_size = Vector2(710,150)
	bg.texture = region(0,999,710,150) if not kit else null
	bg.mouse_filter = MOUSE_FILTER_PASS
	grid.add_child(bg)
	var icon := Button.new()
	if kit:
		bg.add_child(kit.panel("chung/dong_ds",Rect2(0,0,710,150),0.7))
		kit.hush(icon)
	icon.flat = true
	icon.expand_icon = true
	icon.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.pressed.connect(emit.bind("info",index))
	place(bg,icon,14,10,130,130)
	icon.icon = Kit.skill(art,icons.get(row.icon,[]))
	if not icon.icon:
		icon.icon = region(1334,999,130,130)
		if not icon.icon:
			icon.text = "?"
	if kit:
		icon.add_theme_constant_override("icon_max_width",109)
		icon.add_child(kit.picture("hud/vong_ky_nang",Rect2(0.4,-3,130,136)))
	icon.modulate = Color.WHITE if row.learned or row.has("lent") else Color("797979")
	var texts := [label(bg,158,20,536,42,30,"fffc00"),label(bg,158,61,345,28,20,"bcbcbc"),label(bg,158,94,104,34,26,"d6c7a9")]
	var level := label(bg,263,94,148,34,26,"3dff00")
	var bonus := label(bg,315,94,100,34,26,"00fff5")
	if kit:
		for part in [[texts[0],kit.TITLE,36,kit.ACCENT],[texts[1],kit.TEXT,25,kit.INK],[texts[2],kit.TEXT,31,kit.INK],
				[level,kit.TEXT,31,kit.shade(Color("3dff00"))],[bonus,kit.TEXT,31,kit.shade(Color("00fff5"))]]:
			kit.write(part[0],part[1],part[2],part[3])
	Fit.fit(texts[0],row.name,36 if kit else 30)
	Fit.fit(texts[1],row.short,25 if kit else 20)
	texts[2].text = "Cấp độ:"
	bonus.text = "+%d"%row.bonus if row.learned or row.has("lent") else ""
	var less := Button.new()
	var more := Button.new()
	place(bg,less,517,66,70,70)
	place(bg,more,619,66,70,70)
	if kit:
		kit.symbol(less,"chung/nut_tru",66)
		kit.symbol(more,"chung/nut_them",66)
	else:
		skin(less,region(210,1149,70,70),region(140,1149,70,70),"−")
		skin(more,region(70,1149,70,70),region(0,1149,70,70),"+")
	less.pressed.connect(emit.bind("less",index))
	more.pressed.connect(emit.bind("more",index))
	cells.append({"icon":icon,"level":level,"bonus":bonus,"more":more,"less":less})

func display(data:Dictionary,index:=-1,restore:=false):
	panel.show()
	if index<0:
		if restore or selected<0:
			build_tabs(data.names)
		for child in grid.get_children():
			child.free()
		cells.clear()
		for row in data.rows:
			build_cell(row,cells.size())
		if restore and not list.sort_children.is_connected(restore_scroll):
			list.sort_children.connect(restore_scroll,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	selected = data.selected
	mark(selected)
	points.text = str(data.remaining)
	apply.disabled = not data.changed
	apply.modulate = Color.WHITE if data.changed or kit else Color("999999")
	for i in data.rows.size():
		var state:Dictionary = data.rows[i]
		var cell:Dictionary = cells[i]
		cell.level.text = state.display
		cell.level.size.x = 148
		cell.bonus.position.x = 315
		if state.has("lent"):
			show_lent(cell,state)
		cell.more.visible = state.buttons
		cell.less.visible = state.buttons
		cell.more.disabled = not state.more
		cell.less.disabled = not state.less

# Chiêu đang mượn sau bái sư: "1 · mượn 10". Chữ dài hơn nên số cấp cộng thêm dời ra sau.
func show_lent(cell:Dictionary,state:Dictionary):
	cell.level.text = "%d · mượn %d"%[state.level,state.lent]
	var wide:float = cell.level.get_theme_font("font").get_string_size(cell.level.text,HORIZONTAL_ALIGNMENT_LEFT,-1,cell.level.get_theme_font_size("font_size")).x
	cell.level.size.x = wide+4
	cell.bonus.position.x = cell.level.position.x+wide+12

func restore_scroll():
	var bar := list.get_v_scroll_bar()
	list.scroll_vertical = roundi((1.0-last_scroll)*maxf(0,bar.max_value-bar.page))

func mark(index:int):
	for i in tabs.get_child_count():
		tabs.get_child(i).disabled = i==index
