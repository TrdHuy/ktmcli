extends Control

var events := []
var launch := Button.new()
var panel := Panel.new()
var rows := VBoxContainer.new()
var enemies := VBoxContainer.new()
var target := Button.new()
var peer_id := 0
var elapsed := 1.0
var age := 0.2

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
	enemies.position = Vector2(1090,245)
	for i in 4:
		var button := Button.new()
		enemies.add_child(button)
		button.custom_minimum_size = Vector2(178,42)
		button.clip_text = true
		button.pressed.connect(func():select(button.get_meta("role"),true))
		button.hide()
	add_child(target)
	target.position = Vector2(788,10)
	target.size = Vector2(286,98)
	target.clip_text = true
	target.hide()
	target.pressed.connect(func():events.append({"op":"people","action":"info","role":peer_id}))
	add_child(panel)
	panel.size = Vector2(620,472)
	panel.hide()
	var close := Button.new()
	panel.add_child(close)
	close.position = Vector2(474,12)
	close.size = Vector2(126,48)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	var title := Label.new()
	panel.add_child(title)
	title.position = Vector2(24,24)
	title.text = "Người chơi lân cận"
	panel.add_child(rows)
	rows.position = Vector2(20,72)
	rows.size = Vector2(580,380)
	rows.add_theme_constant_override("separation",2)

func select(id:int,enemy:bool):
	events.append({"op":"select_peer","role":id,"enemy":enemy})
	panel.hide()

func display(data:Dictionary):
	for node in rows.get_children():
		rows.remove_child(node)
		node.queue_free()
	for entry in data.near:
		var row := Button.new()
		row.text = "%s    Cấp %d    %s"%[entry.name,entry.level,entry.school]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(574,35)
		row.clip_text = true
		row.pressed.connect(select.bind(entry.id,false))
		rows.add_child(row)
		if entry.kind:
			row.add_theme_color_override("font_color",Color("ff7676") if entry.kind=="danger" else Color("ffcc66"))
	for i in enemies.get_child_count():
		var button:Button = enemies.get_child(i)
		button.visible = i<data.enemies.size()
		if button.visible:
			var entry:Dictionary = data.enemies[i]
			button.text = entry.name
			button.set_meta("role",entry.id)

func focus_peer(entry:Dictionary):
	peer_id = entry.get("id",0)
	if peer_id:
		target.text = "%s    Cấp %d    %s\n%d/%d"%[entry.name,entry.level,entry.school,entry.hp,entry.maximum]
	target.visible = launch.visible and peer_id!=0

func reset():
	panel.hide()
	focus_peer({})
	display({"near":[],"enemies":[]})
	elapsed = 1.0
	age = 0.2
