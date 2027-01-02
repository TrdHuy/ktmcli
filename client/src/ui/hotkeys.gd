extends Control

const Markup = preload("markup.gd")
const Kit = preload("kit.gd")
const Fit = preload("fit_text.gd")
const SLOTS := [
	Rect2(985.78,521.5,180,180),Rect2(825.78,624.5,134,134),
	Rect2(825.78,470.9,134,134),Rect2(945.78,363.5,134,134),
	Rect2(1107.78,363.5,134,134),
	Rect2(743,824,88,88),Rect2(940,824,88,88),Rect2(1137,824,88,88),Rect2(301.29,587,140,140)]
const AURA := 8                                              # ô Vòng sáng, các ô trước nó là ô kỹ năng
const LABELS := ["Đánh chính","Ô 1","Ô 2","Ô 3","Ô 4","Ô 5","Ô 6","Ô 7","Vòng sáng"]
# Tên kỹ năng của từng ô: dưới ô đánh chính và vòng sáng, bên trái hai ô trái, trên hai ô trên, dưới ba ô của cột sát cạnh phải màn.
const NAMES := [
	[Rect2(965,704,212,64),VERTICAL_ALIGNMENT_TOP],[Rect2(676,652,146,80),VERTICAL_ALIGNMENT_CENTER],
	[Rect2(676,498,146,80),VERTICAL_ALIGNMENT_CENTER],[Rect2(933,290,158,70),VERTICAL_ALIGNMENT_BOTTOM],
	[Rect2(1097,290,158,70),VERTICAL_ALIGNMENT_BOTTOM],
	[Rect2(694,912,186,64),VERTICAL_ALIGNMENT_TOP],[Rect2(891,912,186,64),VERTICAL_ALIGNMENT_TOP],[Rect2(1088,912,186,64),VERTICAL_ALIGNMENT_TOP],[Rect2(171,729,400,42),VERTICAL_ALIGNMENT_TOP]]
const LINE := Vector2(580,118)                               # một dòng của danh sách chọn
const MAIN := Rect2(0,953,177,178)
const SUB := Rect2(177,953,133,134)
const HALO := Rect2(310,953,138,140)
var textures := {}
var events := []
var frame := Panel.new()
var chooser := Control.new()
var popup := Panel.new()
var scroll := ScrollContainer.new()
var row := VBoxContainer.new()
var buttons := []
var icons := []
var names := []
var ring:TextureRect
var options := []
var slots := []
var selected := -1
var reset_button:Button
var close_button:Button
var cancel:Button
var art := []
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_nho","chung/khung_menu",
	"chung/dau_muc","chung/duong_ke","hud/nen_ky_nang_trong","hud/vong_ky_nang","hud/vong_dang_chon",
	"chung/dong_ds","chung/dong_ds_chon","chung/nut_chinh"]
# Ba tên phần in sẵn trong hình nền cũ, đứng đúng chỗ cũ.
const HEADERS := [["Thiết lập kỹ năng tay trái",Rect2(48,112,560,56)],["Thiết lập kỹ năng tay phải",Rect2(706,112,560,56)],
	["Thiết lập vòng sáng hỗ trợ",Rect2(48,806,560,56)]]
var kit = null
var notes := []

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func picture(parent:Control,rect:Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(parent,image,rect)
	return image

func button(parent:Control,rect:Rect2,label:String,region:Rect2,inner:=Rect2()) -> Button:
	var control := Button.new()
	control.text = label
	control.clip_text = true
	place(parent,control,rect)
	var image := picture(control,inner if inner.has_area() else Rect2(Vector2.ZERO,rect.size))
	art.append([control,image,region])
	return control

func description(parent:Control,rect:Rect2,text:String,points:int,justify:=false):
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.text = Markup.colors(text)
	Markup.resize(label,points)
	# Approximate the centered underlay of the assignment prefab's SDF material.
	if parent==frame:
		label.add_theme_color_override("font_outline_color",Color(0.24528301,0,0))
		label.add_theme_constant_override("outline_size",5)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if justify:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL
	place(parent,label,rect)
	label.fit_content = true
	notes.append(label)

func _ready():
	hide()
	add_child(frame)
	frame.size = Vector2(1337,1000)
	description(frame,Rect2(35.4,303,590.6,95.2),"     <color=yellow>Vòng sáng</color> hỗ trợ <color=green>bản thân và đồng đội</color>, cũng có thể gây hiệu quả xấu lên <color=green>kẻ địch</color>. Có thể <color=orange>bật/tắt</color> tùy ý.",30)
	description(frame,Rect2(678.2,170,562.6,100.4),"     Kỹ năng <color=yellow>tay trái</color>, tấn công về phía <color=green>mục tiêu chỉ định</color> hoặc <color=green>tự chọn mục tiêu</color> nếu <color=orange>không có</color> mục tiêu chỉ định.",30,true)
	description(frame,Rect2(706,788,574,36),"Ba ô ở cạnh phải màn hình, từ trên xuống",24)
	for i in SLOTS.size():
		var control := button(frame,SLOTS[i],LABELS[i],MAIN if i==0 else (HALO if i==AURA else SUB))
		control.pressed.connect(show_group.bind(i))
		buttons.append(control)
		var inset := 20 if i==0 else (12 if i==AURA else 7)
		icons.append(picture(control,Rect2(Vector2.ONE*inset,control.size-Vector2.ONE*2*inset)))
		var caption := Label.new()
		place(frame,caption,NAMES[i][0])
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = NAMES[i][1]
		names.append(caption)
	reset_button = button(frame,Rect2(1180,658,113,101),"Đặt lại",Rect2(448,953,110,101))
	reset_button.pressed.connect(reset)
	close_button = button(frame,Rect2(1237,0,100,100),"Đóng",Rect2(558,953,90,87),Rect2(18,18,64,64))
	close_button.pressed.connect(hide)
	add_child(chooser)
	chooser.hide()
	chooser.add_child(popup)
	popup.size = Vector2(640,860)
	description(popup,Rect2(21,18,539,48),"<color=#fbff00>Thiết lập kỹ năng</color>",36)
	description(popup,Rect2(29.3,72,581,103.1),"Chạm vào kỹ năng để xem <color=green>chi tiết</color>, ấn <color=orange>Đặt</color> để đưa kỹ năng vào ô đang chọn.",26,true)
	art.append([null,picture(popup,Rect2(78,166,484.72,4.87)),Rect2(0,1131,498,5)])
	cancel = button(popup,Rect2(540,0,100,100),"Đóng",Rect2(648,953,42,50),Rect2(42.17,12.25,45.66,51.49))
	cancel.pressed.connect(dismiss)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(popup,scroll,Rect2(24,180,LINE.x+12,652))
	row.add_theme_constant_override("separation",8)
	scroll.add_child(row)

# Thay hình và font, không đổi chỗ hay cỡ của nút và vùng cuộn. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	popup.add_theme_stylebox_override("panel",kit.box("chung/khung_menu",0.6))
	kit.backdrop(frame,"Thiết Lập Kỹ Năng",Rect2(-14,22,1365,976),520.0)
	kit.rule(frame,Rect2(40,772,1257,22))
	kit.rule(frame,Rect2(649,110,22,656))
	for row in HEADERS:
		frame.add_child(kit.panel("chung/dau_muc",row[1]))
		var header := Label.new()
		header.text = row[0]
		header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kit.write(header,kit.TITLE,30,kit.CREAM)
		frame.add_child(kit.place(header,Rect2(row[1].position+Vector2(46,0),row[1].size)))
	for label in notes:
		var light:bool = popup.is_ancestor_of(label)
		kit.write(label,kit.TEXT,roundi(label.get_theme_font_size("normal_font_size")*1.1),kit.CREAM if light else kit.INK)
		label.add_theme_constant_override("line_separation",-6)
		if not light:
			label.text = kit.on_paper(label.text)
			label.add_theme_constant_override("outline_size",0)
	for caption in names:
		kit.write(caption,kit.TEXT,27,kit.INK)
	ring = kit.picture("hud/vong_dang_chon",Rect2())
	ring.hide()
	frame.add_child(ring)
	frame.move_child(ring,names[0].get_index())                # vầng sáng nằm dưới tên của ô
	for part in art:
		part[1].hide()
		if part[0]:
			part[0].flat = true
			part[0].text = ""
	for i in buttons.size():
		var extent:float = buttons[i].size.y
		buttons[i].add_child(kit.picture("hud/nen_ky_nang_trong",ring_disc(extent)))
		buttons[i].move_child(buttons[i].get_child(-1),0)
		kit.place(icons[i],ring_disc(extent))
		buttons[i].add_child(kit.picture("hud/vong_ky_nang",Rect2(0,0,extent,extent)))
	kit.symbol(close_button,"chung/nut_dong",74)
	kit.symbol(cancel,"chung/nut_dong",60)
	reset_button.flat = false
	reset_button.text = "Đặt\nlại"
	reset_button.add_theme_constant_override("line_spacing",-14)
	kit.button(reset_button,"chung/nut_nho",30)

# Chỗ của icon tròn trong hud/vong_ky_nang (306x320) cao bằng ô.
static func ring_disc(extent:float) -> Rect2:
	var disc := extent*0.803
	return Rect2(extent*0.497-disc/2,extent*0.508-disc/2,disc,disc)

func layout(view:Vector2):
	size = view
	chooser.size = view
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	frame.scale = Vector2.ONE*ratio
	frame.position = (view-frame.size*ratio)/2
	popup.scale = frame.scale
	settle()

# Hộp chọn nằm ở nửa bên kia của bảng, ô đang đặt luôn thấy được.
func settle():
	popup.position = frame.position+Vector2(684 if selected==AURA else 12,104)*frame.scale

func region(atlas:Texture2D,box:Rect2) -> AtlasTexture:
	var image := AtlasTexture.new()
	image.atlas = atlas
	image.region = box
	return image

func decorate(panel:Panel,atlas:Texture2D,box:Rect2):
	var style := StyleBoxTexture.new()
	style.texture = atlas
	style.region_rect = box
	panel.add_theme_stylebox_override("panel",style)

func skill_icon(entry:Dictionary) -> Texture2D:
	return Kit.skill(textures,entry.get("icon",[]))

func open(data:Dictionary):
	if visible:
		return
	dismiss()
	var sheet:Texture2D = textures.get("hand_skill")
	if sheet and not kit:
		decorate(frame,sheet,Rect2(0,0,1273,953))
		decorate(popup,sheet,Rect2(823,953,450,380))
		for part in art:
			part[1].texture = region(sheet,part[2])
			if part[0]:
				part[0].flat = true
				part[0].text = ""
	refresh(data)
	show()

func refresh(data:Dictionary,changed:int=-2):
	options = data.groups
	slots = data.slots
	if changed>=0:                                           # vừa đặt từ khung chi tiết kỹ năng
		dismiss()
	for i in SLOTS.size():
		var entry:Dictionary = data.slots[i]
		icons[i].texture = skill_icon(entry)
		icons[i].visible = icons[i].texture!=null
		Fit.fit(names[i],entry.get("name",""),27)
		names[i].add_theme_constant_override("line_spacing",-6)
		if not kit and not textures.get("hand_skill"):
			buttons[i].text = entry.get("name",LABELS[i])

func show_group(index:int):
	if not visible or chooser.visible:
		return
	selected = index
	var group:Array = options[0 if index==0 else (2 if index==AURA else 1)]
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if slots[index]:
		add_line(slots[index],true)
	for entry in group:
		add_line(entry,false)
	scroll.scroll_vertical = 0
	settle()
	if ring:
		kit.place(ring,kit.around("hud/vong_dang_chon",buttons[index].position+buttons[index].size/2,buttons[index].size.y*0.9))
		ring.show()
	chooser.show()

# Một kỹ năng: icon, tên, cấp. Chạm vào dòng thì xem chi tiết. Kỹ năng đang nằm trong ô thì không có nút Đặt.
func add_line(entry:Dictionary,current:bool):
	var line := Button.new()
	line.custom_minimum_size = LINE
	line.pressed.connect(inspect.bind(entry.id,current))
	row.add_child(line)
	var extent := LINE.y-18
	var image := picture(line,Rect2(12,9,extent,extent))
	image.texture = skill_icon(entry)
	var title := Label.new()
	var level := Label.new()
	var width := LINE.x-extent-24-142
	for part in [[title,Rect2(extent+24,4,width,68)],[level,Rect2(extent+24,68,width,38)]]:
		part[0].mouse_filter = MOUSE_FILTER_IGNORE
		part[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		place(line,part[0],part[1])
	level.text = "Cấp %d"%entry.level if entry.get("level",0)>0 else ""
	if kit:
		kit.row(line)
		kit.place(image,Rect2(ring_disc(extent).position+Vector2(12,9),ring_disc(extent).size))
		line.add_child(kit.picture("hud/vong_ky_nang",Rect2(12,9,extent,extent)))
		kit.write(title,kit.TITLE,32,kit.INK)
		kit.write(level,kit.TEXT,27,kit.ACCENT)
	Fit.fit(title,entry.name,32)
	title.add_theme_constant_override("line_spacing",-6)
	var place_box := Rect2(LINE.x-138,26,124,66)
	if current:
		var mark := Label.new()
		mark.text = "Đang đặt"
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		place(line,mark,place_box)
		if kit:
			kit.write(mark,kit.TEXT,27,kit.INK)
		return
	var assign := Button.new()
	assign.text = "Đặt"
	assign.pressed.connect(pick.bind(entry.id))
	place(line,assign,place_box)
	if kit:
		kit.button(assign,"chung/nut_chinh",32)

# Khung chi tiết của cửa sổ kỹ năng, có thêm nút Đặt khi kỹ năng chưa nằm trong ô.
func inspect(id:int,current:bool):
	if visible and chooser.visible:
		events.append({"op":"tree","action":"info","id":id,"slot":-1 if current else selected})

func dismiss():
	selected = -1
	chooser.hide()
	if ring:
		ring.hide()

func pick(id:int):
	if visible and chooser.visible:
		events.append({"op":"hotkey","index":selected,"id":id})
		dismiss()

func reset():
	if visible and not chooser.visible:
		events.append({"op":"hotkey","index":-1,"id":-1})
