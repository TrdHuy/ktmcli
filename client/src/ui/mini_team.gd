extends Control

const Spans = preload("name_spans.gd")
const Markup = preload("markup.gd")
const SCHOOL_COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
const HIDDEN_X := -522.0
const SLIDE_TIME := 0.2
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
var folded := false
var elapsed := SLIDE_TIME
var detail := {}
var frame := Panel.new()
var allies := ScrollContainer.new()
var tasks := ScrollContainer.new()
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
	place(self,frame,Rect2(0,-148.5,494.97,297))
	place(frame,tasks,Rect2(30,14.5,368,242.45))
	place(frame,allies,Rect2(30,16.5,369,204.77))
	for scroll in [tasks,allies]:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.scroll_deadzone = 6
	tasks.add_child(entries)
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
	place(frame,quests,Rect2(428,34.6,66,119))
	place(frame,tab,Rect2(428,153.6,66,119))
	place(frame,manage,Rect2(137,231,155.34,38.83))
	place(self,collapse,Rect2(430.8,-175,60,60))
	place(self,expand,Rect2(620,-175,60,60))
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
const ART := ["hud/khung_chan_dung","hud/vuong_mien","chung/dau_check","chung/duong_ke","hud/bang_muc","hud/the_muc","hud/the_muc_chon","hud/nut_thu_gon",
	"hud/thanh_khung","hud/ruot_mau","chung/nut_chinh","chung/nut_khoa"]
var kit = null

func dress(next):
	kit = next
	frame.self_modulate.a = 0.82
	var ink:StyleBox = kit.box("hud/bang_muc",0.8)
	ink.glow = [10,36,0,12]                                  # mép cọ lởm chởm phải nằm ngoài dòng chữ đầu
	frame.add_theme_stylebox_override("panel",ink)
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

func layout(margin:float,available:bool,view:Vector2) -> bool:
	if not available and elapsed<SLIDE_TIME:
		_process(SLIDE_TIME)
	var moving := elapsed<SLIDE_TIME
	var shown := available and (not folded or moving)
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	scale = Vector2.ONE*ratio
	position = Vector2(margin+shift*ratio,view.y/2-120*ratio)
	visible = available
	frame.visible = shown
	tab.visible = shown
	quests.visible = shown
	tasks.visible = shown and quests.button_pressed
	allies.visible = shown and tab.button_pressed
	manage.visible = allies.visible
	collapse.visible = shown and not moving
	expand.visible = available and folded and not moving
	return allies.visible or expand.visible

func reset():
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

func rich(parent:Control,box:Rect2,text:String,color:Color) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.bbcode_enabled = true
	label.scroll_active = false
	label.text = Markup.colors(text)
	label.add_theme_font_size_override("normal_font_size",24)
	label.add_theme_color_override("default_color",color)
	if kit:
		kit.write(label,kit.TEXT,28,color)
		label.add_theme_constant_override("line_separation",-7)
		label.add_theme_constant_override("outline_size",5)
		label.add_theme_color_override("font_outline_color",kit.EDGE)
	place(parent,label,box)
	label.fit_content = true
	return label

func update_tasks(data:Array):
	if is_same(tracked,data):
		return
	tracked = data
	var keep := {}
	for item in data:
		keep[item.db] = item
	for db in task_nodes.keys():
		var node:Dictionary = task_nodes[db]
		if keep.get(db)==node.item:
			continue
		entries.remove_child(node.card)
		node.card.queue_free()
		task_nodes.erase(db)
	for i in data.size():
		var item:Dictionary = data[i]
		if not task_nodes.has(item.db):
			task_nodes[item.db] = {"item":item,"card":make_task(item)}
		entries.move_child(task_nodes[item.db].card,i)

func make_task(item:Dictionary) -> Button:
	var card := Button.new()
	card.flat = true
	if kit:
		kit.hush(card)
	entries.add_child(card)
	var name_text:String = item.title
	if item.db==-1:
		name_text = name_text.replace("Tiếp theo:","<color=#ed61ff>Tiếp theo:</color>")
	var title := rich(card,Rect2(0,0,317,62.74),name_text,Color("fff100"))
	if item.done:
		if sheet or kit:
			image(card,Rect2(526,125,34,31),Rect2(318,0,33,30))
		else:
			label_at(card,318,0,38).text = "✓"
	var y := maxf(62.74,title.get_content_height())
	var body := rich(card,Rect2(20,y,347,31.37),item.detail,Color.WHITE)
	y += maxf(31.37,body.get_content_height())
	if item.progress:
		var progress := rich(card,Rect2(20,y,347,31.37),"<color=#fdc091>Tiến độ:</color> "+item.progress,Color("00b6ff"))
		progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		y += maxf(31.37,progress.get_content_height())
	var height := maxf(135.48,y+10)
	image(card,Rect2(0,313,391,2),Rect2(7,height-5,353,2))
	card.custom_minimum_size = Vector2(367,height)
	if item.goal:
		card.pressed.connect(track.bind(item))
	return card

func track(item:Dictionary):
	if tasks.visible and tracked.has(item):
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
