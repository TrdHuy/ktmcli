extends Panel

const SCHOOL_COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
var rows := {}
var roster := VBoxContainer.new()
var leader := -1
var group := -1
var manage := Button.new()
var tab := Button.new()
var quests := Button.new()
var collapse := Button.new()
var expand := Button.new()
const HIDDEN_X := -522.0
const SLIDE_TIME := 0.2
var shift := 0.0
var folded := false
var elapsed := SLIDE_TIME
signal teammate_details(id:int,member:Dictionary)

func _ready():
	hide()
	size = Vector2(374,218)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(4,4)
	scroll.size = size-Vector2(8,8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.add_child(roster)
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tabs := ButtonGroup.new()
	for b in [quests,tab]:
		b.toggle_mode = true
		b.button_group = tabs
	quests.button_pressed = true
	quests.text = "Nhiệm vụ"
	tab.text = "Đồng đội"
	manage.text = "Quản lý đội"
	collapse.text = "‹"
	expand.text = "›"
	for b in [quests,tab,manage,collapse,expand]:
		b.size = Vector2(50 if b==collapse or b==expand else 118,42)
		b.hide()
	collapse.pressed.connect(slide.bind(true))
	expand.pressed.connect(slide.bind(false))
	set_process(false)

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

func layout(margin:float,available:bool) -> bool:
	if not available and elapsed<SLIDE_TIME:
		# Hiding the whole frame interrupts the slide. Keep its target reachable.
		_process(SLIDE_TIME)
	var moving := elapsed<SLIDE_TIME
	var show_frame := available and (not folded or moving)
	position = Vector2(26+margin+shift,174)
	quests.position = position+Vector2(0,221)
	tab.position = quests.position+Vector2(122,0)
	manage.position = quests.position+Vector2(244,0)
	collapse.position = quests.position+Vector2(370,0)
	expand.position = Vector2(650+margin+shift-expand.size.x/2,quests.position.y)
	tab.visible = show_frame
	quests.visible = show_frame
	visible = show_frame and tab.button_pressed
	manage.visible = visible
	collapse.visible = show_frame and not moving
	expand.visible = available and folded and not moving
	return visible or (available and folded and not moving)

func reset():
	clear()
	set_process(false)
	shift = 0.0
	folded = false
	elapsed = SLIDE_TIME
	quests.button_pressed = true
	layout(0,false)

func label_at(parent:Control,x:int,y:int,width:int) -> Label:
	var field := Label.new()
	field.position = Vector2(x,y)
	field.size = Vector2(width,22)
	field.add_theme_font_size_override("font_size",15)
	field.clip_text = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(field)
	return field

func make_row(id:int) -> Dictionary:
	var card := Control.new()
	card.custom_minimum_size = Vector2(340,62)
	roster.add_child(card)
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.position = Vector2(2,5)
	face.size = Vector2(52,52)
	card.add_child(face)
	var hp := ProgressBar.new()
	hp.position = Vector2(60,30)
	hp.size = Vector2(226,25)
	hp.max_value = 1
	hp.step = 0
	hp.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("a63236")
	hp.add_theme_stylebox_override("fill",fill)
	card.add_child(hp)
	var more := Button.new()
	more.text = "…"
	more.position = Vector2(292,6)
	more.size = Vector2(46,50)
	more.pressed.connect(pick.bind(id))
	card.add_child(more)
	var caption := label_at(card,60,31,226)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var star := label_at(card,0,0,24)
	star.text = "★"
	star.add_theme_color_override("font_color",Color("ffdd66"))
	star.tooltip_text = "Đội trưởng"
	return {"card":card,"face":face,"hp":hp,"caption":caption,"more":more,"star":star,
		"level":label_at(card,60,3,36),"title":label_at(card,98,3,105),"school":label_at(card,205,3,84)}

func pick(id:int):
	if rows.has(id) and not rows[id].more.disabled:
		teammate_details.emit(id,rows[id].data)

func update_row(row:Dictionary,person:Dictionary,school:Dictionary,texture:Texture2D):
	row.face.texture = texture
	row.title.text = person.name
	row.level.text = str(person.level)
	row.school.text = school.get("Name","")
	row.school.add_theme_color_override("font_color",SCHOOL_COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	var unknown:bool = person.hp==-1 and person.max_hp==-1
	row.caption.text = "Không rõ" if unknown else "%d/%d"%[person.hp,person.max_hp]
	row.hp.value = 1.0 if unknown else (float(person.hp)/person.max_hp if person.max_hp>0 else 0.0)

func clear():
	for card in roster.get_children():
		roster.remove_child(card)
		card.queue_free()
	rows.clear()
	group = -1
	leader = -1

func apply(data:Dictionary,me:int,schools:Dictionary,portraits:Dictionary,textures:Dictionary):
	if data.id!=group:
		clear()
	group = data.id
	if group<=0:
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
		var row:Dictionary = rows[id]
		row.data = person
		row.more.disabled = id==me
		row.star.visible = id==leader
		var portrait:Dictionary = portraits.get(str(person.portrait),{})
		update_row(row,person,schools.get(str(person.faction),{}),textures.get(portrait.get("SpriteName","")))
	if sort_leader and rows.has(leader):
		roster.move_child(rows[leader].card,0)
