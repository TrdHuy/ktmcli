extends HBoxContainer
var user := LineEdit.new()
var password := LineEdit.new()
var nickname := LineEdit.new()
var sex := OptionButton.new()
var village := OptionButton.new()
var create_button := Button.new()
var picker := OptionButton.new()
var button := Button.new()
var events := []
var op := "login"

func _ready():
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
	create_button.text = "Tạo mới"
	create_button.pressed.connect(begin_creation)
	for child in [nickname,sex,village]:
		child.custom_minimum_size.y = 48
		child.hide()
		add_child(child)
	village.fit_to_longest_item = false
	village.clip_text = true
	village.custom_minimum_size.x = 160
	nickname.custom_minimum_size.x = 130
	sex.custom_minimum_size.x = 80
	picker.custom_minimum_size = Vector2(314,48)
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.hide()
	add_child(picker)
	create_button.custom_minimum_size = Vector2(100,48)
	create_button.hide()
	add_child(create_button)
	button.custom_minimum_size = Vector2(154,48)
	add_child(button)
	button.pressed.connect(submit)

func begin_creation():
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
	var can_add := phase=="roster" and choices.size()<4
	picker.custom_minimum_size.x = 210 if can_add else 314
	create_button.visible = can_add
	for child in [nickname,sex,village]:
		child.visible = creating
	village.clear()
	for row in options:
		village.add_item(row.label,row.id)
	if not options.is_empty():
		village.select(0)
	button.custom_minimum_size.x = 92 if creating else 154
	picker.clear()
	for row in choices:
		picker.add_item("%s · Cấp %d"%[row.name,row.level])
	if not choices.is_empty():
		picker.select(0)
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
