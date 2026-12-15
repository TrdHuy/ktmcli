extends Control

const MODES := {0:"Hòa bình",1:"Phe",2:"Bang hội",4:"Thiện ác",6:"Server",3:"Đồ sát"}
var mode := Button.new()
var modes := Panel.new()
var allocation = preload("res://ui/allocation.gd").new()
var titles = preload("res://ui/titles.gd").new()
var standing = preload("res://ui/standing.gd").new()
var events := []
var panel := Panel.new()
var launch := Button.new()
var face := TextureButton.new()
var values := Label.new()
var picker := Panel.new()
var list := GridContainer.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Nhân vật"
	launch.position = Vector2(1190,130)
	launch.size = Vector2(86,45)
	launch.pressed.connect(func(): events.append({"op":"profile"}))
	add_child(panel)
	panel.size = Vector2(638,465)
	panel.hide()
	panel.add_child(face)
	face.ignore_texture_size = true
	face.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	face.size = Vector2(100,100)
	face.position = Vector2(26,72)
	face.pressed.connect(picker.show)
	panel.add_child(values)
	values.position = Vector2(150,65)
	values.add_theme_font_size_override("font_size",17)
	var swap := Button.new()
	swap.position = Vector2(16,206)
	swap.size = Vector2(122,48)
	swap.text = "Đổi bộ"
	swap.pressed.connect(func(): events.append({"op":"swap_set"}))
	panel.add_child(swap)
	var badge := Button.new()
	badge.position = Vector2(16,274)
	badge.size = Vector2(122,48)
	badge.text = "Danh hiệu"
	badge.pressed.connect(titles.show)
	panel.add_child(badge)
	var points := Button.new()
	points.position = Vector2(16,400)
	points.size = Vector2(122,48)
	points.text = "Tiềm năng"
	points.pressed.connect(allocation.open)
	panel.add_child(points)
	mode.position = Vector2(150,10)
	mode.size = Vector2(330,48)
	mode.pressed.connect(modes.show)
	panel.add_child(mode)
	panel.add_child(modes)
	modes.size = panel.size
	modes.hide()
	panel.hidden.connect(modes.hide)
	for i in MODES.size():
		var id:int = MODES.keys()[i]
		var option := Button.new()
		option.text = MODES[id]
		option.position = Vector2(80+250*(i%2),100+84*floori(i/2.0))
		option.size = Vector2(210,62)
		option.pressed.connect(choose_mode.bind(id))
		modes.add_child(option)
	panel.add_child(allocation)
	panel.hidden.connect(allocation.hide)
	panel.add_child(titles)
	var ranks := Button.new()
	ranks.position = Vector2(16,340)
	ranks.size = Vector2(122,48)
	ranks.text = "Danh vọng"
	ranks.pressed.connect(standing.show)
	panel.add_child(ranks)
	panel.add_child(standing)
	panel.hidden.connect(standing.hide)
	panel.hidden.connect(titles.hide)
	panel.add_child(picker)
	picker.size = panel.size
	picker.hide()
	picker.add_child(list)
	list.position = Vector2(35,100)
	list.columns = 4
	for box in [panel,picker,modes]:
		var close := Button.new()
		close.text = "Đóng"
		close.position = Vector2(500,10)
		close.size = Vector2(114,48)
		close.pressed.connect(box.hide)
		box.add_child(close)
	panel.hidden.connect(picker.hide)
	modes.move_to_front()
	allocation.move_to_front()
	titles.move_to_front()
	standing.move_to_front()
	picker.move_to_front()

func update_mode(id:int,value:int):
	mode.text = "PK  %s     Sát khí  %d"%[MODES.get(id,"Tùy chọn"),value]

func choose_mode(id:int):
	modes.hide()
	events.append({"op":"pk_mode","mode":id})

func populate(portraits:Dictionary,textures:Dictionary,sex:int):
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for row in portraits.values():
		if row.Sex!=sex:
			continue
		var b := TextureButton.new()
		b.texture_normal = textures.get(row.SpriteName)
		b.custom_minimum_size = Vector2(110,110)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.pressed.connect(select.bind(int(row.ID)))
		list.add_child(b)

func select(id:int):
	events.append({"op":"portrait","id":id})
	picker.hide()

func receive(pair:Dictionary):
	if pair.has("allocated"):
		if allocation.visible:
			allocation.open()
		return
	if pair[2]:
		panel.show()
	if not panel.visible:
		return
	var stats:Dictionary = pair[1]
	allocation.stats = stats
	var lines := PackedStringArray()
	var titles := ["Điểm còn lại","Sát thương","Chí mạng","Tốc độ chạy","Tốc độ đánh","Chính xác","Né tránh","Phòng thủ","Kháng độc","Kháng lôi","Kháng băng","Kháng hỏa","Sức mạnh","Thân pháp","Ngoại công","Nội công"]
	for i in range(0,16,2):
		lines.append("%s  %d     %s  %d"%[titles[i],stats[i+1],titles[i+1],stats[i+2]])
	values.text = "\n\n".join(lines)
