extends Panel

const SCHOOL_COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
var rows := {}
var roster := VBoxContainer.new()
var leader := -1
var group := -1
var manage := Button.new()
var tab := Button.new()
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
	tab.text = "Đồng đội"
	tab.size = Vector2(180,42)
	tab.toggle_mode = true
	tab.hide()
	manage.text = "Quản lý đội"
	manage.size = Vector2(180,42)
	manage.hide()

func layout(margin:float,available:bool) -> bool:
	position = Vector2(26+margin,174)
	tab.position = position+Vector2(0,221)
	manage.position = tab.position+Vector2(194,0)
	tab.visible = available and group>0
	visible = tab.visible and tab.button_pressed
	tab.text = "Nhiệm vụ" if visible else "Đồng đội"
	manage.visible = visible
	return visible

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
	tab.button_pressed = false
	tab.hide()
	manage.hide()
	hide()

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
