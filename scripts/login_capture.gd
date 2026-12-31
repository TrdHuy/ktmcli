extends "role_panel_capture.gd"
# Chụp các màn trước khi vào game trong chính client với hình thật: ba thẻ đăng nhập, mã kiểm tra, chọn máy chủ, chọn và
# tạo nhân vật. Không đăng nhập và không cần máy chủ game. Chạy như role_panel_capture.gd, chỉ dùng --out và --name.
# In thêm độ tương phản của từng dòng chữ với nền thật phía sau nó, đo trên ảnh vừa chụp (KiemTheMobile#299).

var lowest := INF

func run():
	out = option("out")
	title = option("name")
	root.add_child(load("res://app/main.tscn").instantiate())
	client = root.get_child(-1).get_child(0)
	ui = client.ui.state.view
	if not await until(func(): return client.opened and ui.form.form.login.is_visible_in_tree() and ui.login_scene.texture,"màn đăng nhập"):
		return
	client.set_process(false)
	var form = ui.form.form
	var access = ui.access
	await picture("dang-nhap-trong")
	form.user.text = "nguoichoi01"
	form.password.text = "matkhau1"
	await picture("dang-nhap")
	for page in ["register","recover"]:
		access.open(page)
		await picture({"register":"dang-ky","recover":"quen-mat-khau"}[page])
	access.open("register")
	access.render({"error":"Mật khẩu phải tối thiểu 8 ký tự có chữ hoa và chữ thường"})
	await picture("dang-ky-loi")
	access.open("recover")
	access.render({"error":"Tên đăng nhập không hợp lệ!"})
	await picture("quen-mat-khau-loi")
	access.render({"page":"email","address":"ng***@example.org","seconds":90})
	await picture("ma-email")
	access.cancel()
	var rows := []
	for i in 8:
		rows.append({"id":i+1,"status":["Tốt","Bận","Đầy","Bảo trì"][i%4],"name":"Máy chủ %d"%(i+1),"message":"Mở ngày 26/12"})
	var data := {"phase":"servers","role":0,"name":"","enabled":true,"recent":1,
		"servers":[{"title":"Máy chủ đề cử","rows":rows.slice(0,2)},{"title":"Cụm 1 - 10","rows":rows}]}
	ui.show_session(data)
	await picture("may-chu-gan-day")
	ui.servers.show_group(1)
	await picture("may-chu")
	if await art():
		var choices := []
		for i in 3:
			choices.append({"name":["Nhân Vật Một","Hai","Ba"][i],"level":[180,35,1][i],"faction":[1,4,8][i],"sex":i%2,"assigned":true})
		data.merge({"phase":"roster","choices":choices},true)
		ui.show_session(data)
		await picture("chon-nhan-vat")
		client.decorate(client.Art.ROSTER)
		data.merge({"phase":"creation","options":[{"id":1,"label":"Thôn"}]},true)
		ui.show_session(data)
		await picture("tao-nhan-vat")
		form.creation.field.text = "TênNhânVật"
		await picture("tao-nhan-vat-go-ten")
	print("%s captured login screens, tương phản thấp nhất %.2f:1"%["PASS" if lowest>=4.5 else "FAIL",lowest])
	quit(0 if lowest>=4.5 else 1)

func art() -> bool:
	return await until(func():
		client.decorate(client.Art.ROSTER)
		return not ui.form.form.skins.is_empty(),"hình màn nhân vật")

# Chụp hai lần, có chữ và không chữ. Chỗ hai ảnh khác nhau là nét chữ, ảnh không chữ cho biết đúng nền phía sau.
func picture(name:String):
	ui.form.offer_remember(true)
	for i in 3:
		ui.layout(root.get_visible_rect().size,0)
		await step()
	await shoot(name)
	var full := root.get_texture().get_image()
	var rows := []
	collect(ui.layers,rows)
	for row in rows:
		blank(row.node)
	await step(2)
	await RenderingServer.frame_post_draw
	var bare := root.get_texture().get_image()
	for row in rows:
		measure(name,row,full,bare)
		for key in row.saved:
			row.node.set(key,row.saved[key])

func collect(node:Node,rows:Array):
	if node is CanvasItem and not node.is_visible_in_tree():
		return
	if (node is Label or node is Button or node is LineEdit) and node.modulate.a>0 and (node.text or node is LineEdit):
		var color:Color = node.get_theme_color("font_color")
		var saved := {"text":node.text}
		if node is LineEdit:
			saved.placeholder_text = node.placeholder_text
			if not node.text:
				color = node.get_theme_color("font_placeholder_color")
		elif node is Label:
			saved = {"visible_ratio":node.visible_ratio}
		elif node.toggle_mode and node.button_pressed:
			color = node.get_theme_color("font_pressed_color")
		rows.append({"node":node,"color":color,"saved":saved,"text":node.text if node.text else saved.placeholder_text,
			"outline":node.get_theme_constant("outline_size")})
	if node==ui.form and is_zero_approx(node.modulate.a):
		return
	for child in node.get_children():
		collect(child,rows)

static func blank(node:Control):
	if node is Label:
		node.visible_ratio = 0
		return
	node.text = ""
	if node is LineEdit:
		node.placeholder_text = ""

func measure(name:String,row:Dictionary,full:Image,bare:Image):
	var node:Control = row.node
	var box:Rect2 = root.get_final_transform()*node.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,node.size)
	var area := Rect2i(box).intersection(Rect2i(Vector2i.ZERO,full.get_size()))
	var parent := node.get_parent()
	while parent is CanvasItem:
		if parent is Control and parent.clip_contents:
			area = area.intersection(Rect2i(root.get_final_transform()*parent.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,parent.size)))
		parent = parent.get_parent()
	# Chữ có viền thì nét chữ nằm trên màu viền, không nằm trên hình.
	var edge := contrast(row.color,node.get_theme_color("font_outline_color")) if row.outline>=3 else 0.0
	var found := []
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var back := bare.get_pixel(x,y)
			if absf(full.get_pixel(x,y).get_luminance()-back.get_luminance())>0.02 or full.get_pixel(x,y)!=back and row.outline==0:
				found.append(maxf(edge,contrast(row.color,back)))
	if found.is_empty():
		return
	found.sort()
	# Bỏ 2% điểm thấp nhất: nhiễu ở viền ảnh.
	lowest = minf(lowest,found[floori(found.size()*0.02)])
	print("ĐO %s %s \"%s\" thấp nhất=%.2f giữa=%.2f viền=%d"%[title,name,row.text.left(24).replace("\n"," "),
		found[floori(found.size()*0.02)],found[floori(found.size()/2.0)],row.outline])

static func contrast(a:Color,b:Color) -> float:
	var first := light(a)
	var second := light(b)
	return (maxf(first,second)+0.05)/(minf(first,second)+0.05)

static func light(color:Color) -> float:
	var line := color.srgb_to_linear()
	return 0.2126*line.r+0.7152*line.g+0.0722*line.b
