extends HBoxContainer
var user := LineEdit.new()
var password := LineEdit.new()
var nickname := LineEdit.new()
var sex := OptionButton.new()
var village := OptionButton.new()
var factions := {}
var skins := {}
var frame := preload("res://ui/account/login/role_frame.gd").new()
var picker := preload("res://ui/account/login/role_choices.gd").new()
var button := Button.new()
var events := []
var op := "login"

func _ready():
	add_child(frame)
	frame.enter.pressed.connect(submit)
	frame.back.pressed.connect(func(): events.append({"op":"role_back"}))
	frame.exit_game.pressed.connect(func(): events.append({"op":"role_exit"}))
	visibility_changed.connect(release_hidden)
	user.placeholder_text = "Tài khoản QA"
	password.placeholder_text = "Mật khẩu"
	password.secret = true
	for field in [user,password]:
		field.custom_minimum_size = Vector2(155,48)
		field.max_length = 40
		add_child(field)
	nickname.placeholder_text = "Tên nhân vật"
	sex.add_item("Nam",0)
	sex.add_item("Nữ",1)
	for child in [nickname,sex,village]:
		child.custom_minimum_size.y = 48
		child.hide()
		add_child(child)
	village.fit_to_longest_item = false
	village.clip_text = true
	village.custom_minimum_size.x = 160
	nickname.custom_minimum_size.x = 130
	sex.custom_minimum_size.x = 80
	picker.hide()
	add_child(picker)
	for i in picker.slots.size():
		picker.slots[i].button.pressed.connect(choose_slot.bind(i))
	button.custom_minimum_size = Vector2(154,48)
	add_child(button)
	button.pressed.connect(submit)

func release_hidden():
	if not is_visible_in_tree():
		skins = {}
		frame.display({},"")
		picker.skin({})

func choose_slot(index:int):
	if not picker.select(index):
		events.append({"op":"new_role"})

func submit():
	if op=="login":
		events.append({"op":op,"user":user.text,"password":password.text})
	elif op=="create":
		var selected := village.get_selected_id() if village.selected>=0 else -1
		events.append({"op":op,"nickname":nickname.text,"sex":sex.get_selected_id(),"village":selected})
	elif op=="select":
		events.append({"op":op,"index":picker.selected})
	else:
		events.append({"op":op})

func clear_credentials():
	user.clear()
	password.clear()

func display(phase:String,choices:Array,options:Array=[]):
	var creating := phase=="creation"
	if phase not in ["roster","creation","loading_villages"]:
		skins = {}
	frame.display(skins,phase)
	button.visible = not frame.enter.visible
	picker.skin(skins if phase=="roster" else {})
	for child in [nickname,sex,village]:
		child.visible = creating
	village.clear()
	for row in options:
		village.add_item(row.label,row.id)
	if not options.is_empty():
		village.select(0)
	button.custom_minimum_size.x = 92 if creating else 154
	picker.display(choices,factions)
	picker.visible = phase=="roster"
	user.visible = phase in ["guest","lost","authenticating"]
	if not user.visible:
		clear_credentials()
	password.visible = user.visible
	op = "select" if phase=="roster" else ("leave" if phase=="playing" else "login")
	if creating:
		op = "create"
	button.disabled = phase in ["authenticating","entering","loading_villages"]
	user.editable = op=="login" and not button.disabled
	password.editable = user.editable
	button.text = {"guest":"Đăng nhập","roster":"Vào game","creation":"Tạo","playing":"Thoát QA","lost":"Kết nối lại"}.get(phase,"Đang tải…")

func drain() -> Array:
	var result := events
	events = []
	return result
