extends Control

var launch := Button.new()
var tools := HBoxContainer.new()
var prompt := Panel.new()
var value := LineEdit.new()
var hint := Label.new()
var send := Button.new()
var cancel := Button.new()
var action := ""
var pending := {}
var last := {}
var land := preload("res://ui/guild_land.gd").new()
var board := preload("res://ui/guild_board.gd").new()
var actions := HBoxContainer.new()
var list := preload("res://ui/guild_members.gd").new()
var members := Button.new()
var panel := Panel.new()
var name_box := LineEdit.new()
var summary := Label.new()
var create := Button.new()
var close := Button.new()
var page := ""
var events := []

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(540,180)
	launch.size = Vector2(126,45)
	launch.text = "Bang hội"
	launch.pressed.connect(func(): events.append({"op":"guild","action":"open","launcher":true}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	panel.add_child(members)
	members.position = Vector2(20,400)
	members.size = Vector2(165,55)
	members.text = "Thành viên"
	members.pressed.connect(child.bind("members"))
	for node in [summary,close,name_box,create]:
		panel.add_child(node)
	close.position = Vector2(640,12)
	close.size = Vector2(140,50)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	summary.position = Vector2(24,24)
	summary.size = Vector2(600,300)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.position = Vector2(120,160)
	name_box.size = Vector2(560,54)
	name_box.placeholder_text = "Tên bang hội"
	name_box.max_length = 20
	create.position = Vector2(300,264)
	create.size = Vector2(200,58)
	create.text = "Tạo bang hội"
	create.pressed.connect(func(): events.append({"op":"guild","action":"create","title":normalize(name_box.text)}))

	panel.add_child(tools)
	tools.position = Vector2(20,327)
	for key in ["donate","withdraw","profit","slogan","quit"]:
		var option := Button.new()
		option.custom_minimum_size = Vector2(145,49)
		option.text = CAPTIONS[key]
		option.pressed.connect(edit.bind(key))
		tools.add_child(option)
	panel.add_child(prompt)
	prompt.position = Vector2(120,100)
	prompt.size = Vector2(560,275)
	for item in [cancel,send,hint,value]:
		prompt.add_child(item)
	hint.position = Vector2(16,20)
	hint.size = Vector2(520,66)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.position = Vector2(20,108)
	value.size = Vector2(520,54)
	send.position = Vector2(350,190)
	send.size = Vector2(180,60)
	send.pressed.connect(submit)
	cancel.position = Vector2(26,190)
	cancel.size = Vector2(160,60)
	cancel.text = "Hủy"
	cancel.pressed.connect(cancel_edit)
	value.text_changed.connect(func(text):
		if action=="donate":
			send.disabled = not text.is_valid_int() or text.to_int()<=0)
	prompt.visibility_changed.connect(toggle_tools)
	prompt.hide()
	panel.add_child(actions)
	actions.position = Vector2(194,400)
	for key in ["shares","vote","land"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(286 if key=="land" else 141,55)
		button.text = {"shares":"Cổ tức","vote":"Bình chọn","land":"Lãnh thổ"}[key]
		button.pressed.connect(child.bind(key))
		actions.add_child(button)
	panel.add_child(land)
	panel.hidden.connect(land.hide)
	panel.add_child(board)
	panel.hidden.connect(board.hide)
	panel.add_child(list)
	panel.hidden.connect(list.hide)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func child(key:String):
	var order := {"op":"guild","action":key}
	if key=="members":
		order.page = 1
	# Activity opens immediately. The remaining children wait for a server reply.
	if key=="land":
		switch_page(key)
		land.display({"rows":[],"total":0,"edit":false})
	else:
		panel.hide()
	events.append(order)

func switch_page(key:String):
	page = key
	panel.show()
	if key!="land":
		land.hide()
	if key!="members":
		list.hide()
	if key!="board":
		board.hide()
	if key!="donate":
		prompt.hide()
	create.visible = key=="create"
	name_box.visible = create.visible
	summary.visible = key in ["home","create"]
	close.visible = summary.visible
	toggle_tools()

func take_events() -> Array:
	var result:Array = land.events+board.events+list.events+events
	land.events = []
	board.events = []
	list.events = []
	events = []
	if (page=="board" and not board.visible) or (page=="land" and not land.visible) or (page=="members" and not list.visible):
		panel.hide()
	return result

func cancel_edit():
	if action=="donate":
		if pending:
			pending = {}
			value.editable = true
			hint.text = "Quỹ bang %s     Bạc hiện có %s"%[last[7],amount(last.silver)]
			send.text = "Đồng ý"
			return
		panel.hide()
		events.append({"op":"guild","action":"open"})
	prompt.hide()

func receive(view:Dictionary,schools:Dictionary={}):
	if view.has("land"):
		if panel.visible and page=="land":
			land.display(view.land)
		return
	if view.has("board"):
		switch_page("board")
		board.display(view.board,schools)
		return
	if view.has("donated"):
		if panel.visible and page=="donate" and prompt.visible:
			last[7] = view.amount
			last.silver = view.get("silver",last.silver)
			edit("donate")
		return
	if view.get("update") and (not panel.visible or page!="home"):
		return
	if view.has("members"):
		switch_page("members")
		list.display(view,schools)
		return
	if view.has("hide_members"):
		if page=="members":
			panel.hide()
		return
	if view.get("close"):
		if page=="create":
			panel.hide()
		return
	var next_page := "create" if view.get("create",false) else "home"
	if panel.visible and page==next_page and not view.get("update"):
		return
	switch_page(next_page)
	last = view
	tools.get_child(4).visible = view.get("family_rank",0)==1
	if create.visible:
		name_box.clear()
		summary.text = "Tạo bang hội     Phí 100 Vạn Bạc"
		return
	var row:Dictionary = view.info
	tools.get_child(1).visible = row[10]>1
	tools.get_child(2).visible = view.get("rank",0) in [1,2]
	tools.get_child(3).visible = tools.get_child(2).visible
	summary.text = "%s     Bang chủ %s\n\nGia tộc %d      Thành viên %d      Lãnh thổ %d\nUy danh %d      Quỹ %s      Lợi tức %d%%\nTiền thưởng %s      Cá nhân %s\n\n%s"%[row[2],row[12],row[3],row[4],row[5],row[6],view[7],row[8],view[9],view[10],row[11] if row[11] else ""]

const CAPTIONS := {"donate":"Cống hiến","withdraw":"Rút bạc","profit":"Lợi tức","slogan":"Tôn chỉ","quit":"Rời bang"}

func toggle_tools():
	tools.visible = page=="home" and not prompt.visible
	members.visible = tools.visible
	actions.visible = tools.visible

static func normalize(text:String) -> String:
	var output := text.strip_edges().replace("\t"," ")
	while output.contains("  "):
		output = output.replace("  "," ")
	return output

@warning_ignore("integer_division")
static func amount(number:int) -> String:
	var parts := PackedStringArray()
	if number>=100000000:
		parts.append("%d Ức"%(number/100000000))
	if number/10000%10000>0:
		parts.append("%d Vạn"%(number/10000%10000))
	if number%10000 or not parts:
		parts.append(str(number%10000))
	return " ".join(parts)

func edit(key:String):
	action = key
	pending = {}
	send.text = "Đồng ý"
	send.disabled = key=="donate"
	value.max_length = 400 if key=="slogan" else 0
	value.clear()
	value.visible = key!="quit"
	value.editable = true
	match key:
		"quit": hint.text = "Xác nhận rời gia tộc khỏi bang?"
		"slogan":
			hint.text = "Tôn chỉ bang hội"
			value.text = last.info[11] if last.info[11] else ""
		"profit": hint.text = "Nhập lợi tức bang hội (50–100)"
		"withdraw": hint.text = "Nhập số bạc muốn rút (1–%d)"%last.info[10]
		"donate":
			switch_page("donate")
			value.text = "0"
			hint.text = "Quỹ bang %s     Bạc hiện có %s"%[last[7],amount(last.silver)]
	prompt.show()

func submit():
	if action=="donate" and pending:
		events.append(pending)
		pending = {}
		value.editable = true
		send.text = "Đồng ý"
		return
	var intent := {"op":"guild","action":action,"confirmed":true}
	if action=="slogan":
		intent.title = normalize(value.text)
		if intent.title.is_empty():
			hint.text = "Chưa nhập tôn chỉ!"
			return
	elif action!="quit":
		var minimum := 50 if action=="profit" else 1
		var maximum:int = 100 if action=="profit" else last.silver if action=="donate" else last.info[10]
		if not value.text.is_valid_int() or value.text.to_int()<minimum or value.text.to_int()>maximum:
			hint.text = "Nhập giá trị từ %d đến %d"%[minimum,maximum]
			return
		intent.value = value.text.to_int()
		if action=="donate":
			hint.text = "Xác nhận cống hiến %s bạc vào Bang quỹ?"%amount(intent.value)
			value.editable = false
			pending = intent
			send.text = "Xác nhận"
			return
	events.append(intent)
	prompt.hide()
	if action=="quit":
		panel.hide()
