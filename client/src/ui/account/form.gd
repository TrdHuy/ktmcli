extends HBoxContainer

const Art = preload("controls.gd")
const Ink = preload("ink.gd")
var login := Control.new()
var login_logo := TextureRect.new()
var sign_in := Button.new()
var user := LineEdit.new()
var password := LineEdit.new()
var creation := preload("creation.gd").new()
var remember := preload("remember.gd").new()
var plain_name := LineEdit.new()
var nickname:LineEdit:
	get:
		return creation.field if creation.visible else plain_name
var sex := OptionButton.new()
var village := OptionButton.new()
var factions := {}
var skins := {}
var frame := preload("role_frame.gd").new()
var picker := preload("role_choices.gd").new()
var button := Button.new()
var events := []
var op := "login"
var offers:Control                                       # chỉ có khi dùng bộ hình
var selection_error := {}

func _ready():
	add_child(frame)
	add_child(creation)
	for i in 2:
		creation.tabs[i].pressed.connect(choose_body.bind(i))
	creation.create.pressed.connect(submit)
	frame.enter.pressed.connect(submit)
	frame.back.pressed.connect(func(): events.append({"op":"role_back"}))
	frame.exit_game.pressed.connect(func(): events.append({"op":"role_exit"}))
	visibility_changed.connect(release_hidden)
	var holder := Node2D.new()
	add_child(holder)
	holder.add_child(login)
	login.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login.add_child(login_logo)
	login_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	login_logo.size = Vector2(331,278)
	login_logo.position = Vector2(-165.5,-451)
	login.add_child(sign_in)
	sign_in.pressed.connect(submit)
	sign_in.position = Vector2(-204.5,133.6)
	user.placeholder_text = "Tên tài khoản"
	password.placeholder_text = "Mật khẩu"
	password.secret = true
	for field in [user,password]:
		login.add_child(field)
		Art.field(field)
	login.add_child(remember)
	user.position = Vector2(-313.5,-168.9)
	password.position = Vector2(-313.5,-54.9)
	password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	decorate(null)
	Art.layout(login,get_viewport_rect().size)
	plain_name.placeholder_text = "Tên nhân vật"
	sex.add_item("Nam",0)
	sex.add_item("Nữ",1)
	for child in [plain_name,sex,village]:
		child.custom_minimum_size.y = 48
		child.hide()
		add_child(child)
	village.fit_to_longest_item = false
	village.clip_text = true
	village.custom_minimum_size.x = 160
	plain_name.custom_minimum_size.x = 130
	sex.custom_minimum_size.x = 80
	picker.hide()
	add_child(picker)
	for i in picker.slots.size():
		picker.slots[i].button.pressed.connect(choose_slot.bind(i))
	button.custom_minimum_size = Vector2(154,48)
	add_child(button)
	button.pressed.connect(submit)

func decorate(sheet:Texture2D):
	Art.action(sign_in,sheet)

func dress(theme:Theme):
	login.theme = theme
	var paper := Panel.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login.add_child(paper)
	login.move_child(paper,0)
	login_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	login_logo.position = Vector2(-330,-526)
	login_logo.size = Vector2(660,196)
	Ink.button(sign_in,theme,"nut_chinh",Ink.cream(theme))
	Ink.field(user,theme,"tai_khoan")
	Ink.field(password,theme,"mat_khau")
	for field in [user,password]:
		field.size.y = 84
	user.position.y = -160
	password.position.y = -62
	remember.position.y = 40
	sign_in.size = Vector2(434,108)
	sign_in.position = Vector2(-217,112)
	Ink.eye(password,theme)
	offers = preload("offers.gd").new()
	login.add_child(offers)
	Ink.card(paper,theme,730 if offers.dress(theme) else 588)
	remember.dress(theme)
	frame.dress(theme)
	picker.dress(theme)
	creation.dress(theme)

func release_hidden():
	if not is_visible_in_tree():
		selection_error = {}
		skins = {}
		frame.display({},"")
		creation.release()
		clear_creation()
		picker.skin({})

func clear_creation():
	sex.select(0)
	creation.field.clear()
	plain_name.clear()

func choose_body(index:int):
	sex.select(index)
	creation.press(index)

func choose_slot(index:int):
	if op!="select" or not picker.visible:
		return
	if index<0 or index>=picker.slots.size():
		show_selection_error("Thông tin nhân vật được chọn bị lỗi.",false)
	elif not picker.select(index):
		events.append({"op":"new_role"})

func show_selection_error(message:String,allow_ok:bool):
	selection_error = {"title":"Lỗi","content":message,"ok":{} if allow_ok else null,
		"cancel":null,"welcome":false,"selection":true}

func take_selection_error() -> Dictionary:
	var result := selection_error
	selection_error = {}
	return result

func submit():
	if op=="login":
		events.append({"op":op,"user":user.text,"password":password.text,"remember":remember.visible and remember.button_pressed})
	elif op=="create":
		var selected := village.get_selected_id() if village.selected>=0 else -1
		var body := int(not creation.male_on) if creation.visible else sex.get_selected_id()
		events.append({"op":op,"nickname":nickname.text,"sex":body,"village":selected})
	elif op=="select":
		if picker.selected<0 or picker.selected>=picker.count or not picker.slots[picker.selected].assigned:
			show_selection_error("Xin hãy chọn một nhân vật.",true)
			return
		events.append({"op":op,"index":picker.selected})
	else:
		events.append({"op":op})

func prefill(fields:Dictionary):
	if fields.has("user") and fields.has("password"):
		user.text = fields.user
		Ink.blind(password,fields.password)
		# Người chơi vừa chọn tài khoản phải gõ mật khẩu, hoặc muốn thêm tài khoản: đặt con trỏ sẵn.
		if fields.password.is_empty():
			(user if fields.user.is_empty() else password).grab_focus()
	fields.clear()

func clear_credentials():
	user.clear()
	Ink.blind(password)

func await_roster(images:Dictionary) -> bool:
	if not images.get("scene"):
		return false
	skins = images
	display("roster",[])
	# The role toggles and both models are inactive before the first list.
	picker.hide()
	return true

func display(phase:String,choices:Array,options:Array=[]):
	if phase!="roster":
		selection_error = {}
	var creating := phase=="creation"
	if phase not in ["roster","creation","loading_villages"]:
		skins = {}
	frame.display(skins,phase)
	if creating:
		creation.display(skins,picker.intros,picker.sheets,sex.selected)
		picker.intros = []
		picker.sheets = []
	else:
		creation.release()
		if phase in ["guest","servers","roster","playing"]:
			clear_creation()
	button.visible = not frame.enter.visible and not creation.visible
	picker.skin(skins if phase=="roster" else {})
	for child in [plain_name,sex]:
		child.visible = creating and not creation.visible
	# The original village panel is hidden and selects the first valid option.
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
	login.visible = user.visible
	if login.visible:
		button.hide()
		sign_in.disabled = button.disabled
		sign_in.text = button.text
		if offers:
			offers.lock(sign_in.disabled)
		if OS.is_debug_build():
			print("LOGIN_VIEW ",phase)

func layout_login(view:Vector2):
	Art.layout(login,view)
	login.global_position = view/2

func drain() -> Array:
	var result := events
	events = []
	return result
