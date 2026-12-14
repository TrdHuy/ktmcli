extends Control

var modal := ColorRect.new()
var panel := Panel.new()
var links := HBoxContainer.new()
var title := Label.new()
var feedback := Label.new()
var submit := Button.new()
var close := Button.new()
var refresh := Button.new()
var glyphs := Control.new()
var entries := {}
var mode := ""
var seconds := 0.0
var events := []
var busy := false

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(links)
	for row in [["register","Đăng ký"],["recover","Quên mật khẩu"]]:
		var link := Button.new()
		link.text = row[1]
		link.custom_minimum_size = Vector2(170,44)
		link.pressed.connect(open.bind(row[0]))
		links.add_child(link)
	add_child(modal)
	modal.color = Color("080b11d9")
	modal.hide()
	modal.add_child(panel)
	panel.size = Vector2(560,520)
	panel.add_child(glyphs)
	glyphs.position = Vector2(60,116)
	for key in ["user","email","phone","password","repeat_password","answer"]:
		var input := LineEdit.new()
		input.placeholder_text = {"user":"Tên đăng nhập","email":"Email","phone":"Số điện thoại","password":"Mật khẩu","repeat_password":"Nhập lại mật khẩu","answer":"Mã xác nhận"}[key]
		input.secret = key in ["password","repeat_password"]
		input.size = Vector2(452,49)
		panel.add_child(input)
		entries[key] = input
	for row in [[title,10,15,540,64],[feedback,24,373,512,62],[close,40,445,140,52],
			[refresh,210,445,140,52],[submit,380,445,140,52]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	for label in [title,feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size",21)
	feedback.add_theme_color_override("font_color",Color("f8c575"))
	close.text = "Đóng"
	refresh.text = "Đổi mã"
	submit.text = "Xác nhận"
	close.pressed.connect(cancel)
	refresh.pressed.connect(request.bind("refresh"))
	submit.pressed.connect(confirm)

func layout(view:Vector2):
	size = view
	modal.size = view
	panel.position = (view-panel.size)/2
	links.position = Vector2(view.x/2-172,view.y-185)

func open(page:String):
	modal.show()
	render({"page":page})

func set_busy(value:bool):
	busy = value
	for button in [submit,refresh,close]:
		button.disabled = value

func confirm():
	request(mode)

func request(action:String):
	if busy:
		return
	var fields := {}
	for key in entries:
		fields[key] = entries[key].text
	events.append({"op":"access","action":action,"fields":fields})

func cancel():
	modal.hide()
	for entry in entries.values():
		entry.clear()
	seconds = 0
	mode = ""
	events.append({"op":"access","action":"cancel","fields":{}})

func render(result:Dictionary):
	feedback.text = result.get("error","")
	if not result.has("page"):
		return
	mode = result.page
	submit.text = "Xác nhận"
	title.text = {"register":"Đăng ký","recover":"Quên mật khẩu","replace":"Đổi mật khẩu",
		"local":"Chọn các ký tự được khoanh tròn!","email":"Hãy nhập mã được gửi đến "+str(result.get("address","")),
		"done":result.get("message","")}[mode]
	entries.answer.clear()
	if mode in ["done","replace"]:
		for key in ["password","repeat_password"]:
			entries[key].clear()
	var shown:Array = {"register":["user","email","phone","password","repeat_password"],
		"recover":["user","email"],"replace":["user","email","password","repeat_password"],
		"local":["answer"],"email":["answer"],"done":[]}[mode]
	for key in entries:
		entries[key].visible = key in shown
		if entries[key].visible:
			entries[key].position = Vector2(54,262 if key=="answer" else 82+shown.find(key)*57)
	refresh.visible = mode=="local"
	submit.visible = mode!="done"
	for child in glyphs.get_children():
		child.free()
	if mode=="local":
		draw_code(result)
	seconds = result.get("seconds",0)
	if OS.is_debug_build():
		print("ACCOUNT_FORM ",mode)

func draw_code(data:Dictionary):
	for i in data.text.length():
		var glyph := Label.new()
		glyph.text = data.text[i]
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.size = Vector2(64,64)
		glyph.position = Vector2(i*74,0)
		glyph.pivot_offset = Vector2(32,32)
		glyph.rotation_degrees = randf_range(-30,30)
		glyph.scale = Vector2(randf_range(0.8,1.2),randf_range(0.8,1.2))
		glyph.add_theme_font_size_override("font_size",34)
		if i in data.marked:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(32)
			ring.set_border_width_all(3)
			ring.border_color = Color.from_hsv(randf(),0.6,1)
			glyph.add_theme_stylebox_override("normal",ring)
		glyphs.add_child(glyph)

func _process(dt:float):
	if busy or seconds<=0:
		return
	seconds -= dt
	if seconds<=0:
		if mode=="local":
			request("refresh")
		else:
			cancel()
	else:
		var value := ceili(seconds)-1
		submit.text = "Xác nhận %d:%02d"%[value/60,value%60]
