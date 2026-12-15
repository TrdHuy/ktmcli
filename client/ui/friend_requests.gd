extends Panel

const Contact = preload("res://ui/contact_row.gd")
var accept := Button.new()
var reject := Button.new()
var close := Button.new()
var warning := Label.new()
var list := VBoxContainer.new()
var scroll := ScrollContainer.new()
var selected := {}

func _ready():
	var background := StyleBoxFlat.new()
	background.bg_color = Color("201e1c")
	add_theme_stylebox_override("panel",background)
	hide()
	size = Vector2(890,564)
	var title := Label.new()
	title.text = "Lời mời kết bạn"
	title.position = Vector2(32,32)
	add_child(title)
	for action in [close,accept,reject]:
		action.size = Vector2(190,48)
		add_child(action)
	close.position = Vector2(727,22)
	close.size = Vector2(135,48)
	close.text = "Đóng"
	close.pressed.connect(hide)
	accept.position = Vector2(438,492)
	accept.text = "Đồng ý"
	reject.position = Vector2(644,492)
	reject.text = "Từ chối"
	warning.position = Vector2(30,490)
	warning.size = Vector2(390,60)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(warning)
	scroll.position = Vector2(30,85)
	scroll.size = Vector2(830,388)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

func show_list(requests:Array,factions:Dictionary):
	selected = {}
	warning.text = ""
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	var group := ButtonGroup.new()
	for row in requests:
		var button := Button.new()
		button.custom_minimum_size = Vector2(780,52)
		button.toggle_mode = true
		button.button_group = group
		button.toggled.connect(choose.bind(row))
		list.add_child(button)
		field(button,22,370,row[3])
		field(button,403,108,str(row[7]))
		var faction:Dictionary = factions.get(str(row[5]),{})
		var color:Color = Contact.COLORS.get(int(faction.get("Elemental",0)),Color.WHITE)
		field(button,524,245,faction.get("Name",""),color)
		if selected.is_empty():
			button.button_pressed = true
	show()

func field(button:Button,x:int,width:int,value:String,color:Color=Color.WHITE):
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.position = Vector2(x,0)
	label.size = Vector2(width,52)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	label.add_theme_color_override("font_color",color)
	button.add_child(label)

func choose(active:bool,row:Dictionary):
	if active:
		selected = row
		warning.text = ""

func reply(allow:bool) -> Dictionary:
	if selected.is_empty():
		warning.text = "Hãy chọn một người chơi trong danh sách chờ!"
		return {}
	if allow:
		return {"op":"friends","action":"add","role":selected[2],"name":selected[3],"kind":0}
	return {"op":"friends","action":"reject","role":selected[2]}
