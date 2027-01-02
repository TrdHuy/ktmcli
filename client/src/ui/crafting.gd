# Bảng Kỹ Năng Sống (KiemTheMobile#492). Dữ liệu ghi ở PanelView.CRAFTING. Bảng vẽ trên khung 1640x960 của bản thiết kế rồi thu còn 2/3.
# Gói hình chưa có nhóm che-tao thì từng món lùi về hình chung, không có bộ hình thì vẫn là nút thường, chức năng như nhau.
extends Control

const Cell = preload("item_box.gd")
const Kit = preload("kit.gd")
const SCALE := 2.0/3
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/nut_nguy_hiem",
	"chung/nut_mui_ten_xuong","chung/o_nhap","chung/khung_menu","chung/khung_sang","chung/o_tron","chung/o_tron_co","chung/o_tick","chung/o_tick_co",
	"chung/tab_ngang","chung/tab_ngang_chon","chung/dong_ds_chon","chung/tien_do_khung","chung/tien_do_ruot","chung/dau_muc","chung/khoa","chung/tim","chung/dau_x"]
# Hình riêng của bảng -> hình chung dùng thay, rỗng là bỏ.
const SPARE := {"tab":"chung/tab_ngang","tab_chon":"chung/tab_ngang_chon","nut_doc":"chung/nut_phu","nut_doc_chon":"chung/nut_chinh",
	"nut_lon":"chung/nut_chinh","nut_lon_phu":"chung/nut_phu","dong_chon":"chung/dong_ds_chon","bien_mon":"chung/dau_muc"}
const ELEMENTS := ["Kim","Mộc","Thủy","Hỏa","Thổ"]
const EMBLEMS := ["he_kim","he_moc","he_thuy","he_hoa","he_tho"]
const TIERS := ["Thường","Hiếm","Cực phẩm"]
const GOOD := Color("1f5d31")
const BAD := Color("b3261e")
const HOLD := 0.4              # giữ nút cộng, trừ lâu hơn chừng này thì chạy liên tục
# Chữ có dấu -> chữ gốc, để gõ "kiem" cũng ra "Kiếm".
const PLAIN := {"a":"àáảãạăằắẳẵặâầấẩẫậ","d":"đ","e":"èéẻẽẹêềếểễệ","i":"ìíỉĩị","o":"òóỏõọôồốổỗộơờớởỡợ","u":"ùúủũụưừứửữự","y":"ỳýỷỹỵ"}
static var bare := {}

var launch := Button.new()
var panel := Panel.new()
var events := []
var textures := {}
var kit = null
var calm := false:
	set(value):
		calm = value
		stage.calm = value
var choices := {}
var parts := {}
var status := {}
var enough := {}
var folded := {}               # mã công thức -> tên đã bỏ dấu
var amount := 1
# Câu kết quả của lần bấm vừa rồi: [chữ, màu]. Đổi món hoặc bấm chế lại thì bỏ.
var outcome := []
var batch := 0                 # số lần của đợt đang chạy, 0 là không có đợt
var holding := {}

var scene := Control.new()
var hills := TextureRect.new()
var host := Control.new()
var stage := preload("craft_stage.gd").new()
var list := preload("craft_list.gd").new()
var close := Button.new()
var modes := []                # Gia công, Chế tạo, Hướng dẫn
var guide:Button
var trades := []
var trade_row := Control.new()
var search := LineEdit.new()
var kinds := OptionButton.new()
var levels := OptionButton.new()
var series := OptionButton.new()
var only := CheckBox.new()
var empty := Label.new()
var title := Label.new()
var about := Label.new()
var back := Button.new()
var chances := RichTextLabel.new()
var rank := Label.new()
var experience := ProgressBar.new()
var tally := Label.new()
var energies := []             # nút Tinh lực, Hoạt lực
var column := ScrollContainer.new()
var materials := VBoxContainer.new()
var note := Label.new()
var mark := TextureRect.new()
var stain := TextureRect.new()
var progress := ProgressBar.new()
var less := Button.new()
var more := Button.new()
var most := Button.new()
var figure := Label.new()
var cost := Label.new()
var once := Button.new()
var all := Button.new()
var stop := Button.new()
var bubble := Panel.new()
var bubble_shade := Button.new()
var bubble_text := Label.new()
var bubble_go := Button.new()
var bubble_look := Button.new()
var bubble_row := {}
var headings := []
var middle := Control.new()
var seal:TextureRect            # dấu hệ trên đài đá, null khi chưa có bộ hình

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Chế tạo"
	launch.position = Vector2(1190,180)
	launch.size = Vector2(86,45)
	launch.pressed.connect(action.bind("open",1))
	scene.hide()
	scene.mouse_filter = MOUSE_FILTER_IGNORE
	scene.set_anchors_preset(PRESET_FULL_RECT)
	scene.clip_contents = true
	scene.add_child(hills)
	add_child(scene)
	add_child(panel)
	panel.size = Vector2(1640,960)*SCALE
	panel.hide()
	panel.visibility_changed.connect(func():
		scene.visible = panel.visible and kit!=null
		bubble_shade.hide()
		holding = {})
	panel.add_child(host)
	host.scale = Vector2.ONE*SCALE
	host.size = Vector2(1640,960)
	host.mouse_filter = MOUSE_FILTER_IGNORE
	build_middle()
	put(close,Rect2(1530,32,90,90),"✕")
	close.pressed.connect(action.bind("close",0))
	for i in 3:
		var button := Button.new()
		put(button,Rect2(32,[232,346,460][i],180,84),["Gia công","Chế tạo","Hướng dẫn"][i])
		modes.append(button)
		if i<2:
			button.toggle_mode = true
			button.pressed.connect(choose_mode.bind(1-i))
	guide = modes.pop_back()
	guide.pressed.connect(func(): events.append({"op":"guide_start","name":"crafting"}))
	put(trade_row,Rect2(234,164,1372,66))
	trade_row.mouse_filter = MOUSE_FILTER_IGNORE
	build_list()
	build_side()
	for i in 2:
		var button := Button.new()
		put(button,Rect2(958+i*286,46,250,58))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(explain.bind(i))
		energies.append(button)
	build_bubble()

func put(node:Control,area:Rect2,text:="",parent:Control=host) -> Control:
	parent.add_child(node)
	node.position = area.position
	node.size = area.size
	if text:
		node.text = text
	if node is Label:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return node

func center(label:Label):
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func build_middle():
	put(middle,Rect2(604,236,614,708))
	middle.clip_contents = true
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	put(stage,Rect2(0,0,614,640),"",middle)
	var look := Button.new()                                  # chạm món ở giữa để xem mô tả
	look.flat = true
	look.focus_mode = FOCUS_NONE
	put(look,Rect2(177,170,260,260),"",middle)
	for state in ["normal","hover","pressed"]:
		look.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	look.pressed.connect(func():
		if parts.get("products"):
			inspect(parts.products[0].source))
	center(put(title,Rect2(112,14,390,74),"",middle))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	center(put(about,Rect2(0,88,614,34),"",middle))
	put(back,Rect2(14,132,200,50),"",middle)
	back.clip_text = true
	back.pressed.connect(action.bind("back",0))
	put(chances,Rect2(0,610,614,40),"",middle)
	chances.bbcode_enabled = true
	chances.scroll_active = false
	chances.mouse_filter = MOUSE_FILTER_IGNORE
	chances.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center(put(rank,Rect2(8,650,196,52),"",middle))
	put(tally,Rect2(212,646,390,34),"",middle)
	tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	put(experience,Rect2(212,681,390,16),"",middle)
	experience.show_percentage = false

func build_list():
	put(search,Rect2(254,258,324,48))
	search.placeholder_text = "Tìm vật phẩm…"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_text): filter(false))
	search.text_submitted.connect(func(_text): search.release_focus())
	for menu in [kinds,levels,series]:
		menu.fit_to_longest_item = false
		menu.clip_text = true
		menu.item_selected.connect(func(_index): filter(false))
		put(menu,Rect2(254,314 if menu==kinds else 362,324 if menu==kinds else 158,44))
	put(list,Rect2(248,416,344,468))
	list.picked.connect(func(id): action("select",id))
	put(empty,Rect2(256,430,320,160))
	center(empty)
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(only,Rect2(250,886,330,48),"Chỉ món đủ nguyên liệu")
	only.toggled.connect(func(_on): filter(false))

func build_side():
	headings.append(put(Label.new(),Rect2(1262,262,226,46),"Nguyên liệu"))
	put(column,Rect2(1244,316,360,244))
	column.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(materials)
	materials.add_theme_constant_override("separation",0)
	put(stain,Rect2(1244,562,356,56))
	put(mark,Rect2(1256,572,36,36))
	put(note,Rect2(1246,560,352,60))
	center(note)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(progress,Rect2(1250,620,344,14))
	progress.show_percentage = false
	headings.append(put(Label.new(),Rect2(1246,636,200,36),"Số lần chế"))
	put(less,Rect2(1246,674,62,60),"−")
	put(figure,Rect2(1308,680,124,48))
	center(figure)
	put(more,Rect2(1432,674,62,60),"+")
	put(most,Rect2(1500,674,100,60),"Tối đa")
	for pair in [[less,-1],[more,1]]:
		pair[0].button_down.connect(func(): holding = {"step":pair[1],"wait":HOLD})
		pair[0].button_up.connect(func():
			if holding and holding.wait>0 and not holding.has("ran"):
				change(amount+pair[1])
			holding = {})
	most.pressed.connect(func(): change(status.get("most",1)))
	center(put(cost,Rect2(1240,738,364,38)))
	put(once,Rect2(1238,780,368,80),"Chế tạo")
	put(all,Rect2(1246,864,352,72),"Chế tất cả")
	put(stop,Rect2(1246,864,352,72),"Dừng")
	once.pressed.connect(make.bind(false))
	all.pressed.connect(make.bind(true))
	stop.pressed.connect(action.bind("stop",0))
	once.disabled = true
	all.disabled = true
	stop.hide()

# Hộp nhỏ: nguyên liệu lấy ở đâu, hoặc hồi tinh lực, hoạt lực thế nào.
func build_bubble():
	put(bubble_shade,Rect2(0,0,1640,960))
	bubble_shade.flat = true
	bubble_shade.focus_mode = FOCUS_NONE
	for state in ["normal","hover","pressed"]:
		bubble_shade.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	bubble_shade.pressed.connect(bubble_shade.hide)
	bubble_shade.hide()
	put(bubble,Rect2(880,318,350,270),"",bubble_shade)
	put(bubble_text,Rect2(30,24,290,130),"",bubble)
	bubble_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(bubble_go,Rect2(52,0,246,56),"Sang công thức",bubble)
	put(bubble_look,Rect2(52,0,246,56),"Xem mô tả",bubble)
	bubble_go.pressed.connect(func():
		bubble_shade.hide()
		action("follow",int(bubble_row.source[2])))
	bubble_look.pressed.connect(func():
		bubble_shade.hide()
		inspect(bubble_row.source))

func say(text:String,at:Vector2,row:Dictionary={}):
	bubble_row = row
	bubble_text.text = text
	bubble_go.visible = row.get("recipe",-1)>=0
	bubble_look.visible = not row.is_empty()
	var font := bubble_text.get_theme_font("font")
	var tall := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,290,bubble_text.get_theme_font_size("font_size")).y+12
	bubble_text.size = Vector2(290,tall)
	var y := 30+tall
	for button in [bubble_go,bubble_look]:
		if button.visible:
			button.position.y = y
			y += 62
	bubble.size = Vector2(350,y+22)
	bubble.position = Vector2(at.x,clampf(at.y,120,930-bubble.size.y))
	bubble_shade.show()

func explain(index:int):
	var unit:String = ["Tinh lực","Hoạt lực"][index]
	var use:String = ["gia công","chế tạo"][index]
	var tea:String = ["Tinh Khí Tán","Hoạt Khí Tán"][index]
	var text:String = status.get("refill","") if (1-index)==choices.get("gene",-1) else "Hồi bằng %s, Vỏ Sò Vàng hoặc nhiệm vụ Bao Vạn Đồng."%tea
	say("%s dùng để %s.\n%s"%[unit,use,text],Vector2(930+index*286,120))

# Món trong gói che-tao, thiếu thì hình chung thay.
func art(name:String) -> String:
	return "che-tao/"+name if kit.image("che-tao/"+name) else SPARE.get(name,"")

func picture(name:String,area:Rect2,stretch:=TextureRect.STRETCH_KEEP_ASPECT_CENTERED,parent:Control=host) -> TextureRect:
	if not kit.image("che-tao/"+name):
		return null
	var node:TextureRect = kit.picture("che-tao/"+name,area,stretch)
	node.clip_contents = true
	parent.add_child(node)
	return node

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	# Phóng thêm và neo đáy để mặt trời của nền không lặp lại ngay trên mặt trời ở đầu bảng.
	hills.texture = kit.image("che-tao/nen_ngoai")
	hills.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hills.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hills.anchor_left = -0.125
	hills.anchor_right = 1.125
	hills.anchor_top = -0.25
	hills.anchor_bottom = 1
	hills.mouse_filter = MOUSE_FILTER_IGNORE
	scene.visible = panel.visible
	var under := []
	var fill := ColorRect.new()
	fill.color = Color("18232c")
	put(fill,Rect2(8,8,1624,944))
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	var head := Control.new()
	put(head,Rect2(12,12,1616,140))
	head.clip_contents = true
	head.mouse_filter = MOUSE_FILTER_IGNORE
	var paper:Control = kit.picture("chung/nen",Rect2(0,0,1616,140),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	paper.clip_contents = true
	head.add_child(paper)
	picture("dau_canh",Rect2(0,-66,1616,539),TextureRect.STRETCH_SCALE,head)
	var line := ColorRect.new()
	line.color = Color("a98a4a")
	put(line,Rect2(12,150,1616,3))
	var name := Label.new()
	put(name,Rect2(76,16,460,92),"Kỹ Năng Sống")
	kit.write(name,kit.TITLE,70,Color("1c1d20"))
	var school := Label.new()
	put(school,Rect2(96,106,420,40),"Chí Tang Bồng · Thiên Công")
	kit.write(school,kit.SECTION,25,Color("3a3a38"))
	under = [fill,head,line,picture("truc_mo",Rect2(20,560,200,370)),name,school,picture("an_son",Rect2(520,24,40,72)),
		kit.panel("chung/khung_sang",Rect2(230,238,372,706),0.5),kit.panel("chung/khung_sang",Rect2(1220,238,404,706),0.5),
		picture("truc_goc",Rect2(1496,240,112,126))]
	for i in under.size():
		if under[i]:
			if not under[i].get_parent_control():
				host.add_child(under[i])
			host.move_child(under[i],mini(under.slice(0,i).filter(func(node): return node!=null).size(),host.get_child_count()-1))
	if under[3]:
		under[3].modulate.a = 0.55
	if under[9]:
		under[9].modulate.a = 0.35
		under[9].flip_h = true
	dress_middle()
	dress_controls()
	# Khung vàng và dây treo nằm trên mọi phần của bảng, dưới hộp nhỏ.
	for node in [picture("khung_vien",Rect2(-14,-14,1668,990),TextureRect.STRETCH_SCALE),
			kit.picture("chung/day_treo",Rect2(-32,176,52,189)) if kit.image("chung/day_treo") else null]:
		if node:
			if not node.get_parent_control():
				host.add_child(node)
			host.move_child(node,close.get_index())
	if not kit.image("che-tao/khung_vien"):
		var frame:Control = kit.panel("chung/khung",Rect2(0,0,1640,960),0.5)
		host.add_child(frame)
		host.move_child(frame,1)
	picture("truc_goc",Rect2(-60,0,170,192),TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	var blossom := picture("canh_mai",Rect2(1390,-38,380,162))   # dưới nút đóng
	if blossom:
		host.move_child(blossom,close.get_index())
	host.move_child(bubble_shade,-1)
	if status:
		update_status(status)

func dress_middle():
	var scenery := []
	var gorge := picture("canh_nui",Rect2(0,0,614,640),TextureRect.STRETCH_KEEP_ASPECT_COVERED,middle)
	if gorge:
		var veil := TextureRect.new()                         # làm dịu cảnh để món nổi lên
		var shade := Gradient.new()
		shade.colors = [Color("1d3040cc"),Color("22384a8c"),Color("22384a33")]
		shade.offsets = [0.0,0.6,1.0]
		var round := GradientTexture2D.new()
		round.gradient = shade
		round.fill = GradientTexture2D.FILL_RADIAL
		round.fill_from = Vector2(0.5,0.48)
		round.fill_to = Vector2(1.12,0.48)
		veil.texture = round
		veil.mouse_filter = MOUSE_FILTER_IGNORE
		veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		put(veil,Rect2(0,0,614,640),"",middle)
		scenery.append_array([gorge,veil])
	var stand := picture("dai_da",Rect2(62,472,490,141),TextureRect.STRETCH_SCALE,middle)
	stage.emblem = null
	seal = TextureRect.new()
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.mouse_filter = MOUSE_FILTER_IGNORE
	put(seal,Rect2(275,545,64,63),"",middle)
	var base := ColorRect.new()
	base.color = Color("f4ecd9")
	base.mouse_filter = MOUSE_FILTER_IGNORE
	put(base,Rect2(0,612,614,96),"",middle)
	scenery.append_array([stand,seal,base])
	scenery = scenery.filter(func(node): return node!=null)
	for i in scenery.size():
		middle.move_child(scenery[i],i)
	for row in [[Rect2(92,14,430,74),title],[Rect2(8,650,196,52),rank]]:
		var plate:Control = picture("bien_mon",row[0],TextureRect.STRETCH_SCALE,middle)
		if not plate:
			plate = kit.panel("chung/dau_muc",row[0])
			middle.add_child(plate)
		middle.move_child(plate,row[1].get_index())
	stage.kit = kit
	stage.circle = kit.image("che-tao/linh_tran")
	stage.padlock = kit.image("chung/khoa")
	kit.write(title,kit.NAME,40,kit.CREAM)
	kit.write(about,kit.TEXT,25,kit.CREAM)
	about.add_theme_constant_override("outline_size",6)
	about.add_theme_color_override("font_outline_color",Color("10181d"))
	kit.write(chances,kit.TEXT,25)
	kit.write(rank,kit.SECTION,23,kit.CREAM)
	kit.write(tally,kit.VALUE,24)
	bar(experience,Color("7b55d6"),Color("232a33"))

func bar(node:ProgressBar,ink:Color,ground:Color):
	var tall := 16 if node==experience else 14
	node.add_theme_font_size_override("font_size",1)         # Godot chừa chiều cao cho chữ cả khi không hiện chữ
	node.set_deferred("size",Vector2(node.size.x,tall))
	for pair in [["background",ground],["fill",ink]]:
		var style := StyleBoxFlat.new()
		style.bg_color = pair[1]
		style.set_corner_radius_all(7)
		style.border_color = Color("8a6a33")
		style.set_border_width_all(2)
		node.add_theme_stylebox_override(pair[0],style)

func look(node:Button,name:String,points:int,color:Color=Kit.CREAM,chosen:=""):
	kit.button(node,art(name),points,color)
	if chosen:
		for state in ["pressed","hover_pressed"]:
			node.add_theme_stylebox_override(state,kit.box(art(chosen)))
			node.add_theme_color_override("font_%s_color"%state,Kit.CREAM if name=="nut_doc" else Kit.INK)
	if name!="nut_lon":                                       # khóa thì nhạt đi, không đổi dáng nút
		node.add_theme_stylebox_override("disabled",kit.box(art(name)))
		node.add_theme_color_override("font_disabled_color",Color(color,0.45))

func dress_controls():
	kit.symbol(close,"chung/nut_dong",70)
	for button in modes:
		look(button,"nut_doc",32,Kit.INK,"nut_doc_chon")
	look(guide,"nut_doc",27,Kit.INK)
	kit.entry(search,24)
	search.right_icon = kit.icon("chung/tim",32)
	search.add_theme_icon_override("clear",kit.icon("chung/dau_x",22))
	for menu in [kinds,levels,series]:
		kit.menu(menu,22)
		var popup:PopupMenu = menu.get_popup()                # danh sách xổ xuống là cửa sổ riêng, không thu theo bảng
		var points := clampi(DisplayServer.window_get_size().y/48,18,32)
		popup.add_theme_font_size_override("font_size",points)
		popup.add_theme_constant_override("v_separation",points)
	# Ô ở đây hẹp, hình ô nhập chung có trúc ở góc đè lên chữ.
	for node in [search,kinds,levels,series]:
		for state in (["normal","read_only"] if node==search else Kit.STATES+["disabled"]):
			var field := StyleBoxFlat.new()
			field.bg_color = Color("fbf5e5d0")
			field.border_color = Color("8a7a58")
			field.set_border_width_all(2)
			field.set_corner_radius_all(6)
			field.content_margin_left = 12
			field.content_margin_right = 8
			node.add_theme_stylebox_override(state,field)
	kit.choice(only,24,34,Kit.INK,["chung/o_tick","chung/o_tick_co"])
	kit.write(empty,kit.TEXT,25)
	list.wear(kit,kit.box(art("dong_chon")))
	kit.scrollbar(list.get_v_scroll_bar())
	kit.scrollbar(column.get_v_scroll_bar())
	var plate:Control = kit.panel("chung/dau_muc",Rect2(1238,262,250,46))
	host.add_child(plate)
	host.move_child(plate,headings[0].get_index())
	kit.write(headings[0],kit.SECTION,28,Kit.CREAM)
	kit.write(headings[1],kit.SECTION,26)
	stain.texture = kit.image("che-tao/vet_xanh")
	stain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.texture = kit.image("chung/dau_check")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	kit.write(note,kit.SECTION,24)
	note.add_theme_constant_override("line_spacing",-6)
	bar(progress,Color("2f8f5b"),Color("d8ccb0"))
	for button in [less,more]:
		kit.button(button,"chung/o_tick",36,Kit.INK)
		for state in Kit.STATES+["disabled"]:
			button.add_theme_stylebox_override(state,kit.box("chung/o_tick",0.36))
		button.add_theme_font_override("font",kit.font(kit.VALUE))
		button.add_theme_color_override("font_disabled_color",Color(Kit.INK,0.4))
	look(most,"nut_doc",23,Kit.INK)
	var slate := StyleBoxFlat.new()
	slate.bg_color = Color("2a3036")
	figure.add_theme_stylebox_override("normal",slate)
	kit.write(figure,kit.VALUE,30,Kit.CREAM)
	kit.write(cost,kit.VALUE,26)
	look(once,"nut_lon",40)
	look(all,"nut_lon_phu",34,Kit.INK)
	kit.button(stop,"chung/nut_nguy_hiem",34)
	for i in 2:
		var button:Button = energies[i]
		kit.write(button,kit.TEXT,25,Kit.CREAM)
		for state in Kit.STATES+["disabled","focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("16242bf0")
			style.border_color = Color("b08d4a")
			style.set_border_width_all(2)
			style.set_corner_radius_all(28)
			style.content_margin_left = 54
			button.add_theme_stylebox_override(state,style if state!="focus" else StyleBoxEmpty.new())
			button.add_theme_color_override("font_%s_color"%state,Kit.CREAM)
		picture(["tinh_luc","hoat_luc"][i],Rect2(-20,-2,62,62),TextureRect.STRETCH_KEEP_ASPECT_CENTERED,button)
		var plus := Label.new()
		put(plus,Rect2(208,0,32,56),"+",button)
		kit.write(plus,kit.VALUE,32,Color("f0c869"))
	bubble.add_theme_stylebox_override("panel",kit.box("chung/khung_sang",0.5))
	kit.write(bubble_text,kit.TEXT,24)
	for button in [bubble_go,bubble_look]:
		look(button,"nut_lon_phu",24,Kit.INK)
	look(back,"nut_lon_phu",21,Kit.INK)

func action(op:String,id:int):
	events.append({"op":"production","action":op,"id":id})

func choose_mode(gene:int):
	sync_modes()                                             # nút chỉ sáng khi game đã đổi
	if gene!=choices.get("gene",-1):
		action("tab",gene)

func sync_modes():
	for i in 2:
		modes[i].set_pressed_no_signal(choices.get("gene",-1)==1-i)

func make(every:bool):
	outcome = []
	events.append({"op":"production","action":"make","times":0 if every else amount})

func inspect(row:Dictionary):
	events.append({"op":"inspect_item","row":row})

func change(value:int):
	amount = clampi(value,1,maxi(1,status.get("most",1)))
	refresh_amount()

func _process(delta:float):
	if not holding:
		return
	holding.wait -= delta
	if holding.wait<=0:
		holding.ran = true
		holding.wait = 0.07
		change(amount+holding.step)

static func plain(text:String) -> String:
	if bare.is_empty():
		for letter in PLAIN:
			for other in PLAIN[letter]:
				bare[other] = letter
	var result := ""
	for letter in text.to_lower():
		result += bare.get(letter,letter)
	return result

func refresh(next:Dictionary,depth:int,images:Dictionary={}):
	var moved:bool = depth==0 or next.trade!=choices.get("trade",-1)
	var picked:bool = next.chosen!=choices.get("chosen",-1)
	choices = next
	textures = images
	list.textures = images
	enough = enough if not moved else {}
	sync_modes()
	show_trades()
	for row in choices.rows:
		if not folded.has(row.id):
			folded[row.id] = plain(row.name)
		row.note = ("Cần nghề cấp %d"%row.level) if row.locked else "Cấp %d"%row.level+(" · Hệ "+ELEMENTS[row.series-1] if row.series>0 else "")
	if moved:
		search.text = ""
		only.set_pressed_no_signal(false)
		refill(kinds,"Loại",choices.kinds.keys(),choices.kinds.values())
		var ranks := {}
		var suits := {}
		for row in choices.rows:
			ranks[row.level] = true
			if row.series>0:
				suits[row.series] = true
		var steps := ranks.keys()
		steps.sort()
		refill(levels,"Cấp",steps,steps.map(func(level): return "Cấp %d"%level))
		var order := suits.keys()
		order.sort()
		refill(series,"Hệ",order,order.map(func(id): return "Hệ "+ELEMENTS[id-1]))
		series.visible = not suits.is_empty()
		levels.size.x = 158 if suits else 324
		series.position.x = 420
	if picked or moved:
		amount = 1
		outcome = []
		batch = 0
	# Món được chọn từ nơi khác mà bộ lọc đang giấu thì bỏ bộ lọc.
	if depth<2 and not passes(chosen_row()):
		clear_filters()
	filter(depth<2)
	back.visible = not choices.back.is_empty()
	back.text = "‹ "+choices.back

func clear_filters():
	search.text = ""
	only.set_pressed_no_signal(false)
	for menu in [kinds,levels,series]:
		menu.select(0)

func refill(menu:OptionButton,name:String,values:Array,labels:Array):
	menu.clear()
	menu.add_item(name+": Tất cả",0)
	for i in values.size():
		menu.add_item(labels[i],values[i]+1)
	menu.select(0)

func show_trades():
	while trades.size()<choices.trades.size():
		var button := Button.new()
		button.toggle_mode = true
		trade_row.add_child(button)
		trades.append(button)
		button.pressed.connect(func():
			sync_trades()
			if button.get_meta("trade")!=choices.trade:
				action("category",button.get_meta("trade")))
		if kit:
			look(button,"tab",32,Kit.CREAM,"tab_chon")
	var wide:float = (trade_row.size.x+10)/maxi(1,choices.trades.size())
	for i in trades.size():
		trades[i].visible = i<choices.trades.size()
		if trades[i].visible:
			trades[i].text = choices.trades[i].name
			trades[i].set_meta("trade",choices.trades[i].id)
			trades[i].position = Vector2(i*wide,0)
			trades[i].size = Vector2(wide-10,66)
	sync_trades()

func sync_trades():
	for button in trades:
		button.set_pressed_no_signal(button.get_meta("trade",-1)==choices.trade)

func chosen_row() -> Dictionary:
	for row in choices.get("rows",[]):
		if row.id==choices.chosen:
			return row
	return {}

func passes(row:Dictionary) -> bool:
	if not row:
		return true
	return (kinds.selected<=0 or row.kind==kinds.get_selected_id()-1) and (levels.selected<=0 or row.level==levels.get_selected_id()-1) \
		and (series.selected<=0 or row.series==series.get_selected_id()-1) and (not only.button_pressed or enough.has(row.id)) \
		and (not search.text.strip_edges() or plain(search.text.strip_edges()) in folded[row.id])

func filter(reveal:bool):
	var shown:Array = choices.get("rows",[]).filter(passes)
	list.display(shown,choices.get("chosen",-1),reveal)
	empty.visible = shown.is_empty()
	empty.text = choices.reason if not choices.get("rows") else "Chưa món nào đủ nguyên liệu." if only.button_pressed else "Không có món nào khớp."

func show_enough(ids:Array):
	enough = {}
	for id in ids:
		enough[id] = true
	if only.button_pressed:
		filter(false)

func display_components(data:Dictionary,images:Dictionary):
	textures = images
	parts = data
	for child in materials.get_children():
		child.free()
	for card in data.materials:
		materials.add_child(material(card))
	var product:Dictionary = data.products[0] if data.products else {}
	title.text = product.get("name","")
	if kit:
		title.add_theme_font_size_override("font_size",Kit.Fit.points(title.get_theme_font("font"),title.text,Vector2(370,74),40,22,false))
	stage.show_item(portrait(product),status.get("locked",false))
	var row := chosen_row()
	about.text = " · ".join([choices.get("kinds",{}).get(row.get("kind",-1),"")]+([row.note] if row else []))
	if row.get("locked",false):
		about.text = "%s · Cấp %d"%[choices.kinds.get(row.kind,""),row.level]
	if seal:
		seal.texture = kit.image("che-tao/"+EMBLEMS[row.series-1]) if row.get("series",0)>0 else null
	var chance := PackedStringArray()
	for i in data.products.size():
		var card:Dictionary = data.products[i]
		chance.append("[color=#%s]%s %d%%[/color]"%[Kit.tone(card.color).to_html(false),grade(i),card.rate])
	chances.text = "Thành phẩm: "+("1 "+product.name if data.products.size()==1 else " · ".join(chance)) if product else ""

# Các bậc của cùng một món khác nhau ở phần sau dấu gạch, như "Trảm Mã Đao - Thương Lang". Khác hẳn món thì gọi bằng tên.
func grade(index:int) -> String:
	var all_products:Array = parts.products
	var base:String = all_products[0].name.get_slice(" - ",0)
	return TIERS[index] if index<3 and all_products.all(func(card): return card.name.get_slice(" - ",0)==base) else all_products[index].name

func portrait(card:Dictionary) -> Texture2D:
	if not card:
		return null
	return kit.portrait(textures,card.icon) if kit else Kit.item(textures,card.icon)

func material(card:Dictionary) -> Control:
	var row := Button.new()
	row.custom_minimum_size = Vector2(350,80)
	row.flat = true
	row.tooltip_text = card.name
	for state in ["normal","hover","pressed","focus"]:
		row.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var box := Cell.new()
	if kit:
		kit.cell(box)
	row.add_child(box)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.focus_mode = FOCUS_NONE
	box.scale = Vector2.ONE*0.825
	box.position = Vector2(0,7)
	box.display(card.merged({"count":1},true),textures,false)
	var name := Label.new()
	put(name,Rect2(78,4,178,72),card.name,row)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 2
	var figure := Label.new()
	put(figure,Rect2(250,4,96,72),"",row)
	figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.set_meta("figure",figure)
	row.set_meta("card",card)
	var line := ColorRect.new()
	line.color = Color("8a7a5877")
	line.mouse_filter = MOUSE_FILTER_IGNORE
	put(line,Rect2(0,79,346,1),"",row)
	if kit:
		kit.write(name,kit.TEXT,25)
		name.add_theme_constant_override("line_spacing",-7)
		kit.write(figure,kit.VALUE,26)
	tally_material(row)
	row.pressed.connect(func():
		say("%s\nCó %d, cần %d.\n%s"%[card.name,card.owned,card.need*amount,card.where],Vector2(880,row.global_position.y/SCALE-host.global_position.y/SCALE-30),card))
	return row

func tally_material(row:Control):
	var card:Dictionary = row.get_meta("card")
	# Đang chế thì server đã trừ đồ của lần này, so với cả đợt sẽ thành thiếu giả: chỉ nói mỗi lần cần mấy.
	var busy:bool = status.get("total",0)>0 or status.get("pending",false)
	var need:int = card.need*(1 if busy else amount)
	var figure:Label = row.get_meta("figure")
	figure.text = "%d/%d"%[card.owned,need]
	figure.add_theme_color_override("font_color",Kit.INK if busy else GOOD if card.owned>=need else BAD)
	if kit:
		figure.add_theme_font_size_override("font_size",Kit.Fit.points(figure.get_theme_font("font"),figure.text,Vector2(92,60),26,15,false))

func refresh_amount():
	if status.is_empty():
		return
	figure.text = str(amount)
	var busy:bool = status.total>0 or status.pending
	less.disabled = busy or amount<=1
	more.disabled = busy or amount>=status.most
	most.disabled = busy or status.most<=1
	for row in materials.get_children():
		tally_material(row)
	cost.text = "%s %d · EXP +%d"%[status.unit.capitalize().left(1)+status.unit.substr(1),status.cost*amount,status.gain*amount]
	cost.visible = status.selected or status.locked

func update_status(next:Dictionary):
	status = next
	# Đợt dừng sớm: nói đã xong mấy lần, rồi vì sao.
	if batch>1 and status.total==0 and status.made<batch:
		var why:String = status.hint if status.refused else status.warnings[0] if status.warnings else ""
		outcome = ["Dừng ở %d/%d%s"%[status.made,batch,": "+why if why else "."],BAD if why else Kit.INK]
	batch = status.total
	if status.total==0 and not status.pending:
		amount = clampi(amount,1,maxi(1,status.most))
	energies[0].text = "Tinh lực  %d"%status.energy[1]
	energies[1].text = "Hoạt lực  %d"%status.energy[0]
	rank.text = "%s cấp %s"%[status.trade,str(status.level) if status.level>=0 else "—"]
	if kit:
		for row in [[energies[0],25,146.0],[energies[1],25,146.0],[rank,23,176.0]]:
			row[0].add_theme_font_size_override("font_size",Kit.Fit.points(row[0].get_theme_font("font"),row[0].text,Vector2(row[2],60),row[1],14,false))
	tally.text = "EXP %d/%d"%[status.exp,status.goal] if status.goal>0 else "Cấp tối đa"
	experience.max_value = maxi(1,status.goal)
	experience.value = status.exp if status.goal>0 else 1
	var busy:bool = status.total>0 or status.pending
	progress.visible = busy
	progress.value = status.percent
	stage.dim = status.locked
	stage.charge(busy)
	var refine:bool = choices.get("gene",1)==1
	once.text = ("Đang gia công…" if refine else "Đang chế…") if busy else "Gia công" if refine else "Chế tạo"
	all.text = "Làm tất cả" if refine else "Chế tất cả"
	once.disabled = busy or not status.able
	all.disabled = not status.able
	stop.visible = busy and status.total>1
	all.visible = not stop.visible
	stop.disabled = status.stopping
	stop.text = "Đang dừng…" if status.stopping else "Dừng"
	close.disabled = false
	# Không dùng disabled vì Godot bỏ luôn hình của nút đang chọn.
	for node in modes+trades+[back]:
		node.mouse_filter = MOUSE_FILTER_IGNORE if busy else MOUSE_FILTER_STOP
		node.modulate.a = 0.6 if busy and not node.button_pressed else 1.0
	list.modulate.a = 0.6 if busy else 1.0
	write_note(busy)
	refresh_amount()

func write_note(busy:bool):
	var line := ["",Kit.INK]
	if busy:
		line[0] = "Làm nốt lần này rồi dừng." if status.stopping else "Đang làm %d/%d"%[mini(status.made+1,status.total),status.total] if status.total>1 else "Hội tụ linh khí…"
	elif outcome:
		line = outcome
	elif status.refused:
		line = [status.hint,BAD]
	elif status.warnings:
		line = ["\n".join(status.warnings.slice(0,2)) if status.warnings.size()>1 else status.warnings[0],BAD]
	elif status.hint:
		line = [status.hint,GOOD]
	elif status.selected:
		line = ["Đủ nguyên liệu",GOOD]
	note.text = line[0]
	note.add_theme_color_override("font_color",line[1])
	var good:bool = line[1]==GOOD
	stain.visible = good
	mark.visible = good and line[0].length()<20
	if kit:
		note.add_theme_font_size_override("font_size",Kit.Fit.points(note.get_theme_font("font"),note.text,Vector2(340,64),27,15))

# Món thật vừa vào túi. Không nhận ra thì chỉ nói là đã xong, không đoán.
func receive(items:Array,_turn:int):
	var again:bool = status.get("total",0)>0
	# Đợt vừa dừng sớm thì câu nói vì sao quan trọng hơn, món thì đã thấy ở khu giữa.
	var stopped:bool = outcome and outcome[1]!=GOOD and not again
	if not items:
		outcome = outcome if stopped else ["Chế xong, món mới đã vào túi.",GOOD]
		stage.reveal(Color.WHITE,again)
	else:
		var names := PackedStringArray()
		for card in items:
			names.append("Nhận %d %s%s"%[card.count,card.name,tier_of(card)])
		outcome = outcome if stopped else [", ".join(names),GOOD]
		stage.reveal(items[0].color,again)
	if status.is_empty():
		return
	write_note(again)
	# Không làm tiếp được thì một lát sau nhường chỗ cho câu nói vì sao nút xám.
	var said := outcome
	await get_tree().create_timer(2.5).timeout
	if is_same(said,outcome) and said[1]==GOOD and status.warnings and status.total==0 and not status.pending:
		outcome = []
		write_note(false)

func tier_of(card:Dictionary) -> String:
	var all_products:Array = parts.get("products",[])
	for i in all_products.size():
		if all_products[i].id==card.id and all_products.size()>1 and grade(i)!=card.name:
			return " · "+grade(i)
	return ""
