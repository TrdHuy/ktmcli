extends Control

const ACTIONS := ["notice","condition","requests","kick","ranks","quit","back","save","cancel","admit","deny"]
const TITLES := {"members":"Danh sách thành viên","requests":"Danh sách thành viên xin vào",
	"notice":"Thay đổi tôn chỉ","condition":"Yêu cầu tham gia gia tộc","ranks":"Bổ nhiệm thành viên"}
const Rows = preload("family_rows.gd")
var columns := TextureRect.new()
var labels := []
var sheet:Texture2D
var sprites := []
var fields := []
var commands := {}
var heading := Label.new()
var scroll := ScrollContainer.new()
var slogan := Label.new()
var list_back := TextureRect.new()
var editor_back := TextureRect.new()
var notice_title := Label.new()
var info_title := Label.new()

func _init():
	size = Vector2(1588,999)
	mouse_filter = MOUSE_FILTER_IGNORE
	image(TextureRect.new(),Rect2(0,0,1588,999),Rect2(0,0,1588,999))
	image(TextureRect.new(),Rect2(45,100,415,60),Rect2(1044,1254,415,60))
	image(TextureRect.new(),Rect2(51,457,415,60),Rect2(1044,1316,415,60))
	image(TextureRect.new(),Rect2(43,529,432,252),Rect2(1044,1000,432,252))
	image(TextureRect.new(),Rect2(509,97,1042,60),Rect2(0,1556,1042,60))
	image(columns,Rect2(509,170,1042,60),Rect2(0,1618,1042,60))
	for i in 5:
		var column := Label.new()
		label(column,"",Rect2(0,170,0,60),23,HORIZONTAL_ALIGNMENT_LEFT)
		labels.append(column)
	image(list_back,Rect2(509,237,1042,601),Rect2(0,1000,1042,554))
	image(editor_back,Rect2(509,180,1042,630),Rect2(1044,1000,432,252))
	label(info_title,"Thông tin",Rect2(45,100,415,60),30)
	label(notice_title,"Tôn chỉ",Rect2(51,457,415,60),30)
	label(heading,"",Rect2(509,97,1042,60),32)
	var names := ["Tên tộc","Tộc trưởng","Tộc phó","Tổng uy danh","Tiền gia tộc","Vượt ải"]
	for i in names.size():
		var y := 170+42*i
		label(Label.new(),names[i],Rect2(53,y,170,34),24,HORIZONTAL_ALIGNMENT_LEFT)
		var field := Label.new()
		label(field,"",Rect2(225,y,239,34),24,HORIZONTAL_ALIGNMENT_RIGHT)
		field.add_theme_color_override("font_color",Color.WHITE)
		fields.append(field)
	scroll.position = Vector2(80,560)
	scroll.size = Vector2(363,177)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slogan.add_theme_font_size_override("font_size",25)
	slogan.size_flags_horizontal = SIZE_EXPAND_FILL
	slogan.mouse_filter = MOUSE_FILTER_IGNORE
	scroll.add_child(slogan)
	for row in [["notice","Tôn chỉ",47,814,201,70],["condition","Yêu cầu",255,814,216,70],
			["requests","Đơn xin",151,893,215,60],["cancel","Hủy",1145,865,170,60]]:
		var button := Button.new()
		button.text = row[1]
		button.position = Vector2(row[2],row[3])
		button.size = Vector2(row[4],row[5])
		button.add_theme_font_size_override("font_size",26)
		add_child(button)
		commands[row[0]] = button

# Bộ Thủy Mặc (kit.gd) do family.gd kiểm đủ món rồi mới đưa vào. LOOKS: nút theo hành động, nút không có ở đây là nút giấy.
const LOOKS := {"kick":"chung/nut_nguy_hiem","quit":"chung/nut_nguy_hiem","deny":"chung/nut_nguy_hiem","save":"chung/nut_chinh",
	"admit":"chung/nut_chinh","requests":"chung/nut_chinh"}
var kit = null

func dress(next):
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in sprites.size():                                 # cùng thứ tự với _init(): nền, hai đầu mục, tôn chỉ, tiêu đề, tên cột, hai khung
		var key:String = ["","chung/dau_muc","chung/dau_muc","chung/khung_noi_dung","chung/dau_muc","","chung/khung_noi_dung","chung/khung_noi_dung"][i]
		if key:
			sprites[i][0].add_child(kit.panel(key,Rect2(Vector2.ZERO,sprites[i][0].size),0.5))
	for node in [info_title,notice_title,heading]:
		kit.write(node,kit.TITLE,36,kit.CREAM)
		node.add_theme_constant_override("outline_size",0)
	add_child(kit.picture("xa-hoi/gia_huy",Rect2(52,84,58,82)))
	add_child(kit.picture("xa-hoi/ton_chi",Rect2(56,450,72,64)))
	for node in get_children().filter(func(child): return child is Label and child not in [info_title,notice_title,heading]):
		if node.size.y<42:                                   # hàng cách nhau 42 điểm, cho ô cao bằng hàng để chữ không bị thu nhỏ
			node.position.y -= (42-node.size.y)/2
			node.size.y = 42
		kit.relabel(node)
	for column in labels:
		kit.write(column,kit.TEXT,28,kit.ACCENT)
	kit.write(slogan,kit.TEXT,30)
	for key in commands:
		skin(commands[key],key)
	kit.backdrop(self,"Gia Tộc",Rect2(0,10,1588,1000))

func image(node:TextureRect,box:Rect2,region:Rect2):
	add_child(node)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.position = box.position
	node.size = box.size
	sprites.append([node,region])

func label(node:Label,value:String,box:Rect2,font_size:int,align:=HORIZONTAL_ALIGNMENT_CENTER):
	add_child(node)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.position = box.position
	node.size = box.size
	node.text = value
	node.clip_text = true
	node.add_theme_color_override("font_color",Color("ffda8b"))
	node.add_theme_constant_override("outline_size",3)
	node.add_theme_font_size_override("font_size",font_size)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment = align

func part(region:Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = region
	result.filter_clip = true
	return result

func skin(button:Button,action:String):
	if kit:
		if action=="close":
			kit.symbol(button,"chung/nut_dong",minf(64,button.size.y))
			return
		var key:String = LOOKS.get(action,"chung/nut_phu")
		kit.button(button,key,kit.Fit.points(kit.font(kit.TITLE),button.text,button.size-Vector2(44,0),31,18,false),kit.INK if key=="chung/nut_phu" else kit.CREAM)
		return
	var index := ACTIONS.find(action)
	if sheet and (index>=0 or action=="close"):
		var region := Rect2(1480,1000,64,64)
		if index>=0:
			var extent := Vector2(170,60)
			if index<3:
				extent = commands[action].size
			region = Rect2(Vector2(1044+224*(index%2),1378+74*floori(index/2.0)),extent)
		button.icon = part(region)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.flat = true
		button.tooltip_text = button.text
		button.text = ""
	elif button.icon:
		button.icon = null
		button.flat = false
		button.text = button.tooltip_text
		button.tooltip_text = ""

func populate(texture:Texture2D,values:Array,text:String,manager:bool):
	if sheet!=texture and not kit:
		sheet = texture
		for entry in sprites:
			entry[0].texture = part(entry[1]) if sheet else null
		for key in commands:
			skin(commands[key],key)
	info_title.visible = not sheet
	notice_title.visible = not sheet
	for key in ["notice","condition","requests"]:
		commands[key].visible = manager
	for i in fields.size():
		var value := str(values[i]) if values[i]!=null else ""
		var field:Label = fields[i]
		field.text = value
		if kit:
			kit.relabel(field,value,29)
			continue
		var font := field.get_theme_font("font")
		var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		field.add_theme_font_size_override("font_size",clampi(floori(24*239/maxf(1,width)),16,24))
	if slogan.text!=text:
		slogan.text = text
		scroll.scroll_vertical = 0

func show_page(page:String):
	heading.text = TITLES.get(page,"Xác nhận")
	list_back.visible = page in ["members","requests"]
	columns.visible = list_back.visible
	var x := 519.0
	for i in labels.size():
		var column:Label = labels[i]
		column.visible = list_back.visible
		if column.visible:
			column.text = Rows.HEADINGS[page][i]
			column.position.x = x
			column.size.x = Rows.WIDTHS[page][i]*1.36
			x += column.size.x
	editor_back.visible = page in ["notice","condition"]
	commands.cancel.visible = editor_back.visible
	for key in ["notice","condition","requests"]:
		commands[key].disabled = page not in ["members","requests","notice","condition"]
