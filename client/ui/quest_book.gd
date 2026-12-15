extends Control

var launch := Button.new()
var panel := Panel.new()
var events := []
var list := ItemList.new()
var title := Label.new()
var level := Label.new()
var story := RichTextLabel.new()
var progress := Label.new()
var awards := Label.new()
var icons := HBoxContainer.new()
var abandon := Button.new()
var selected := {}
var textures := {}

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(1060,130)
	launch.size = Vector2(126,45)
	launch.text = "Nhiệm vụ"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.size = Vector2(1010,594)
	panel.hide()
	for kind in [0,5]:
		var tab := Button.new()
		panel.add_child(tab)
		tab.text = "Chính tuyến" if kind==0 else "Phụ tuyến"
		tab.position = Vector2(22 if kind==0 else 188,18)
		tab.size = Vector2(162,46)
		tab.pressed.connect(request.bind(kind))
	var close := Button.new()
	panel.add_child(close)
	close.position = Vector2(854,18)
	close.size = Vector2(130,46)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	panel.add_child(list)
	list.position = Vector2(22,78)
	list.size = Vector2(330,490)
	list.add_theme_constant_override("v_separation",17)
	list.item_selected.connect(choose)
	for control in [title,level,story,progress,awards,abandon]:
		panel.add_child(control)
	title.position = Vector2(378,30)
	title.size = Vector2(460,45)
	title.clip_text = true
	title.add_theme_font_size_override("font_size",21)
	title.modulate = Color("ffdf92")
	level.position = Vector2(378,84)
	story.bbcode_enabled = true
	story.position = Vector2(378,126)
	story.size = Vector2(598,145)
	progress.position = Vector2(378,284)
	awards.position = Vector2(378,328)
	awards.size = Vector2(600,73)
	awards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	awards.clip_text = true
	awards.modulate = Color("faed00")
	var scroll := ScrollContainer.new()
	panel.add_child(scroll)
	scroll.position = Vector2(378,412)
	scroll.size = Vector2(600,90)
	scroll.add_child(icons)
	icons.add_theme_constant_override("separation",10)
	abandon.position = Vector2(762,512)
	abandon.size = Vector2(216,52)
	abandon.text = "Hủy nhiệm vụ"
	abandon.pressed.connect(cancel)

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func cancel():
	if selected and selected.db>=0:
		events.append({"op":"abandon","id":selected.id,"db":selected.db})

func request(kind:int):
	events.append({"op":"book","kind":kind})

func choose(index:int):
	events.append({"op":"quest_detail","id":list.get_item_metadata(index)})

func show_list(rows:Array):
	list.clear()
	show_detail({})
	for row in rows:
		var index := list.add_item(("✓ " if row.done else "")+row.name)
		list.set_item_metadata(index,row.id)
	panel.show()
	if rows:
		list.select(0)
		choose(0)

func show_detail(row:Dictionary):
	selected = row
	title.text = ("✓ " if row.get("done",false) else "")+row.get("title","")
	level.text = "Yêu cầu cấp "+row.range if row else ""
	level.modulate = Color("93ff0f") if row.get("eligible",false) else Color("ff0f0f")
	story.text = preload("res://ui/hud/markup.gd").colors(row.get("text",""))
	progress.text = "Tiến độ: "+row.progress if row.get("progress","") else ""
	awards.text = row.get("rewards","")
	abandon.disabled = row.get("db",-1)<0
	for node in icons.get_children():
		icons.remove_child(node)
		node.queue_free()
	for item in row.get("items",[]):
		var button := Button.new()
		button.text = "×%d"%item.quantity
		button.tooltip_text = item.name
		button.custom_minimum_size = Vector2(91,65)
		var box:Array = item.icon
		if box.size()==5:
			var image := AtlasTexture.new()
			image.atlas = textures["items%d"%int(box[0])]
			image.region = Rect2(box[1],box[2],box[3],box[4])
			button.icon = image
			button.add_theme_constant_override("icon_max_width",46)
		icons.add_child(button)
