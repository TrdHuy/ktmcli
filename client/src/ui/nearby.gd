extends Control

const Spans = preload("name_spans.gd")
const Hole = preload("camera_hole.gd")
var events := []
var launch := Button.new()
var panel := Panel.new()
var rows := VBoxContainer.new()
var enemies := Control.new()
var target = preload("other_face.gd").new()
var elapsed := 1.0
var age := 0.2

const COLORS = preload("contact_row.gd").COLORS
const NAME_COLORS := {"danger":Color("ff52df"),"enemy":Color("ff5200")}
const ANCHORS := [Vector2(548,388),Vector2(403,575.19),Vector2(594,622),Vector2(733,477.81)]
var enemy_elapsed := 1.0
var scroll := ScrollContainer.new()
var cells := []

# Hình của bộ Thủy Mặc danh sách này cần, xem kit.gd. Vệt mực là nền tối nên chữ giữ màu cũ.
const ART := ["hud/bang_muc"]
var kit = null

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ink:StyleBox = kit.box("hud/bang_muc",0.7)
	ink.spread = [10,26,34,26]
	panel.add_theme_stylebox_override("panel",ink)
	for node in panel.get_children().filter(func(child): return child is Label):
		kit.write(node,kit.TITLE,30,node.get_theme_color("font_color"))
	for cell in cells:
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			cell.row.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		write(cell)

func write(cell:Dictionary):
	for node in [cell.title,cell.school,cell.level]:
		kit.write(node,kit.TEXT,kit.Fit.points(kit.font(kit.TEXT),node.text,node.size-Vector2(16,0),31,14,false),node.get_theme_color("font_color"))

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.text = "Lân cận"
	launch.position = Vector2(800,230)
	launch.size = Vector2(126,45)
	launch.pressed.connect(func():
		elapsed = 1.0
		panel.visible = not panel.visible)
	add_child(enemies)
	enemies.mouse_filter = MOUSE_FILTER_IGNORE
	for i in ANCHORS.size():
		var face := make_button(enemies,true)
		face.size = Vector2(90,90)
		face.expand_icon = true
		face.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var caption := label(face,-135,-49,360,50,Color.WHITE)
		caption.add_theme_font_size_override("font_size",30)
		caption.add_theme_constant_override("outline_size",4)
	add_child(target)
	target.avatar.pressed.connect(browse)
	add_child(panel)
	panel.size = Vector2(441,328.7757)
	panel.hide()
	for header in [["Người chơi",0,201],["Phái",201,149],["Cấp",350,91]]:
		label(panel,header[1],0,header[2],62,Color("ffe700")).text = header[0]
	panel.add_child(scroll)
	scroll.position = Vector2(0,69.39)
	scroll.size = Vector2(441,254.39)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(rows)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",0)
	for i in 10:
		var row := make_button(rows,false)
		row.flat = true
		row.custom_minimum_size = Vector2(441,50)
		cells.append({"row":row,"title":label(row,0,0,201,50,Color.WHITE),
			"school":label(row,201,0,149,50,Color.WHITE),"level":label(row,350,0,91,50,Color("ff9c00"))})

func make_button(container:Control,enemy:bool) -> Button:
	var button := Button.new()
	container.add_child(button)
	button.hide()
	button.button_down.connect(func(): button.set_meta("down",button.get_meta("role",0)))
	button.pressed.connect(select.bind(button,enemy))
	return button

func label(container:Control,x:int,y:int,width:int,height:int,tint:Color) -> Label:
	var field := Label.new()
	container.add_child(field)
	field.position = Vector2(x,y)
	field.size = Vector2(width,height)
	field.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.mouse_filter = MOUSE_FILTER_IGNORE
	field.clip_text = true
	field.add_theme_font_size_override("font_size",26)
	field.add_theme_color_override("font_color",tint)
	return field

func layout(view:Vector2,margin:=0.0,holes:=[]):
	target.layout(view,margin)
	var factor := minf(view.x/2230.0,view.y/1080.0)
	panel.scale = Vector2.ONE*factor
	panel.position = Vector2(0,view.y/2-(132.11215+panel.size.y/2)*factor)
	panel.position.x = Hole.from_left(Rect2(panel.position,panel.size*factor),holes)
	enemies.position = view
	enemies.scale = panel.scale
	for i in ANCHORS.size():
		enemies.get_child(i).position = -ANCHORS[i]-Vector2(45,22.90715)

func select(button:Button,enemy:bool):
	var id:int = button.get_meta("role",0)
	var down:int = button.get_meta("down",id)
	if button.has_meta("down"):
		button.remove_meta("down")
	if not button.visible or down<=0:
		return
	# Slots are sorted again on every scan. A press belongs to the role,
	# even when that role has moved to another portrait before release.
	if down!=id:
		if not enemy:
			return
		for portrait_button in enemies.get_children():
			if portrait_button.visible and portrait_button.get_meta("role",0)==down:
				events.append({"op":"select_peer","role":down,"enemy":true})
				return
		return
	events.append({"op":"select_peer","role":down,"enemy":enemy})

func display(data:Dictionary,portraits:Dictionary={},textures:Dictionary={}):
	if data.has("near"):
		var occupied := {}
		for entry in data.near:
			occupied[entry.slot] = true
			var cell:Dictionary = cells[entry.slot]
			cell.row.set_meta("role",entry.id)
			cell.title.text = Spans.plain(entry.name)
			cell.title.add_theme_color_override("font_color",NAME_COLORS.get(entry.kind,Color.WHITE))
			cell.school.text = entry.school
			cell.school.add_theme_color_override("font_color",COLORS.get(entry.element,Color.WHITE))
			cell.level.text = str(entry.level)
			if kit:
				write(cell)
		for i in cells.size():
			cells[i].row.visible = occupied.has(i)
	if data.has("enemies"):
		for i in enemies.get_child_count():
			var button:Button = enemies.get_child(i)
			button.visible = i<data.enemies.size()
			if button.visible:
				var entry:Dictionary = data.enemies[i]
				button.get_child(0).text = Spans.plain(entry.name)
				button.set_meta("role",entry.id)
				button.icon = textures.get(portraits.get(str(entry.picture),{}).get("SpriteName",""))
			else:
				button.icon = null
				button.set_meta("role",0)

func portrait(id:int,info:Dictionary,textures:Dictionary):
	var image = textures.get(info.get("SpriteName",""))
	if image:
		if id==target.role and not target.bot:
			target.icon.texture = image
		for button in enemies.get_children():
			if button.visible and button.get_meta("role",0)==id:
				button.icon = image

func browse():
	var role:int = target.clicked()
	if role>0:
		events.append({"op":"people","action":"browse","role":role})

func reset():
	panel.hide()
	target.clear()
	display({"near":[],"enemies":[]})
	scroll.scroll_vertical = 0
	elapsed = 1.0
	enemy_elapsed = 1.0
	age = 0.2
