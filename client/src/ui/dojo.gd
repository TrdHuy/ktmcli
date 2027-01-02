# Bảng chọn phái của chuỗi tân thủ (KiemTheMobile#517): chọn lần đầu, đổi giữa chừng, bái sư. Dữ liệu ghi ở PanelView.DOJO. Vẽ trên khung
# 2230x1080 của hình mẫu, nền phủ kín màn. Gói hình thiếu món thì vẫn là nút thường, chức năng như nhau.
extends Control

const Kit = preload("kit.gd")
const Figure = preload("dojo_figure.gd")
const ART := ["vao-game/nen_nhan_vat","vao-game/the_ngang","vao-game/the_ngang_chon","chung/bien_tieu_de","chung/nut_chinh","chung/nut_phu","chung/nut_khoa",
	"chung/nut_dong","chung/o_thuong","chung/o_dang_chon","nhan-vat/he_kim","nhan-vat/he_moc","nhan-vat/he_thuy","nhan-vat/he_hoa","nhan-vat/he_tho"]
const EMBLEMS := ["","nhan-vat/he_kim","nhan-vat/he_moc","nhan-vat/he_thuy","nhan-vat/he_hoa","nhan-vat/he_tho"]
const TITLES := {"first":"Chọn võ học","change":"Đổi võ học","join":"Bái sư"}
const ACCEPTS := {"first":"Vào thử","change":"Đổi sang phái này","join":"Bái sư"}
const TIPS := {"first":"Thử xong đổi phái khác lúc nào cũng được.\nTới cấp 10 mới phải chọn hẳn.",
	"change":"Máu, nội lực và hồi chiêu được giữ nguyên.\nĐang đánh nhau thì chưa đổi được.",
	"join":"Chọn hẳn một phái và một nhánh.\nChiêu thử của phái này còn dùng tới cấp 50."}
const FRAME := Vector2(2230,1080)
const DARK := Color("3a2409")                                # chữ trên thẻ đang chọn và nút phụ
const LIGHT := Color("fff3d0")
const ALARM := Color("ffb49a")

var panel := Control.new()
var host := Control.new()
var back := TextureRect.new()
var shade := ColorRect.new()                                 # nền tối khi gói chưa có hình
var figure := Figure.new()
var list := Control.new()
var schools := []              # nút phái, theo thứ tự state.factions
var sheet := Panel.new()
var tabs := []
var skills := Control.new()
var cells := []
var named := Label.new()
var words := Label.new()
var clip := Panel.new()
var double := Figure.new()     # cũng nhân vật đó, nhỏ hơn để thấy hết hiệu ứng
var loading := Label.new()     # hình của chiêu đang xem chưa về đủ
var heading := Label.new()
var tip := Label.new()
var accept := Button.new()
var close := Button.new()
var veil := ColorRect.new()
var box := Panel.new()
var question := Label.new()
var warning := Label.new()
var again := Button.new()
var sure := Button.new()
var kit = null
var textures := {}
var state := {}
var events := []
var watched := []              # phái, nhánh, chiêu đang xem
var calm := false:
	set(value):
		calm = value
		figure.calm = value
		double.calm = value

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(panel)
	panel.hide()
	panel.mouse_filter = MOUSE_FILTER_STOP
	panel.visibility_changed.connect(func():
		if not panel.visible:
			veil.hide())
	shade.color = Color("18232c")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for node in [shade,back]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		panel.add_child(node)
	panel.add_child(host)
	host.size = FRAME
	host.mouse_filter = MOUSE_FILTER_IGNORE
	put(figure,Rect2(640,0,860,1080))
	figure.clip_contents = true
	figure.feet = Vector2(360,860)
	figure.tall = 460
	center(put(heading,Rect2(810,18,610,96)))
	put(list,Rect2(40,140,600,684))
	list.mouse_filter = MOUSE_FILTER_IGNORE
	put(sheet,Rect2(1500,135,690,770))
	put(skills,Rect2(39,117,612,110),sheet)
	skills.mouse_filter = MOUSE_FILTER_IGNORE
	put(named,Rect2(39,240,612,46),sheet)
	named.clip_text = true
	put(words,Rect2(39,288,612,104),sheet)
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(clip,Rect2(39,410,612,318),sheet)
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	put(double,Rect2(3,3,606,312),clip)
	double.clip_contents = true
	double.feet = Vector2(303,232)
	double.tall = 130
	center(put(loading,Rect2(0,0,606,46),clip))
	loading.text = "Đang tải…"
	loading.add_theme_color_override("font_color",LIGHT)
	put(tip,Rect2(60,940,800,112))
	tip.add_theme_stylebox_override("normal",flat(Color("10181ccc"),10,30,14))
	put(accept,Rect2(1570,930,550,112))
	accept.pressed.connect(go)
	put(close,Rect2(2100,20,96,96)).text = "✕"
	close.pressed.connect(func(): say("close"))
	build_question()

func build_question():
	panel.add_child(veil)
	veil.color = Color("0b1016b0")
	veil.hide()
	put(box,Rect2(465,290,1300,500),veil)
	center(put(question,Rect2(70,50,1160,80),box))
	center(put(warning,Rect2(70,156,1160,110),box))
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(again,Rect2(230,330,400,100),box).text = "Xem lại"
	put(sure,Rect2(670,330,400,100),box).text = "Bái sư"
	again.pressed.connect(veil.hide)
	sure.pressed.connect(func():
		veil.hide()
		say("join",{"faction":state.faction,"route":state.route}))

func put(node:Control,area:Rect2,parent:Control=host) -> Control:
	parent.add_child(node)
	node.position = area.position
	node.size = area.size
	if node is Label:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	elif node is Button:
		node.focus_mode = FOCUS_NONE
	return node

func center(label:Label):
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func flat(color:Color,corner:int,side:=0,top:=0) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.set_corner_radius_all(corner)
	for edge in [SIDE_LEFT,SIDE_RIGHT]:
		result.set_content_margin(edge,side)
	for edge in [SIDE_TOP,SIDE_BOTTOM]:
		result.set_content_margin(edge,top)
	return result

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back.texture = kit.image("vao-game/nen_nhan_vat")
	var sign:Panel = kit.panel("chung/bien_tieu_de",Rect2(810,18,610,100))
	host.add_child(sign)
	host.move_child(sign,heading.get_index())
	kit.write(heading,kit.TITLE,46,kit.CREAM)
	for paper in [[sheet,"f4ecd9ee"],[box,"f4ecd9f5"]]:
		var look := flat(Color(paper[1]),10)
		look.border_color = Color("2b3236")
		look.set_border_width_all(5)
		paper[0].add_theme_stylebox_override("panel",look)
		var line := flat(Color.TRANSPARENT,3)
		line.border_color = Color("b08a45")
		line.set_border_width_all(2)
		var rim := Panel.new()
		rim.add_theme_stylebox_override("panel",line)
		kit.place(rim,Rect2(Vector2(12,12),paper[0].size-Vector2(24,24)))
		paper[0].add_child(rim)
		paper[0].move_child(rim,0)
	var screen := flat(Color("2b3236"),6)
	clip.add_theme_stylebox_override("panel",screen)
	kit.write(named,kit.VALUE,34)
	kit.write(words,kit.TEXT,25)
	kit.write(tip,kit.TEXT,30,LIGHT)
	kit.write(loading,kit.TEXT,25,LIGHT)
	kit.button(accept,"chung/nut_chinh",40)
	kit.button(sure,"chung/nut_chinh",40)
	kit.button(again,"chung/nut_phu",40,DARK)
	for button in [accept,sure,again]:
		button.add_theme_font_override("font",kit.font(kit.VALUE))
	kit.symbol(close,"chung/nut_dong",88)
	kit.write(question,kit.TITLE,54)
	kit.write(warning,kit.TEXT,33)

func layout(view:Vector2):
	if not panel.visible:
		return
	for node in [panel,shade,back,veil]:
		node.position = Vector2.ZERO
		node.size = view
	var fit := minf(view.x/FRAME.x,view.y/FRAME.y)
	var corner := ((view-FRAME*fit)/2).round()
	host.scale = Vector2.ONE*fit
	host.position = corner
	box.scale = host.scale
	box.position = corner+Vector2(465,290)*fit

func say(action:String,data:={}):
	events.append({"op":"dojo","action":action}.merged(data))

func look(faction:int,route:int,skill:int):
	if state.busy:
		display(state,textures)
	else:
		say("look",{"faction":faction,"route":route,"skill":skill})

func go():
	if state.busy:
		return
	if state.mode=="join":
		question.text = "Bái nhập %s?"%faction().name
		warning.text = "Nhánh %s. Sau khi bái sư, không đổi phái tạm được nữa."%route().name
		veil.show()
	else:
		say("choose",{"faction":state.faction,"route":state.route})

static func pick(rows:Array,id:int) -> Dictionary:
	for row in rows:
		if row.id==id:
			return row
	return {}

func faction() -> Dictionary:
	return pick(state.factions,state.faction)

func route() -> Dictionary:
	return pick(faction().get("routes",[]),state.route)

func display(next:Dictionary,pictures:Dictionary):
	textures = pictures
	if [next.faction,next.route,next.skill]!=watched:
		watched = [next.faction,next.route,next.skill]
		loading.show()
	state = next
	if state.mode!="join" or state.busy:
		veil.hide()
	heading.text = TITLES[state.mode]
	tip.text = state.refusal if state.refusal else TIPS[state.mode]
	tip.add_theme_color_override("font_color",ALARM if state.refusal else LIGHT)
	accept.text = "Đang chờ…" if state.busy else ACCEPTS[state.mode]
	accept.disabled = state.busy or not route()
	close.visible = state.mode!="first"
	show_schools()
	show_routes()
	panel.show()
	layout(get_viewport_rect().size)

func show_schools():
	while schools.size()<state.factions.size():
		var i := schools.size()
		var button := Button.new()
		put(button,Rect2((i%2)*306,i/2*116,294,104),list)
		button.toggle_mode = true
		button.pressed.connect(func(): look(state.factions[i].id,0,0))
		var emblem := TextureRect.new()
		put(emblem,Rect2(24,20,62,62),button)
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var title:Label = put(Label.new(),Rect2(94,0,160,104),button)
		var note:Label = put(Label.new(),Rect2(94,58,160,28),button)
		if kit:
			card(button)
			kit.write(title,kit.SECTION,30,kit.CREAM)
			kit.write(note,kit.TEXT,21,kit.CREAM)
		schools.append({"node":button,"emblem":emblem,"title":title,"note":note})
	for i in schools.size():
		var row:Dictionary = schools[i]
		row.node.visible = i<state.factions.size()
		if not row.node.visible:
			continue
		var data:Dictionary = state.factions[i]
		var chosen:bool = data.id==state.faction
		row.node.set_pressed_no_signal(chosen)
		row.node.disabled = data.locked!=""
		row.node.modulate = Color(0.6,0.6,0.6) if data.locked else Color.WHITE
		row.title.text = data.name
		row.title.size.y = 84 if data.locked else 104
		row.note.text = data.locked
		if kit:
			row.emblem.texture = kit.image(EMBLEMS[clampi(data.element,0,5)]) if data.element else null
			row.title.add_theme_color_override("font_color",DARK if chosen else kit.CREAM)

# Thẻ ngang của phái và nhánh.
func card(button:Button):
	kit.button(button,"vao-game/the_ngang",31)
	button.add_theme_font_override("font",kit.font(kit.SECTION))
	button.set_meta("loai","tab")
	for look in ["pressed","hover_pressed"]:
		button.add_theme_stylebox_override(look,stretched("vao-game/the_ngang_chon"))
		button.add_theme_color_override("font_%s_color"%look,DARK)
	for look in ["normal","hover","disabled"]:
		button.add_theme_stylebox_override(look,stretched("vao-game/the_ngang"))

# Thẻ ngắn hơn hình nhiều nên co cả hình, cắt ba đoạn thì lộ chỗ nối.
func stretched(key:String) -> StyleBoxTexture:
	var result := StyleBoxTexture.new()
	result.texture = kit.image(key)
	return result

func show_routes():
	var routes:Array = faction().get("routes",[])
	while tabs.size()<routes.size():
		var i := tabs.size()
		var button := Button.new()
		put(button,Rect2(),sheet)
		button.toggle_mode = true
		button.clip_text = true
		button.pressed.connect(func(): look(state.faction,faction().routes[i].id,0))
		if kit:
			card(button)
		tabs.append(button)
	var wide := (612.0-12*(routes.size()-1))/maxi(1,routes.size())
	for i in tabs.size():
		tabs[i].visible = i<routes.size()
		if tabs[i].visible:
			tabs[i].text = routes[i].name
			tabs[i].position = Vector2(39+i*(wide+12),31)
			tabs[i].size = Vector2(wide,68)
			tabs[i].set_pressed_no_signal(routes[i].id==state.route)
	show_skills(route().get("skills",[]))

func show_skills(rows:Array):
	while cells.size()<rows.size():
		var i := cells.size()
		var button := Button.new()
		put(button,Rect2(i*126,0,110,110),skills)
		button.toggle_mode = true
		button.pressed.connect(func(): look(state.faction,state.route,route().skills[i].id))
		var icon := TextureRect.new()
		put(icon,Rect2(13,13,84,84),button)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		if kit:
			kit.button(button,"chung/o_thuong",20)
			for look in ["pressed","hover_pressed"]:
				button.add_theme_stylebox_override(look,kit.box("chung/o_dang_chon"))
		cells.append({"node":button,"icon":icon})
	for i in cells.size():
		cells[i].node.visible = i<rows.size()
		if cells[i].node.visible:
			cells[i].icon.texture = Kit.skill(textures,rows[i].icon)
			cells[i].node.set_pressed_no_signal(rows[i].id==state.skill)
	var chosen := pick(rows,state.skill)
	named.text = chosen.get("name","")+("" if chosen.get("attack",true) else " (hỗ trợ)")
	words.text = chosen.get("text","")

func perform(data:Dictionary):
	if panel.visible and data.skill==state.skill:
		figure.play(data.poses,data.effect)
		double.play(data.poses,data.effect)
		loading.visible = not data.effect
