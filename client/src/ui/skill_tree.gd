extends Control

var launch := Button.new()
var panel := Panel.new()
var board := TextureRect.new()
var tabs := HBoxContainer.new()
var list := ScrollContainer.new()
var grid := GridContainer.new()
var points:Label
var apply := Button.new()
var keys := Button.new()
var close := Button.new()
var prompt := preload("decision_popup.gd").new()
var cells := []
const Fit = preload("fit_text.gd")
var events := []
var sheet:Texture2D
var skill_sheet:Texture2D
var icons := {}
var last_scroll := 1.0
var selected := -1
# Chế độ khán giả: xem cấp kỹ năng, không cộng điểm hay đặt phím tắt.
var locked := false

func place(container:Control,node:Control,x:int,y:int,w:int,h:int):
	container.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)

func label(container:Control,x:int,y:int,width:int,height:int,font_size:int,color:String) -> Label:
	var text := Label.new()
	text.add_theme_font_size_override("font_size",font_size)
	text.add_theme_color_override("font_color",Color(color))
	text.clip_text = true
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(container,text,x,y,width,height)
	return text

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	place(self,launch,540,230,126,45)
	launch.text = "Kỹ năng"
	launch.pressed.connect(emit.bind("open"))
	add_child(panel)
	panel.hide()
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(panel,board,0,0,1588,999)
	board.scale = Vector2.ONE*2/3
	panel.size = board.size*board.scale
	add_child(prompt)
	prompt.dialog.accept.pressed.connect(confirm)
	place(board,tabs,72,107,1448,70)
	tabs.add_theme_constant_override("separation",10)
	label(board,53,902,216,40,29,"d6d3a4").text = "Điểm kỹ năng:"
	points = label(board,274,902,120,40,30,"ffe700")
	place(board,list,72,223,1448,612)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	list.add_child(grid)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",25)
	grid.add_theme_constant_override("v_separation",25)
	place(board,close,1506,17,64,64)
	place(board,keys,960,887,330,70)
	place(board,apply,1315,887,230,70)
	close.pressed.connect(emit.bind("close"))
	keys.pressed.connect(emit.bind("keys"))
	apply.pressed.connect(emit.bind("save"))
	panel.visibility_changed.connect(reset_if_hidden)

func read_only():
	locked = true
	apply.hide()
	keys.hide()

func reset_if_hidden():
	if not panel.visible:
		last_scroll = 1.0
		selected = -1
		prompt.close()

func emit(action:String,value:=-1):
	if action=="save":
		var bar := list.get_v_scroll_bar()
		last_scroll = 1.0-list.scroll_vertical/maxf(1,bar.max_value-bar.page)
	events.append({"op":"tree","action":action,"index":value})

func confirm():
	var decision := prompt.confirmed()
	if decision and panel.visible:
		events.append(decision)

func ask(intent:Dictionary,original:int,branch:=""):
	mark(original)
	if intent.action=="save":
		var prefix := "Xác nhận chọn nhánh phái "
		prompt.confirm("Thông báo",prefix+branch+"?",intent,[[branch,"ffff00",prefix.length()]])
		return
	var changing:bool = intent.action=="tab"
	var action := "chuyển Tab" if changing else "thoát"
	var warning := "Điểm cộng vào kỹ năng vẫn chưa được lưu, nếu xác nhận %s bạn sẽ mất toàn bộ số điểm đã phân phối. Xác nhận %s?"%[action,"chuyển" if changing else "thoát"]
	var parts := [["chưa được lưu","ffff00"],[action,"ffff00"],["mất toàn bộ","00ff00"],["đã phân phối","ffa500"]]
	if not changing:
		parts.append(["thoát","ffff00"])
	prompt.confirm("Thông báo",warning,intent,parts)

func region(x:int,y:int,w:int,h:int) -> Texture2D:
	if not sheet:
		return null
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = Rect2(x,y,w,h)
	return image

func skin(button:Button,normal:Texture2D,disabled:Texture2D,caption:String):
	button.text = "" if normal else caption
	if not normal:
		return
	for mode in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = disabled if disabled and mode=="disabled" else normal
		button.add_theme_stylebox_override(mode,style)
	if not disabled:
		button.add_theme_color_override("font_disabled_color",Color.WHITE)

func configure(textures:Dictionary,regions:Dictionary):
	icons = regions
	skill_sheet = textures.get("skill_icons")
	sheet = textures.get("skill_tree")
	board.texture = region(0,0,1588,999)
	if sheet:
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	skin(close,region(1270,999,64,64),null,"Đóng")
	skin(keys,region(710,999,330,70),null,"Thiết lập kỹ năng tay")
	skin(apply,region(1040,999,230,70),null,"Xác nhận")

func build_tabs(names:Array):
	for child in tabs.get_children():
		child.free()
	for title in names:
		var button := Button.new()
		button.custom_minimum_size = Vector2(220,70)
		button.add_theme_font_size_override("font_size",30)
		button.add_theme_color_override("font_disabled_color",Color.WHITE)
		skin(button,region(710,1069,220,70),region(930,1069,220,70),"")
		button.text = title
		button.pressed.connect(emit.bind("tab",tabs.get_child_count()))
		tabs.add_child(button)

func build_cell(row:Dictionary,index:int):
	var bg := TextureRect.new()
	bg.custom_minimum_size = Vector2(710,150)
	bg.texture = region(0,999,710,150)
	bg.mouse_filter = MOUSE_FILTER_PASS
	grid.add_child(bg)
	var icon := Button.new()
	icon.flat = true
	icon.expand_icon = true
	icon.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.pressed.connect(emit.bind("info",index))
	place(bg,icon,14,10,130,130)
	var box:Array = icons.get(row.icon,[])
	if skill_sheet and box.size()==4:
		var image := AtlasTexture.new()
		image.atlas = skill_sheet
		image.region = Rect2(box[0],box[1],box[2],box[3])
		icon.icon = image
	else:
		icon.icon = region(1334,999,130,130)
		if not icon.icon:
			icon.text = "?"
	icon.modulate = Color.WHITE if row.learned else Color("797979")
	Fit.fit(label(bg,158,20,536,42,30,"fffc00"),row.name,30)
	Fit.fit(label(bg,158,61,345,28,20,"bcbcbc"),row.short,20)
	label(bg,158,94,104,34,26,"d6c7a9").text = "Cấp độ:"
	var level := label(bg,263,94,148,34,26,"3dff00")
	var bonus := label(bg,315,94,100,34,26,"00fff5")
	bonus.text = "+%d"%row.bonus if row.learned else ""
	var less := Button.new()
	var more := Button.new()
	place(bg,less,517,66,70,70)
	place(bg,more,619,66,70,70)
	skin(less,region(210,1149,70,70),region(140,1149,70,70),"−")
	skin(more,region(70,1149,70,70),region(0,1149,70,70),"+")
	less.pressed.connect(emit.bind("less",index))
	more.pressed.connect(emit.bind("more",index))
	cells.append({"icon":icon,"level":level,"bonus":bonus,"more":more,"less":less})

func display(data:Dictionary,index:=-1,restore:=false):
	panel.show()
	if index<0:
		if restore or selected<0:
			build_tabs(data.names)
		for child in grid.get_children():
			child.free()
		cells.clear()
		for row in data.rows:
			build_cell(row,cells.size())
		if restore and not list.sort_children.is_connected(restore_scroll):
			list.sort_children.connect(restore_scroll,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	selected = data.selected
	mark(selected)
	points.text = str(data.remaining)
	apply.disabled = not data.changed
	apply.modulate = Color.WHITE if data.changed else Color("999999")
	for i in data.rows.size():
		var state:Dictionary = data.rows[i]
		var cell:Dictionary = cells[i]
		cell.level.text = state.display
		cell.more.visible = state.buttons and not locked
		cell.less.visible = state.buttons and not locked
		cell.more.disabled = not state.more
		cell.less.disabled = not state.less

func restore_scroll():
	var bar := list.get_v_scroll_bar()
	list.scroll_vertical = roundi((1.0-last_scroll)*maxf(0,bar.max_value-bar.page))

func mark(index:int):
	for i in tabs.get_child_count():
		tabs.get_child(i).disabled = i==index
