extends ColorRect

const Art = preload("res://ui/account/login/controls.gd")
const STATUS := {"Tốt":Color("00ff00"),"Bận":Color("ffa333"),"Đầy":Color("ff2e2e")}
const ICON := {"Tốt":818,"Bận":851,"Đầy":884}
var sheet:Texture2D
var plane := Control.new()
var background := TextureRect.new()
var group := ScrollContainer.new()
var tabs := VBoxContainer.new()
var list := Control.new()
var back := Button.new()
var events := []
var groups := []
var previous := {}
var selected := -1
var last_error := ""

func _ready():
	color = Color("121a22fa")
	hide()
	add_child(plane)
	for item in [background,group,list]:
		plane.add_child(item)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.position = Vector2(-960,-540)
	background.size = Vector2(1920,1080)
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

func layout(view:Vector2):
	size = view
	Art.layout(plane,view)
	back.position = Vector2.ONE*plane.scale
	back.size = Vector2(168,168)*plane.scale
	back.add_theme_font_size_override("font_size",maxi(12,roundi(28*plane.scale.x)))

func cancel():
	events.append({"op":"back_login"})

func open(data:Dictionary):
	groups = data.servers
	events.clear()
	last_error = ""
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
		tab.add_theme_font_size_override("font_size",30)
		tab.pressed.connect(show_group.bind(i))
		tabs.add_child(tab)
		highlight(tab,false)
	background.texture = Art.region(sheet,Rect2(0,364,908,452))
	Art.skin(back,sheet,Rect2(542,170,274,102))
	back.text = "" if background.texture else "Đổi tài khoản"
	show()
	if groups.is_empty():
		reset(list)
		group.hide()
		background.hide()
		return
	if data.recent>=0:
		for i in range(1,groups.size()):
			for row in groups[i].rows:
				if row.id==data.recent:
					previous = row
					show_recent()
					return
	show_group(0)

func reset(host:Control):
	for item in host.get_children():
		host.remove_child(item)
		item.queue_free()

func highlight(tab:Button,active:bool):
	tab.set_pressed_no_signal(active)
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
	var title := caption(list,previous.name,Rect2(-310,16,620,100),40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := StyleBoxTexture.new()
	box.texture = Art.region(sheet,Rect2(284,284,510,70))
	if box.texture:
		title.add_theme_stylebox_override("normal",box)
	var status := caption(list,"Trạng thái: "+previous.status,Rect2(-350,111,700,52),36,STATUS.get(previous.status,Color("adadad")))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play := Button.new()
	play.position = Vector2(-224,236)
	play.size = Vector2(448,128)
	play.text = "" if background.texture else "Chơi ngay"
	play.add_theme_font_size_override("font_size",48)
	Art.skin(play,sheet,Rect2(0,284,282,78))
	play.pressed.connect(choose.bind(previous.id))
	list.add_child(play)
	var change := Button.new()
	change.text = "Chọn máy chủ"
	change.position = Vector2(255.5,49)
	change.size = Vector2(191,34)
	change.add_theme_font_size_override("font_size",23)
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
	selected = index
	for i in tabs.get_child_count():
		highlight(tabs.get_child(i),i==index)
	var rows:Array = groups[index].rows
	for i in mini(rows.size(),10):
		var row:Dictionary = rows[i]
		var button := Button.new()
		button.size = Vector2(560,110)
		button.position = Vector2(-390.35 if i%2==0 else 201.75,-318.7+125*floori(i/2.0))
		button.pressed.connect(choose.bind(row.id))
		Art.skin(button,sheet,Rect2(0,170,540,112))
		list.add_child(button)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(40,20)
		icon.size = Vector2(27,27)
		icon.texture = Art.region(sheet,Rect2(ICON.get(row.status,917),170,31,31))
		icon.tooltip_text = row.status
		button.tooltip_text = row.status
		button.add_child(icon)
		var tint:Color = STATUS.get(row.status,Color("adadad"))
		var title:String = row.name if icon.texture else "%s    %s"%[row.name,row.status]
		caption(button,title,Rect2(76,12,450,44),32,Color.WHITE if icon.texture else tint)
		caption(button,row.message,Rect2(40,57,484,40),26)
	if OS.is_debug_build():
		print("SERVER_VIEW group=",index," count=",list.get_child_count())

func choose(id:int):
	last_error = ""
	events.append({"op":"server","id":id})

func drain() -> Array:
	var result := events
	events = []
	return result
