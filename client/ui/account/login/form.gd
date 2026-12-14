extends HBoxContainer
var user := LineEdit.new()
var password := LineEdit.new()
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
	button.custom_minimum_size = Vector2(154,48)
	add_child(button)
	button.pressed.connect(submit)

func submit():
	if op=="login":
		events.append({"op":op,"user":user.text,"password":password.text})
	else:
		events.append({"op":op})

func display(phase:String,role:int):
	op = "select" if phase=="roster" else ("leave" if phase=="playing" else "login")
	button.disabled = phase in ["authenticating","entering"]
	user.editable = op=="login" and not button.disabled
	password.editable = user.editable
	button.text = {"guest":"Đăng nhập","roster":"Chọn #%d"%role,"playing":"Thoát QA","lost":"Kết nối lại"}.get(phase,"Đang tải…")

func drain() -> Array:
	var result := events
	events = []
	return result
