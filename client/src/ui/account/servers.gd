extends "contract/servers.gd"

const Art = preload("controls.gd")
const Ink = preload("ink.gd")
const STATUS := {"Tốt":Color("00ff00"),"Bận":Color("ffa333"),"Đầy":Color("ff2e2e")}
const INK_STATUS := {"Tốt":Color("1f5c2a"),"Bận":Color("7a4300"),"Đầy":Color("96201a")}   # trên nền giấy
const ICON := {"Tốt":818,"Bận":851,"Đầy":884}
const SHADE := Color("121a22fa")
const LIST_PAPER := Rect2(-480,-400,1290,770)
const RECENT_PAPER := Rect2(-500,-30,1000,440)
var sheet:Texture2D
var plane := Control.new()
var background := TextureRect.new()
var paper:Panel                                              # chỉ có khi mặc bộ Thủy Mặc
var heading:Label                                           # biển tên trên mép giấy
var group := ScrollContainer.new()
var tabs := VBoxContainer.new()
var list := Control.new()
var back := Button.new()
var events := []
var groups := []
var previous := {}
var selected := -1

func _ready():
	hide()
	add_child(plane)
	for item in [background,group,list]:
		plane.add_child(item)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.size = Vector2(1720,893)
	background.position = -background.size/2
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.position = Vector2(-781,-318.65)
	group.size = Vector2(309,667.1)
	group.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	group.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	group.scroll_deadzone = 8
	tabs.add_theme_constant_override("separation",10)
	group.add_child(tabs)
	add_child(back)
	back.pressed.connect(cancel)
	layout(get_viewport_rect().size)

func _draw():
	if not paper:
		draw_rect(Rect2(Vector2.ZERO,size),SHADE)

func decorate(texture:Texture2D) -> void:
	sheet = texture
	if theme and not paper:
		dress()

func dress():
	paper = Panel.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel",Ink.box(theme,"khung_hop_thoai"))
	plane.add_child(paper)
	plane.move_child(paper,0)
	heading = plaque(paper,"Chọn máy chủ",Rect2((LIST_PAPER.size.x-480)/2,-46,480,92),44)
	back.icon = Ink.image(theme,"nut_quay_lai")
	back.expand_icon = true
	back.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in Ink.STATES:
		back.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	queue_redraw()

func plaque(parent:Control,value:String,rect:Rect2,points:int) -> Label:
	var label := caption(parent,value,rect,points,Ink.cream(theme))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",theme.get_font("font","Button"))
	label.add_theme_stylebox_override("normal",Ink.box(theme,"bien_tieu_de"))
	label.add_theme_color_override("font_outline_color",Ink.ink(theme))
	label.add_theme_constant_override("outline_size",8)
	return label

# Trải giấy đúng chỗ của danh sách hoặc của máy chủ vừa chơi.
func spread(area:Rect2):
	if paper:
		paper.position = area.position
		paper.size = area.size
		heading.visible = area==LIST_PAPER

func layout(view:Vector2) -> void:
	size = view
	Art.layout(plane,view)
	back.position = Vector2.ONE*plane.scale
	back.size = Vector2(168,168)*plane.scale
	back.add_theme_font_size_override("font_size",maxi(12,roundi(28*plane.scale.x)))

func cancel():
	events.append({"op":"back_login"})

func open(data:Dictionary) -> void:
	groups = data.servers
	events.clear()
	previous = {}
	selected = -1
	reset(tabs)
	group.scroll_vertical = 0
	var exclusive := ButtonGroup.new()
	for i in groups.size():
		var tab := Button.new()
		tab.text = groups[i].title
		tab.toggle_mode = true
		tab.button_group = exclusive
		tab.custom_minimum_size = Vector2(309,90)
		tab.clip_text = true
		tab.add_theme_font_size_override("font_size",33 if paper else 30)
		Art.outline(tab)
		tab.pressed.connect(show_group.bind(i))
		tabs.add_child(tab)
		highlight(tab,false)
	if not paper:
		background.texture = Art.region(sheet,Rect2(0,364,908,452))
		Art.skin(back,sheet,Rect2(542,170,274,102))
		back.text = "" if background.texture else "Đổi tài khoản"
	show()
	# Mũi của thẻ đang chọn chồm lên giấy. Chỉ cắt khi nhiều thẻ tới mức phải cuộn.
	group.clip_contents = not paper or groups.size()*100-10>group.size.y
	if groups.is_empty():
		reset(list)
		group.hide()
		background.hide()
		if paper:
			paper.hide()
		return
	if paper:
		paper.show()
	if data.recent>=0:
		for i in range(1,groups.size()):
			for row in groups[i].rows:
				if row.id==data.recent:
					previous = row
					show_recent()
					return
	show_group(0)

func status_color(value:String) -> Color:
	return INK_STATUS.get(value,Color("4a4a4a")) if paper else STATUS.get(value,Color("adadad"))

func reset(host:Control):
	for item in host.get_children():
		host.remove_child(item)
		item.queue_free()

func highlight(tab:Button,active:bool):
	tab.set_pressed_no_signal(active)
	if paper:
		return Ink.tab(tab,theme,active)
	Art.skin(tab,sheet,Rect2(619 if active else 317,80,300,82))
	var tint := Color(1,0.99149597,0) if active else Color(0.81357545,0.8301887,0.69312924)
	for key in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
		tab.add_theme_color_override(key,tint)

func caption(parent:Control,value:String,rect:Rect2,points:int,tint:Color=Color.WHITE) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",points)
	parent.add_child(label)
	return label

func show_recent():
	reset(list)
	group.hide()
	background.hide()
	spread(RECENT_PAPER)
	var area := Rect2(-234.5,40.5,469,51)
	if paper:
		plaque(list,previous.name,area,32)
	else:
		var title := caption(list,previous.name,area,30)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Art.outline(title)
		var box := StyleBoxTexture.new()
		box.texture = Art.region(sheet,Rect2(284,284,510,70))
		if box.texture:
			title.add_theme_stylebox_override("normal",box)
	var status := HBoxContainer.new()
	status.position = Vector2(-350,111)
	status.size = Vector2(700,52)
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_constant_override("separation",0)
	list.add_child(status)
	var points := 36 if paper else 30
	caption(status,"Trạng thái: ",Rect2(),points,Ink.ink(theme) if paper else Color.WHITE).clip_text = false
	caption(status,previous.status,Rect2(),points,status_color(previous.status)).clip_text = false
	var play := Button.new()
	play.position = Vector2(-224,236)
	play.size = Vector2(448,128)
	play.text = "" if background.texture and not paper else "Chơi ngay"
	play.add_theme_font_size_override("font_size",48)
	if paper:
		Ink.button(play,theme,"nut_chinh",Ink.cream(theme))
	else:
		Art.skin(play,sheet,Rect2(0,284,282,78))
	play.pressed.connect(choose.bind(previous.id))
	list.add_child(play)
	var change := Button.new()
	change.text = "Chọn máy chủ"
	change.position = Vector2(255.5,49)
	change.size = Vector2(191,40)
	change.add_theme_font_size_override("font_size",23)
	if paper:
		Ink.button(change,theme,"nut_phu",Ink.ink(theme))
	change.pressed.connect(show_group.bind(0))
	list.add_child(change)
	if OS.is_debug_build():
		print("SERVER_VIEW recent")

func show_group(index:int):
	if index<0 or index>=groups.size() or selected==index:
		return
	reset(list)
	group.show()
	background.show()
	spread(LIST_PAPER)
	selected = index
	for i in tabs.get_child_count():
		highlight(tabs.get_child(i),i==index)
	var bold := theme.get_font("bold_font","RichTextLabel") if paper else FontVariation.new()
	if not paper:
		bold.base_font = get_theme_default_font()
		bold.variation_embolden = 0.6
	var points := 28 if paper else 24
	var inset := 62 if paper else 0                             # chừa khóm trúc ở đầu tờ giấy
	var rows:Array = groups[index].rows
	for i in mini(rows.size(),10):
		var row:Dictionary = rows[i]
		var button := Button.new()
		button.size = Vector2(560,110)
		button.position = Vector2(-390.35 if i%2==0 else 201.75,-318.7+125*floori(i/2.0))
		button.pressed.connect(choose.bind(row.id))
		if paper:
			Ink.button(button,theme,"dong_ds",Ink.ink(theme))
		else:
			Art.skin(button,sheet,Rect2(0,170,540,112))
		list.add_child(button)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(40+inset,20.26)
		icon.size = Vector2(27,27)
		icon.texture = Art.region(sheet,Rect2(ICON.get(row.status,917),170,31,31))
		icon.tooltip_text = row.status
		button.tooltip_text = row.status
		button.add_child(icon)
		var title:String = row.name if icon.texture else "%s    %s"%[row.name,row.status]
		var color := status_color(row.status)
		if icon.texture:
			color = Ink.ink(theme) if paper else Color(0.9758545,1,0.6745283)
		var label := caption(button,title,Rect2(87+inset,11.665,432.78-inset,44),points,color)
		label.add_theme_font_override("font",bold)
		caption(button,row.message,Rect2(40+inset,55.26,483.5-inset,40),points,Ink.ink(theme) if paper else Color.WHITE)
	if OS.is_debug_build():
		print("SERVER_VIEW group=",index," count=",list.get_child_count())

func choose(id:int):
	events.append({"op":"server","id":id})

func drain() -> Array:
	var result := events
	events = []
	return result
