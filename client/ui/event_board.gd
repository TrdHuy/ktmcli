extends Control

var panel := Panel.new()
var heading := Button.new()
var label := Label.new()
var info := Label.new()
var streak := Label.new()
var chart = preload("res://ui/standings.gd").new()
# Prefab upper-right pivots and sizes in the 1080p reference canvas.
const BUTTONS := {
	20:[223,411,117,118,"Tống\nKim","BXHTongKim"],
	50:[213.5,411,141,125,"Chiến\ncông","icon_chiencong"],
	21:[223,411,122,119,"Môn\nphái","Icon_BxhMonphai"],
}
var buttons := {}
var launch:Button:
	get: return buttons.get(match_id,buttons[20])
var events := []
var active := false
var match_id := 0
var seconds := -1
var tick := 0.0
var age := 6.0

func _ready():
	for id in BUTTONS:
		var button := Button.new()
		buttons[id] = button
		button.focus_mode = FOCUS_NONE
		button.clip_text = true
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size",13)
		button.tooltip_text = BUTTONS[id][4].replace("\n"," ")
		button.pressed.connect(request.bind(id))
		add_child(button)
	apply_images({})
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.size = Vector2(330,260)
	for row in [[heading,0,0,330,46],[label,12,52,306,35],[info,12,90,306,154]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.pressed.connect(fold)
	add_child(streak)
	add_child(chart)
	streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	streak.size = Vector2(380,60)
	streak.add_theme_color_override("font_color",Color("ffca52"))
	streak.add_theme_font_size_override("font_size",32)
	streak.add_theme_constant_override("outline_size",6)
	reset()

func apply_images(images:Dictionary):
	for id in buttons:
		var button:Button = buttons[id]
		button.icon = images.get("event_"+BUTTONS[id][5])
		button.flat = button.icon!=null
		button.text = "" if button.icon else BUTTONS[id][4]

func request(id:int):
	if buttons[id].visible:
		events.append({"op":"standings","event":id})

func reset():
	for button in buttons.values():
		button.hide()
	chart.reset()
	events.clear()
	active = false
	match_id = 0
	seconds = -1
	age = 6.0
	panel.hide()
	streak.hide()

func layout(view:Vector2):
	var ratio := view.y/1080.0
	for id in buttons:
		var box:Array = BUTTONS[id]
		var button:Button = buttons[id]
		button.size = Vector2(box[2],box[3])*ratio
		button.position = Vector2(view.x,0)+Vector2(-box[0],box[1])*ratio-button.size*Vector2(1,0)
	chart.position = (view-chart.size)/2
	size = view
	panel.position = Vector2(26,174)
	streak.position = Vector2(view.x/2-190,138)

func fold():
	info.visible = not info.visible
	label.visible = info.visible
	panel.size.y = 260 if info.visible else 46

func accept(code:int,row:Dictionary) -> String:
	if code in [50064,50081,50124,26]:
		return chart.receive(code,row)
	match code:
		50063:
			match_id = row[1]
			active = row[2]==1
			if buttons.has(match_id):
				buttons[match_id].visible = active
			panel.visible = active
			if active:
				heading.text = ""
				label.text = ""
				info.text = ""
				seconds = -1
		50061:
			heading.text = row[1] if row[1] else ""
			info.text = "\n".join(row[3])
			var detail:String = row[2] if row[2] else ""
			seconds = -1
			if detail.contains("TIME"):
				var value := detail.get_slice("|",1)
				if value.is_valid_int() and value.to_int()>=0:
					seconds = value.to_int()
					tick = 0
					countdown()
			else:
				label.text = detail
		50062:
			if row[1]>=0:
				streak.text = "Liên trảm %d"%row[1]
				streak.modulate.a = 1
				streak.show()
				age = 0.0
	return ""

func countdown():
	label.text = "Thời gian: %02d:%02d"%[seconds/60,seconds%60]

func _process(dt:float):
	if active and seconds>0:
		tick += dt
		if tick>=1:
			seconds = maxi(0,seconds-floori(tick))
			tick -= floorf(tick)
			countdown()
	if streak.visible:
		age += dt
		streak.modulate.a = clampf(6-age,0,1)
		if age>=6:
			streak.hide()
