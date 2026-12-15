extends Control

var launch := Button.new()
var panel := Panel.new()
var events := []
const Markup = preload("res://ui/hud/markup.gd")
const GROUPS := {0:"Chính tuyến",5:"Phụ tuyến"}
var list := ItemList.new()
var categories := {}
var expanded := {}
var target := Button.new()
var objective := RichTextLabel.new()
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
	var close := Button.new()
	panel.add_child(close)
	close.position = Vector2(854,18)
	close.size = Vector2(130,46)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	panel.visibility_changed.connect(release_closed)
	panel.add_child(list)
	list.position = Vector2(22,18)
	list.size = Vector2(330,550)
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
	story.size = Vector2(598,84)
	panel.add_child(target)
	target.position = Vector2(378,214)
	target.size = Vector2(598,66)
	target.pressed.connect(go_to_target)
	target.add_child(objective)
	objective.position = Vector2(10,7)
	objective.size = Vector2(578,56)
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.bbcode_enabled = true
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

func release_closed():
	if panel.visible:
		return
	list.clear()
	categories.clear()
	expanded.clear()
	show_detail({})

func cancel():
	if panel.visible and selected and selected.db>=0:
		events.append({"op":"abandon","id":selected.id,"db":selected.db})

func request(kind:int):
	events.append({"op":"book","kind":kind})

func choose(index:int):
	if not panel.visible or index<0 or index>=list.item_count:
		return
	var value = list.get_item_metadata(index)
	if value is Dictionary:
		expanded[value.kind] = not expanded[value.kind]
		render_categories()
		return
	events.append({"op":"quest_detail","id":value})

func render_categories():
	list.clear()
	for kind in GROUPS:
		var header := list.add_item(("− " if expanded[kind] else "+ ")+GROUPS[kind])
		list.set_item_metadata(header,{"kind":kind})
		list.set_item_custom_fg_color(header,Color("ffe298"))
		if not expanded[kind]:
			continue
		for row in categories.get(kind,[]):
			var index := list.add_item(("✓ " if row.done else "")+row.name)
			list.set_item_metadata(index,row.id)
			if row.id==selected.get("id",-1):
				list.select(index)

func show_list(rows:Array,side:Array=[]):
	if panel.visible:
		return
	categories = {0:rows,5:side}
	expanded = {0:true,5:false}
	show_detail({})
	render_categories()
	panel.show()
	list.get_v_scroll_bar().value = 0
	if rows:
		list.select(1)
		choose(1)

func refresh_status(completed:Dictionary):
	var changed := false
	for rows in categories.values():
		for row in rows:
			if row.done!=completed.has(row.id):
				row.done = completed.has(row.id)
				changed = true
	if changed:
		render_categories()

func go_to_target():
	if panel.visible and selected and not target.disabled:
		events.append({"op":"quest_detail","id":selected.id,"follow":true})

func preview(item:Dictionary):
	if panel.visible and item.has("source"):
		events.append({"op":"inspect_item","row":item.source})

func show_detail(row:Dictionary):
	selected = row
	title.text = ("✓ " if row.get("done",false) else "")+row.get("title","")
	level.text = "Yêu cầu cấp "+row.range if row else ""
	level.modulate = Color("93ff0f") if row.get("eligible",false) else Color("ff0f0f")
	story.text = Markup.colors(row.get("text",""))
	var destination:Dictionary = row.get("objective",{})
	objective.text = Markup.colors(destination.get("text",""))
	target.visible = not objective.text.is_empty()
	target.disabled = destination.get("goal",{}).is_empty()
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
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			var image := AtlasTexture.new()
			image.atlas = textures["items%d"%int(box[0])]
			image.region = Rect2(box[1],box[2],box[3],box[4])
			button.icon = image
			button.add_theme_constant_override("icon_max_width",46)
		button.pressed.connect(preview.bind(item))
		icons.add_child(button)
