extends "role_panel_capture.gd"
# Chụp các màn chờ trong chính client: màn mở đầu, tải gói, đọc cấu hình, tải xong và tải bản đồ. Số liệu tiến độ dựng tay.
# Chạy hai lần trên một thư mục dữ liệu: lần đầu tải gói về máy, lần sau màn mở đầu mới có hình. Chỉ dùng --out và --name.

func run():
	out = option("out")
	title = option("name")
	root.add_child(load("res://app/main.tscn").instantiate())
	client = root.get_child(-1).get_child(0)
	ui = client.ui.state.view
	client.set_process(false)
	var data := {"phase":"checking","version":"","reason":"","percent":0,"progress":{},"app":1}
	await show_step("mo-dau",data)
	var meter := {"file":"actors.zip","files":4,"complete":2,"done":31457280,"total":73400320,"percent":62,"speed":5242880}
	data.merge({"phase":"loading actors","version":"153","progress":meter},true)
	await show_step("tai-goi",data)
	if not await until(func(): return client.infra.services.library.peek().has("textures"),"gói nội dung"):
		return
	data.merge({"phase":"config","percent":45,"background":client.infra.services.library.peek().textures.get("config_back")},true)
	await show_step("doc-cau-hinh",data)
	client.set_process(true)
	if not await until(func(): return client.opened and ui.login_scene.texture,"màn đăng nhập"):
		return
	client.set_process(false)
	ui.access.hide()
	client.decorate(client.Art.ROSTER)
	ui.cover.logo = ui.form.form.skins.get("logo")
	ui.cover.report({"name":"Thạch Cổ Trấn","percent":68})
	ui.cover.show()
	await show_step("tai-ban-do",{})
	print("PASS captured startup screens")
	quit()

func show_step(name:String,data:Dictionary):
	if data:
		ui.show_update_status(data)
	ui.layout(root.get_visible_rect().size)
	await step(3)
	await shoot(name)
