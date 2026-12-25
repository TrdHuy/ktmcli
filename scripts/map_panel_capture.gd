extends "role_panel_capture.gd"
# Chụp bảng Bản Đồ trong chính client. Chạy như role_panel_capture.gd, nguồn nội dung cần có thêm gói regions.
# Có --keyboard=<phần màn hình bị che, ví dụ 0.5> thì chụp thêm lúc mở bàn phím, phần bị che tô xám.

func run():
	if not await enter():
		return
	var ui = main.ui.local_map
	ui.dress(layout_of("local_map"))
	ui.layout(root.get_visible_rect().size)
	main.open_local_map()
	if not await until(func(): return ui.visible and ui.art!=null,"hình bản đồ"):
		return
	await step(20)
	if ui.window:
		await click(ui.quick.column.get_child(0))
	await shoot("ban-do")
	if option("keyboard"):
		await typing(ui,float(option("keyboard")))
	if ui.window:
		for pair in [[1,"the-gioi"],[2,"lanh-tho"],[3,"lien-may-chu"]]:
			await click(ui.window.tab_button(pair[0]))
			world(ui)
			if not await until(func(): return ui.world_map.visible and ui.window.at(ui.window.PAGES[pair[0]]).visible,pair[1]):
				return
			await step(20)
			await shoot(pair[1])
	else:
		await click(ui.toggle)
		world(ui)
		if not await until(func(): return ui.world_map.visible,"bản đồ thế giới"):
			return
		await step(20)
		await shoot("the-gioi")
	print("PASS captured map panel")
	quit()

# Client bỏ qua lệnh mở bản đồ thế giới ở chế độ xem, nên gọi thẳng bước tải hình.
func world(ui):
	if not ui.world_map.visible:
		main.open_world_tab(ui.revision)

# Máy này không có bàn phím ảo nên báo chiều cao giả, đúng chỗ client hỏi hệ điều hành.
func typing(ui,share:float):
	var cover := ColorRect.new()
	cover.color = Color("30363c")
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := root.get_visible_rect().size
	cover.position = Vector2(0,view.y*(1-share))
	cover.size = Vector2(view.x,view.y*share)
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(cover)
	root.add_child(layer)
	var lift = main.ui.get("keyboard")
	if lift and not "--old" in OS.get_cmdline_user_args():
		lift.pretend = view.y*share
	await click(ui.x_input)
	await step(20)
	await shoot("ban-phim")
	if lift:
		lift.pretend = 0
	layer.queue_free()
	root.gui_release_focus()
	await step(40)
