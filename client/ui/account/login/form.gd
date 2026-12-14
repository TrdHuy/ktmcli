extends HBoxContainer
var user := LineEdit.new()
var password := LineEdit.new()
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
	picker.custom_minimum_size = Vector2(314,48)
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.hide()
	add_child(picker)
	button.custom_minimum_size = Vector2(154,48)
	add_child(button)
	button.pressed.connect(submit)

func submit():
	if op=="login":
		events.append({"op":op,"user":user.text,"password":password.text})
	elif op=="select":
		events.append({"op":op,"index":picker.selected})
	else:
		events.append({"op":op})

func display(phase:String,choices:Array):
	picker.clear()
	for row in choices:
		picker.add_item("%s · Cấp %d"%[row.name,row.level])
	if not choices.is_empty():
		picker.select(0)
	picker.visible = phase=="roster"
	user.visible = not picker.visible
	password.visible = not picker.visible
	op = "select" if phase=="roster" else ("leave" if phase=="playing" else "login")
	button.disabled = phase in ["authenticating","entering"]
	user.editable = op=="login" and not button.disabled
	password.editable = user.editable
	button.text = {"guest":"Đăng nhập","roster":"Vào game","playing":"Thoát QA","lost":"Kết nối lại"}.get(phase,"Đang tải…")

func drain() -> Array:
	var result := events
	events = []
	return result
