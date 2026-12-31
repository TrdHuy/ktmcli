extends Control

signal fulfilled                                             # một nhiệm vụ đang theo vừa đủ điều kiện trả

const Spans = preload("name_spans.gd")
const Markup = preload("markup.gd")
const SEAL := "chuyen-dong/dau_an"
const Hole = preload("camera_hole.gd")
const SCHOOL_COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
const HIDDEN_X := -522.0
const TOP := 312.0                                            # khung 2230x1080, ngay dưới cụm nhân vật
const LIFT := 124.0                                           # cụm nhân vật thu gọn thì bảng dời lên bấy nhiêu (KiemTheMobile#429)
const SLIDE_TIME := 0.2
const TASKS := Rect2(20,31,369,237)                           # chỗ dành cho danh sách nhiệm vụ, theo khung
var rows := {}
var roster := VBoxContainer.new()
var leader := -1
var group := -1
var manage := Button.new()
var tab := Button.new()
var quests := Button.new()
var collapse := Button.new()
var expand := Button.new()
var shift := 0.0
var holes := []                                              # lỗ camera, xem camera_hole.gd
var folded := false
var lift := 0.0
var elapsed := SLIDE_TIME
var detail := {}
var frame := Panel.new()
var allies := ScrollContainer.new()
var tasks := ScrollContainer.new()
var scroll_body := Control.new()                               # cả danh sách, nên kéo từ khoảng trống nào trong khung cũng cuộn được
var pane := Control.new()                                     # phần của scroll_body đang được nhìn thấy, xem trim()
var seal:TextureRect                                          # con dấu lúc trả xong nhiệm vụ, gói cũ chưa có hình thì null
var more:TextureRect                                          # mũi tên báo bên dưới còn nhiệm vụ
var below := false
var tail := Control.new()                                     # đệm cuối danh sách, để cuộn hết vẫn dừng được ở mép một dòng
var dragging := false
var glide:Tween
var entries := VBoxContainer.new()
var tracked := []
var task_nodes := {}
var events := []
var sheet:Texture2D

func place(parent:Control,node:Control,rect:Rect2):
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	place(self,frame,Rect2(48,14,408,278))
	pane.mouse_filter = MOUSE_FILTER_IGNORE
	pane.clip_contents = true
	place(frame,tasks,TASKS)
	place(frame,allies,Rect2(20,34,369,182))
	for scroll in [tasks,allies]:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.scroll_deadzone = 6
	scroll_body.mouse_filter = MOUSE_FILTER_PASS
	scroll_body.size_flags_horizontal = SIZE_EXPAND_FILL
	tasks.add_child(scroll_body)
	scroll_body.add_child(pane)
	pane.add_child(entries)
	entries.minimum_size_changed.connect(fit)
	scroll_body.resized.connect(fit)
	tail.mouse_filter = MOUSE_FILTER_IGNORE
	tail.hide()
	entries.add_child(tail)
	entries.sort_children.connect(arrange)
	tasks.get_v_scroll_bar().value_changed.connect(func(_value): trim())
	tasks.scroll_started.connect(grab)
	tasks.scroll_ended.connect(settle)
	allies.add_child(roster)
	entries.add_theme_constant_override("separation",10)
	roster.add_theme_constant_override("separation",0)
	var tabs := ButtonGroup.new()
	for b in [quests,tab]:
		b.toggle_mode = true
		b.button_group = tabs
	quests.button_pressed = true
	quests.text = "N. vụ"
	tab.text = "Đội"
	manage.text = "Quản lý đội"
	collapse.text = "‹"
	expand.text = "›"
	place(frame,quests,Rect2(410,48,66,112))
	place(frame,tab,Rect2(410,162,66,112))
	place(frame,manage,Rect2(114,218,180,48))
	place(self,collapse,Rect2(456,-10,68,68))
	place(self,expand,Rect2(538,-10,68,68))                  # shift đẩy cả bảng ra ngoài mép, nút này còn lại sát mép
	collapse.pressed.connect(slide.bind(true))
	expand.pressed.connect(slide.bind(false))
	set_process(false)

func region(box:Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = box
	return texture

func style(box:Rect2) -> StyleBoxTexture:
	var skin := StyleBoxTexture.new()
	skin.texture = sheet
	skin.region_rect = box
	return skin

func decorate(atlas:Texture2D):
	if kit or not atlas or sheet==atlas:
		return
	sheet = atlas
	frame.add_theme_stylebox_override("panel",style(Rect2(0,0,394,313)))
	var keys := [[quests,Rect2(394,0,70,125)],[tab,Rect2(464,0,70,125)],
		[manage,Rect2(394,227,200,55)],[collapse,Rect2(534,0,50,50)],[expand,Rect2(534,0,50,50)]]
	for pair in keys:
		var b:Button = pair[0]
		b.text = ""
		b.flat = true
		b.icon = region(pair[1])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		if b==expand:
			b.pivot_offset = b.size/2
			b.rotation = PI
		if b.toggle_mode:
			b.add_theme_color_override("icon_normal_color",Color("999999"))
			b.add_theme_color_override("icon_pressed_color",Color.WHITE)

# Mảnh của ảnh ghép cũ -> món thế chỗ.
const PIECES := {Rect2(394,125,102,102):"hud/khung_chan_dung",Rect2(496,125,30,38):"hud/vuong_mien",
	Rect2(526,125,34,31):"chung/dau_check",Rect2(0,313,391,2):"chung/duong_ke"}
const ART := ["hud/khung_chan_dung","hud/vuong_mien","chung/dau_check","chung/duong_ke","chung/khung_hop_thoai","chung/bien_tieu_de","chung/day_treo","chung/dau_muc","hud/the_muc","hud/the_muc_chon","hud/nut_thu_gon",
	"hud/thanh_khung","hud/ruot_mau","chung/nut_chinh","chung/nut_khoa","chung/mui_xuong"]
var kit = null
var heading:Label

func dress(next):
	kit = next
	var drawn:bool = kit.ready(["hud/bang_nhiem_vu"])
	frame.add_theme_stylebox_override("panel",kit.box("hud/bang_nhiem_vu" if drawn else "chung/khung_hop_thoai",0.45))
	frame.add_child(kit.picture("chung/day_treo",Rect2(-38,-4,42,152)))
	frame.add_child(kit.panel("chung/bien_tieu_de",Rect2(66,-30,276,56)))
	heading = Label.new()
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit.place(heading,Rect2(66,-30,276,56))
	kit.caption(heading,32,kit.CREAM,kit.TITLE)
	frame.add_child(heading)
	more = kit.picture("chung/mui_xuong",Rect2(TASKS.get_center().x-20,frame.size.y-15,40,27))
	frame.add_child(more)
	if kit.ready([SEAL]):
		seal = kit.picture(SEAL,Rect2(204,72,172,172))
		seal.hide()
		frame.add_child(seal)
	for pair in [[quests,"NV"],[tab,"Tổ\nĐội"]]:
		var b:Button = pair[0]
		b.text = pair[1]
		kit.button(b,"hud/the_muc",29)
		for state in ["pressed","hover_pressed"]:
			b.add_theme_stylebox_override(state,kit.box("hud/the_muc_chon",0.45))
			b.add_theme_color_override("font_%s_color"%state,kit.INK)
		for state in ["normal","hover"]:
			b.add_theme_stylebox_override(state,kit.box("hud/the_muc",0.45))
	manage.text = "Thông tin đội"
	kit.button(manage,"chung/nut_chinh",23)
	for b in [collapse,expand]:
		kit.symbol(b,"hud/nut_thu_gon",60)
	expand.pivot_offset = expand.size/2
	expand.rotation = PI

func slide(hide_frame:bool):
	folded = hide_frame
	elapsed = 0.0
	collapse.hide()
	expand.hide()
	set_process(true)

func _process(dt:float):
	elapsed = minf(elapsed+dt,SLIDE_TIME)
	var fraction := elapsed/SLIDE_TIME
	shift = HIDDEN_X*(fraction if folded else 1.0-fraction)
	if elapsed>=SLIDE_TIME:
		set_process(false)

# Lỗ camera nằm giữa cạnh trái che đúng khung này: lui vào vừa đủ.
func aside(view:Vector2,margin:float) -> float:
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	return Hole.from_left(Rect2(Vector2(margin,(TOP-lift)*ratio)+frame.position*ratio,frame.size*ratio),holes)

func layout(margin:float,available:bool,view:Vector2) -> bool:
	if not available and elapsed<SLIDE_TIME:
		_process(SLIDE_TIME)
	var moving := elapsed<SLIDE_TIME
	var shown := available and (not folded or moving)
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	scale = Vector2.ONE*ratio
	position = Vector2(margin+shift*ratio+aside(view,margin)*(1.0-shift/HIDDEN_X),(TOP-lift)*ratio)
	visible = available
	frame.visible = shown
	tab.visible = shown
	quests.visible = shown
	tasks.visible = shown and quests.button_pressed
	allies.visible = shown and tab.button_pressed
	manage.visible = allies.visible
	if more:
		more.visible = tasks.visible and below
	if heading:
		heading.text = "Nhiệm Vụ" if quests.button_pressed else "Tổ Đội"
	collapse.visible = shown and not moving
	expand.visible = available and folded and not moving
	return allies.visible or expand.visible

func reset():
	if seal:
		seal.hide()
	due = 0
	clear()
	update_tasks([])
	events.clear()
	set_process(false)
	shift = 0.0
	folded = false
	elapsed = SLIDE_TIME
	quests.button_pressed = true
	hide()

func label_at(parent:Control,x:int,y:int,width:int) -> Label:
	var field := Label.new()
	field.clip_text = true
	field.add_theme_font_size_override("font_size",24)
	field.mouse_filter = MOUSE_FILTER_IGNORE
	place(parent,field,Rect2(x,y,width,30))
	if kit:
		kit.caption(field,28)
	return field

func image(parent:Control,box:Rect2,rect:Rect2) -> TextureRect:
	var part := TextureRect.new()
	part.mouse_filter = MOUSE_FILTER_IGNORE
	part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if kit and PIECES.has(box):
		part.texture = kit.image(PIECES[box])
		if box.size.y>2:
			part.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	elif sheet:
		part.texture = region(box)
	place(parent,part,rect)
	return part

func make_row(id:int) -> Dictionary:
	var card := Button.new()
	card.flat = true
	if kit:
		kit.hush(card)
	card.custom_minimum_size = Vector2(367,126.68)
	card.pressed.connect(pick.bind(id))
	roster.add_child(card)
	if not kit:
		image(card,Rect2(394,125,102,102),Rect2(0,12,102,102))
	var face := image(card,Rect2(),Rect2(15,26,74,74) if kit else Rect2(5,17,92,92))
	if kit:
		image(card,Rect2(394,125,102,102),kit.around("hud/khung_chan_dung",Vector2(52,63),74))
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var hp := ProgressBar.new()
	hp.mouse_filter = MOUSE_FILTER_IGNORE
	hp.max_value = 1
	hp.step = 0
	hp.show_percentage = false
	if sheet:
		hp.add_theme_stylebox_override("background",style(Rect2(0,315,280,30)))
		hp.add_theme_stylebox_override("fill",style(Rect2(534,50,24,22)))
	place(card,hp,Rect2(90,65,278.77,29))
	if kit:
		kit.gauge(hp,"hud/thanh_khung","hud/ruot_mau")
	var caption := label_at(card,90,63,278)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var star:Control
	if sheet or kit:
		star = image(card,Rect2(496,125,30,38),Rect2(326,27,42,32) if kit else Rect2(341,29,26,32))
	else:
		star = label_at(card,341,29,26)
		star.text = "★"
	var level := label_at(card,101,31,51)
	level.add_theme_color_override("font_color",Color("ffee00"))
	var school := label_at(card,94,94,273)
	school.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if kit:
		kit.tail(school,28)
	image(card,Rect2(0,313,391,2),Rect2(0,125,367,2))
	return {"card":card,"face":face,"hp":hp,"caption":caption,"more":card,"star":star,
		"level":level,"title":label_at(card,152,31,184),"school":school}

# Màu trong bảng nhiệm vụ: trên giấy và trên nét mực đều dịu, vẫn đọc rõ (KiemTheMobile#431).
const NAME := Color("efdcaa")                                # tên nhiệm vụ
const KIND := Color("c9ba94")                                # loại nhiệm vụ, dòng nhỏ trên tên
const FAINT := Color("665f52")                               # chữ "Tiến độ"
const DONE := Color("3f6b48")                                # số tiến độ
const NOTE := 24                                             # cỡ dòng loại nhiệm vụ và dòng tiến độ
static var kinds := RegEx.create_from_string("^((?:Tiếp theo: *)?\\[[^\\]]+\\]) *")
static var names := RegEx.create_from_string("\\[color=([^\\]]+)\\]\\[lb\\]([^\\[\\]]+)\\]\\[/color\\]")

# Tên người, vật trong ngoặc vuông: bỏ ngoặc, chữ đậm, màu dịu lại.
func soften(bbcode:String) -> String:
	bbcode = names.sub(bbcode,"[color=$1][b]$2[/b][/color]",true)
	for tag in kit.tints.search_all(bbcode):
		bbcode = bbcode.replace(tag.get_string(),"[color=#%s]"%kit.calm(Color.from_string(tag.get_string(1),kit.INK)).to_html(false))
	return bbcode

# paper: chữ nằm thẳng trên giấy, nên dùng màu mực và hạ sáng các màu server gửi.
func rich(parent:Control,box:Rect2,text:String,color:Color,paper:=true) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.bbcode_enabled = true
	label.scroll_active = false
	label.text = Markup.colors(text)
	Markup.resize(label,24)
	label.add_theme_color_override("default_color",color)
	if kit:
		kit.write(label,kit.TEXT,28,kit.shade(color) if paper else color)
		label.add_theme_constant_override("line_separation",-7)
		if paper:
			label.text = kit.on_paper(label.text)
		else:
			label.add_theme_constant_override("outline_size",5)
			label.add_theme_color_override("font_outline_color",kit.EDGE)
	place(parent,label,box)
	label.fit_content = true
	return label

# Dấu hoàn thành chỉ đóng khi bảng nhiệm vụ đang mở.
func sealable() -> bool:
	return seal!=null and frame.is_visible_in_tree() and quests.button_pressed

func sealing() -> bool:
	return due>0

# Dấu còn phải đóng (KiemTheMobile#440). Có cửa sổ nằm trên thì chờ nó đóng hẳn, quá hạn thì bỏ. Trả xong nhiệm vụ nữa trong lúc
# dấu trước còn chờ hoặc còn hiện thì chỉ giữ một dấu, đóng lên nhiệm vụ trả sau cùng.
const PATIENCE := 20000                                       # mili giây chờ nhiều nhất
const REST := 300                                             # NPC nói tiếp thì hội thoại tắt rồi mở lại, đừng đóng dấu vào khe đó
const SEEN := 1000                                            # dấu đã hiện từng này thì bị che cũng không đóng lại
var due := 0                                                  # hạn chót, 0 là không có dấu nào
var pressed_at := 0                                           # lúc bắt đầu đóng, 0 là đang chờ
var clear_at := 0
var latest := []                                              # danh sách mới nhất tới trong lúc bảng đứng yên chờ dấu

func complete(id:int,now:int):
	var next := latest if sealing() else tracked
	due = 0
	if next.any(func(item): return item.id==id):             # bảng còn ghi nhiệm vụ trước: chuyển tới nhiệm vụ vừa trả rồi mới đóng dấu
		update_tasks(next)
	latest = tracked
	due = now+PATIENCE
	pressed_at = 0

func press_seal(bloom:Node,covered:bool,now:int):
	if covered:
		clear_at = now+REST
	if pressed_at:
		if not seal.visible:
			due = 0
		elif covered and now-pressed_at<SEEN:
			bloom.lift(seal,frame)
			pressed_at = 0
		return
	if seal.visible:                                         # dấu của nhiệm vụ trước còn trên giấy
		bloom.lift(seal,frame)
	if now>due:
		due = 0
	elif now>=clear_at and sealable():
		bloom.stamp(seal,frame)
		pressed_at = now

# Nhiệm vụ vừa xong còn nằm trên giấy tới khi dấu tan, không thì dấu đóng lên nhiệm vụ kế tiếp.
func update_tasks(data:Array):
	if sealing():
		latest = data
		return
	if is_same(tracked,data):
		return
	tracked = data
	var keep := {}
	for item in data:
		keep[item.db] = item
	for db in task_nodes.keys():
		var node:Dictionary = task_nodes[db]
		var next:Dictionary = keep.get(db,{})
		if next==node.item:
			continue
		if next and next.id==node.item.id and next.done and not node.item.done:
			fulfilled.emit()
		entries.remove_child(node.card)
		node.card.queue_free()
		task_nodes.erase(db)
	for i in data.size():
		var item:Dictionary = data[i]
		if not task_nodes.has(item.db):
			task_nodes[item.db] = {"item":item,"card":make_task(item)}
		entries.move_child(task_nodes[item.db].card,i)

const TITLE := 326                                            # bề ngang chữ của tên, chừa phần xơ của nét mực trong bảng
const CORE := Rect2(50,18,640,78)                             # lòng đặc của nét mực chung/dau_muc, theo điểm của hình
const TAIL := 60.0                                            # phần xơ bên phải dài nhất bấy nhiêu

# Mỗi dòng của tên nằm trên một nét. Trả về chỗ mà lòng nét phải phủ, theo hệ của thẻ.
static func lines(title:RichTextLabel) -> Array:
	return range(title.get_line_count()).map(func(i): return Rect2(title.position+Vector2(-4,title.get_line_offset(i)+7),
		Vector2(title.get_line_width(i)+8,title.get_line_height(i))))

# Cả hình co theo chiều cao dòng. Theo chiều ngang thì đầu bút, lòng và phần xơ co riêng, để lòng dài đúng bằng chữ.
# Các nét dài bằng dòng dài nhất, để dòng loại nhiệm vụ và tên thành một mảng mực.
func ink(stroke:Control,title:RichTextLabel,brush:Texture2D):
	var tall:float = brush.get_height()
	var rows := lines(title)
	var widest:float = rows.reduce(func(most,line): return maxf(most,line.size.x),0.0)
	for line in rows:
		line.size.x = widest
		var fit:float = line.size.y/CORE.size.y
		var top:float = line.position.y-CORE.position.y*fit
		var tail := minf(TAIL,tasks.size.x-line.end.x)
		for part in [[line.position.x-10,10,0,CORE.position.x],[line.position.x,line.size.x,CORE.position.x,CORE.size.x],
				[line.end.x,tail,CORE.end.x,brush.get_width()-CORE.end.x]]:
			stroke.draw_texture_rect_region(brush,Rect2(part[0],top,part[1],tall*fit),Rect2(part[2],0,part[3],tall))

func make_task(item:Dictionary) -> Button:
	var card := Button.new()
	card.flat = true
	if kit:
		kit.hush(card)
	entries.add_child(card)
	var name_text:String = item.title
	var kind := kinds.search(name_text) if kit else null
	if item.db==-1 and not kind:
		name_text = name_text.replace("Tiếp theo:","<color=#ed61ff>Tiếp theo:</color>")
	var stroke:Control
	if kit:                                                  # tên nhiệm vụ nằm trên một nét mực
		stroke = Control.new()
		stroke.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(stroke)
	var title := rich(card,Rect2(14,2,TITLE,40) if stroke else Rect2(14,0,340,40),name_text.trim_prefix(kind.get_string()) if kind else name_text,NAME if kit else Color("fff100"),false)
	if kit:
		title.text = "[b]%s[/b]"%title.text
	if kind:
		title.text = "[font_size=%d][color=#%s]%s[/color][/font_size]\n%s"%[NOTE,KIND.to_html(false),Markup.colors(kind.get_string(1)),title.text]
	var y := maxf(40,title.get_content_height())
	if stroke:
		stroke.draw.connect(ink.bind(stroke,title,kit.image("chung/dau_muc")))
		y += 7
	y += 3
	var body := rich(card,Rect2(20,y,347,31.37),item.detail,Color.WHITE)
	if kit:
		body.text = soften(body.text)
	y += maxf(31.37,body.get_content_height())
	var mark := Vector2(326,1)                               # dấu xong đứng cạnh tiến độ, không có tiến độ thì cạnh tên
	if item.progress:
		var progress := rich(card,Rect2(20,y,302 if item.done else 347,31.37),"<color=#fdc091>Tiến độ:</color> "+item.progress,Color("00b6ff"))
		if kit:
			progress.text = "[font_size=%d][color=#%s]Tiến độ:[/color] [color=#%s][b]%s[/b][/color][/font_size]"%[NOTE,FAINT.to_html(false),DONE.to_html(false),Markup.colors(item.progress)]
		progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mark.y = y
		y += maxf(31.37,progress.get_content_height())
	if item.done:
		if sheet or kit:
			image(card,Rect2(526,125,34,31),Rect2(mark,Vector2(40,36)))
		else:
			label_at(card,int(mark.x),int(mark.y),38).text = "✓"
	var height := maxf(120,y+10)
	image(card,Rect2(0,313,391,2),Rect2(7,height-5,353,2))
	card.custom_minimum_size = Vector2(367,height)
	if item.goal:
		card.pressed.connect(track.bind(item))
	return card

# Những mức có thể cắt ngang danh sách mà không cắt vào chữ: đầu thẻ, giữa hai dòng, sau dòng cuối, cuối thẻ.
# Tên nhiệm vụ nằm trên nét mực nên đi liền một khối.
func edges() -> Array:
	var result := []
	for card in entries.get_children().filter(func(node): return node!=tail):
		var top:float = card.position.y
		var fields:Array = card.get_children().filter(func(node): return node is RichTextLabel)
		result.append(top)
		for field in fields.slice(1):                        # khoảng cách dòng âm: phần đầu của dòng dưới lấn lên chân chữ của dòng trên
			var lap:float = field.get_theme_constant("line_separation")
			result.append_array(range(field.get_line_count()).map(func(i): return top+field.position.y+(field.get_line_offset(i)-lap if i else 0.0)))
		result.append_array([top+fields[-1].position.y+fields[-1].get_content_height()+5,top+card.size.y])
	return result

func fit():
	scroll_body.custom_minimum_size.y = entries.get_combined_minimum_size().y
	entries.size = Vector2(scroll_body.size.x,0)

func arrange():
	var all := edges()
	var over:float = all.back()-TASKS.size.y if all else 0.0
	var pad:float = all.filter(func(y): return y>=over).min()-over-entries.get_theme_constant("separation") if over>0 else 0.0
	tail.custom_minimum_size.y = maxf(pad,0)
	tail.visible = pad>0
	trim()

# Đứng yên thì khung chỉ mở từ mép dòng này tới mép dòng kia, không có dòng nào hiện nửa chữ (KiemTheMobile#374). Đang kéo thì mở hết.
func trim():
	var top := float(tasks.scroll_vertical)
	var all := edges()
	var seen := all.filter(func(y): return y>=top and y<=top+TASKS.size.y)
	var span := Vector2(seen.min()-top,seen.max()-top) if seen and not dragging else Vector2.ZERO
	if span.x==span.y:                                       # đang kéo, hoặc một dòng cao hơn cả khung
		span = Vector2(0,TASKS.size.y)
	pane.position.y = top+span.x
	pane.size = Vector2(scroll_body.size.x,span.y-span.x)
	entries.position.y = -pane.position.y
	below = all.size()>1 and all[-2]>top+span.y

func grab():
	if glide:
		glide.kill()
	dragging = true
	trim()

# Thả tay thì đưa mép dòng gần nhất lên sát đầu khung rồi mới thu khung lại.
func settle():
	var top := float(tasks.scroll_vertical)
	var near:float = edges().reduce(func(best,y): return y if absf(y-top)<absf(best-top) else best,0.0)
	glide = create_tween()
	glide.tween_property(tasks,"scroll_vertical",floori(near),0.12)
	glide.tween_callback(func():
		dragging = false
		trim())

func track(item:Dictionary):
	if tasks.visible and tracked.has(item) and not sealing():
		events.append({"op":"quest_detail","mini":true,"id":item.id,"db":item.db})

func pick(id:int):
	if rows.has(id) and not rows[id].more.disabled:
		detail = {"id":id,"member":rows[id].data}

func update_row(row:Dictionary,person:Dictionary,school:Dictionary,texture:Texture2D):
	row.face.texture = texture
	row.title.text = Spans.plain(person.name)
	row.level.text = str(person.level)
	row.school.text = school.get("Name","")
	row.school.add_theme_color_override("font_color",SCHOOL_COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	var unknown:bool = person.hp==-1 and person.max_hp==-1
	row.caption.text = "Không rõ" if unknown else "%d/%d"%[person.hp,person.max_hp]
	row.hp.value = 1.0 if unknown else (float(person.hp)/person.max_hp if person.max_hp>0 else 0.0)

func clear():
	detail = {}
	for card in roster.get_children():
		roster.remove_child(card)
		card.queue_free()
	rows.clear()
	group = -1
	leader = -1

func portrait(id:int,picture:int,portraits:Dictionary,textures:Dictionary):
	if rows.has(id):
		var row:Dictionary = rows[id]
		row.avatar.bind(id,picture,portraits)
		row.face.texture = row.avatar.texture(textures)

func apply(data:Dictionary,me:int,schools:Dictionary,portraits:Dictionary,textures:Dictionary):
	if data.id!=group:
		clear()
	group = data.id
	if group==-1:
		return
	var sort_leader:bool = leader!=-1 and leader!=data.leader
	leader = data.leader
	for id in rows.keys():
		if data.members.has(id):
			continue
		var card:Control = rows[id].card
		roster.remove_child(card)
		card.queue_free()
		rows.erase(id)
		sort_leader = true
	for id in data.members:
		var person:Dictionary = data.members[id]
		if not rows.has(id):
			rows[id] = make_row(id)
			rows[id].avatar = preload("role_avatar.gd").new()
		var row:Dictionary = rows[id]
		# Repeated snapshots contain the old team portrait until the next
		# team attribute packet. Do not undo a live 50055 in between.
		if not row.has("team_picture") or row.team_picture!=person.portrait:
			row.team_picture = person.portrait
			row.avatar.bind(id,person.portrait,portraits)
		row.data = person
		row.more.disabled = id==me
		row.star.visible = id==leader
		update_row(row,person,schools.get(str(person.faction),{}),row.avatar.texture(textures))
	if sort_leader and rows.has(leader):
		roster.move_child(rows[leader].card,0)
