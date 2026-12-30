extends "contract/access.gd"

const Art = preload("controls.gd")
const Ink = preload("ink.gd")
const PICTURES := {"user":"tai_khoan","password":"mat_khau","repeat_password":"mat_khau","email":"email","phone":"dien_thoai","answer":"mat_khau"}
const TABS := ["login","register","recover"]
const SHADE := Color("0e161fe0")
const REGISTRATION := ["user","password","repeat_password","email","phone"]
var sheet:Texture2D
var paper:Panel                                              # khung giấy sau các ô, chỉ có khi dùng bộ Thủy Mặc
var modal := ColorRect.new()
var panel := Control.new()
var links := Control.new()
var title := Label.new()
var feedback := Label.new()
var submit := Button.new()
var close := Button.new()
var refresh := Button.new()
const WRONG := Color("a02a25")                              # chữ báo lỗi trên giấy
const ChallengeTime = preload("challenge_time.gd")
var glyphs := preload("challenge_art.gd").new()
var scroll := ScrollContainer.new()
var stack := Control.new()
var entries := {}
var mode := ""
var active_tab := "login"
var seconds := 0.0
var events := []
var busy := false

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(modal)
	modal.hide()
	modal.add_child(panel)
	panel.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.add_child(stack)
	panel.add_child(glyphs)
	for key in REGISTRATION+["answer"]:
		var input := LineEdit.new()
		input.placeholder_text = {"user":"Tên tài khoản","email":"Email","phone":"SĐT","password":"Mật khẩu","repeat_password":"Nhập lại mật khẩu","answer":"Mã xác nhận"}[key]
		input.secret = key in ["password","repeat_password"]
		if input.secret:
			input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
		elif key=="email":
			input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
		elif key=="phone":
			input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		stack.add_child(input)
		Art.field(input)
		entries[key] = input
	for node in [title,feedback,close,refresh,submit]:
		panel.add_child(node)
	for label in [title,feedback]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size",31)
	title.position = Vector2(-420,-300)
	title.size = Vector2(840,152)
	feedback.add_theme_color_override("font_color",Color("f8c575"))
	feedback.position = Vector2(-530,378)
	feedback.size = Vector2(1060,116)
	close.text = "Đóng"
	close.position = Vector2(-320,210)
	refresh.text = "Đổi mã"
	refresh.position = Vector2(-110,210)
	for button in [close,refresh]:
		button.size = Vector2(200,76)
		button.add_theme_font_size_override("font_size",30)
	close.pressed.connect(cancel)
	refresh.pressed.connect(request.bind("refresh"))
	submit.pressed.connect(confirm)
	add_child(links)
	links.mouse_filter = MOUSE_FILTER_IGNORE
	for i in TABS.size():
		var link := Button.new()
		link.text = ["Đăng nhập","Đăng ký","Quên mật khẩu"][i]
		link.position = Vector2(-643,[-172.5,-45,83.8][i])
		link.size = Vector2(300,101)
		link.add_theme_font_size_override("font_size",34)
		link.pressed.connect(open.bind(TABS[i]))
		links.add_child(link)
	decorate(null,null)

func decorate(texture:Texture2D,letters:Texture2D) -> void:
	sheet = texture
	glyphs.sheet = letters
	Art.action(submit,sheet)
	if theme and not paper:
		dress()
	select_tab(active_tab)

func dress():
	paper = Panel.new()
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel",Ink.box(theme,"khung_hop_thoai"))
	panel.add_child(paper)
	panel.move_child(paper,0)
	Ink.button(submit,theme,"nut_chinh",Ink.cream(theme))
	for button in [close,refresh]:
		Ink.button(button,theme,"nut_phu",Ink.ink(theme))
	for key in entries:
		Ink.field(entries[key],theme,PICTURES[key])
		if key!="answer":
			entries[key].size.y = 84
	for key in ["password","repeat_password"]:
		Ink.eye(entries[key],theme)
	for i in 2:
		var tab:Button = links.get_child(i)
		tab.position = Vector2(-304+306*i,-254)
		tab.size = Vector2(302,72)
		tab.add_theme_font_size_override("font_size",35)
	var forgot:Button = links.get_child(2)
	forgot.text = "Quên mật khẩu?"
	forgot.add_theme_font_size_override("font_size",34)
	forgot.size = Vector2(270,50)
	forgot.position = Vector2(44,40)
	Ink.link(forgot,theme)

func select_tab(page:String):
	active_tab = page
	for i in TABS.size():
		var button:Button = links.get_child(i)
		var active:bool = TABS[i]==page
		if paper:
			if i==2:
				button.visible = page=="login"               # nằm cạnh ô ghi nhớ của thẻ Đăng nhập
			else:
				Ink.top_tab(button,theme,active)
			continue
		Art.skin(button,sheet,Rect2(722 if active else 488,0,232,78))
		button.add_theme_color_override("font_color",Color.GOLD if active else Color.WHITE)

func covering() -> bool:
	return modal.visible

func layout(view:Vector2) -> void:
	size = view
	modal.size = view
	Art.layout(panel,view)
	Art.layout(links,view)

func open(page:String):
	if busy or (page=="login" and not mode):
		return
	if page=="login":
		cancel()
		return
	if active_tab!=page or mode=="replace":
		if mode:
			cancel()
		select_tab(page)
	modal.show()
	render({"page":page})

func set_busy(value:bool) -> void:
	busy = value
	for button in [submit,refresh,close]+links.get_children():
		button.disabled = value
	for input in entries.values():
		input.editable = not value

func drain() -> Array:
	var result := events
	events = []
	return result

func confirm():
	request(mode)

func request(action:String):
	if busy or mode.is_empty():
		return
	var fields := {}
	var required:Array = {"register":REGISTRATION,"recover":["user","email"],
		"replace":["user","email","password","repeat_password"],
		"local":["answer"],"email":["answer"]}.get(action,[])
	for key in required:
		fields[key] = entries[key].text
	events.append({"op":"access","action":action,"fields":fields})

func cancel():
	if busy:
		return
	modal.hide()
	links.show()
	select_tab("login")
	for entry in entries.values():
		entry.clear()
	for key in ["password","repeat_password"]:
		Ink.blind(entries[key])
	seconds = 0
	glyphs.clear()
	mode = ""
	events.append({"op":"access","action":"cancel","fields":{}})

func render(result:Dictionary) -> void:
	feedback.text = "" if result.has("dialog") else result.get("error","")
	feedback.add_theme_stylebox_override("normal",(Ink.box(theme,"khung_menu") if paper else Art.plate()) if feedback.text and not card(result.get("back",result.get("page",mode))) else StyleBoxEmpty.new())
	if not result.has("page"):
		return
	var refreshing:bool = mode=="local" and result.page=="local"
	mode = result.get("back",result.page)
	var challenge := mode in ["local","email","done"]
	links.visible = not challenge
	# Ba thẻ dùng chung hình nền đăng nhập như Unity. Trang mã kiểm tra có chữ đặt thẳng trên nền nên tối lại.
	modal.color = SHADE if challenge else Color.TRANSPARENT
	title.visible = challenge
	title.text = {"local":"Kiểm tra BOT!\nHãy nhập mã captchar được gửi đến!",
		"email":"Xác thực tài khoản\nHãy nhập mã captchar được gửi đến "+str(result.get("address",""))+"!",
		"done":result.get("message","")}.get(mode,"")
	close.visible = challenge
	refresh.visible = mode=="local"
	submit.visible = mode!="done"
	submit.text = {"register":"Đăng ký","recover":"Gửi","replace":"Cập nhật"}.get(mode,"Xác nhận")
	submit.position = Vector2(100,210) if challenge else Vector2(-205,261 if mode=="register" else 86)
	submit.add_theme_font_size_override("font_size",28 if challenge else 50)
	submit.size = Vector2(300,76) if challenge else Vector2(410,110)
	if not refreshing:
		entries.answer.clear()
	if result.page in ["done","replace"]:
		for key in ["password","repeat_password"]:
			entries[key].clear()
	var shown:Array = {"register":REGISTRATION,"recover":["user","email"],"replace":["password","repeat_password"],
		"local":["answer"],"email":["answer"],"done":[]}[mode]
	if paper:
		paper.visible = not challenge
		paper.position = Vector2(-382,-292)
		paper.size = Vector2(764,806 if mode=="register" else 580)
		if not challenge:
			submit.size = Vector2(434,108)
			submit.position = Vector2(-217,376 if mode=="register" else 146)
	scroll.visible = not shown.is_empty()
	scroll.position = Vector2(-314,34 if challenge else (-169 if mode=="register" else -243))
	scroll.size = Vector2(660,110 if challenge else (405 if mode=="register" else 240))
	scroll.scroll_vertical = 0
	var stride := 96 if paper else 124
	stack.custom_minimum_size = Vector2(628,maxi(0,stride*shown.size()-(12 if paper else 25)))
	if paper and not challenge:                              # đủ chỗ cho mọi ô, không phải cuộn
		scroll.position.y = -160 if mode=="register" else -100
		scroll.size.y = stack.custom_minimum_size.y
		title.visible = mode!="register"
		title.text = {"recover":"Quên mật khẩu","replace":"Đặt mật khẩu mới"}.get(mode,"")
	if paper:
		place_words()
	for key in entries:
		entries[key].visible = key in shown
		if entries[key].visible:
			entries[key].position = Vector2(0,stride*shown.find(key))
			stack.move_child(entries[key],shown.find(key))
	if mode=="local":
		glyphs.draw_code(result)
	else:
		glyphs.clear()
	seconds = result.get("seconds",0)
	if seconds>0:
		submit.text = "Xác nhận "+ChallengeTime.display(seconds)
	if OS.is_debug_build():
		print("ACCOUNT_FORM ",mode)

# Đang ở thẻ giấy, không phải trang mã kiểm tra.
func card(page:String) -> bool:
	return paper!=null and page in ["register","recover","replace"]

# Trên thẻ giấy, tiêu đề nằm dưới hai thẻ ngang và câu báo lỗi nằm giữa ô cuối với nút. Trang mã kiểm tra giữ chỗ cũ.
func place_words():
	var on_card := card(mode)
	title.position = Vector2(-314,-168) if on_card else Vector2(-420,-300)
	title.size = Vector2(628,60) if on_card else Vector2(840,152)
	feedback.position = Vector2(-314,scroll.position.y+scroll.size.y) if on_card else Vector2(-530,378)
	feedback.size = Vector2(628,submit.position.y-feedback.position.y) if on_card else Vector2(1060,116)
	title.add_theme_font_size_override("font_size",37)
	title.add_theme_color_override("font_color",Ink.ink(theme) if on_card else Color.WHITE)
	feedback.add_theme_font_size_override("font_size",27 if on_card else 37)
	feedback.add_theme_color_override("font_color",WRONG if on_card else Color("f8c575"))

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
		submit.text = "Xác nhận "+ChallengeTime.display(seconds)
