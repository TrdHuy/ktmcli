extends "role_panel_capture.gd"
# Quay hiệu ứng nhấn trong chính client (KiemTheMobile#300): từng khung hình liên tiếp ở màn đăng nhập, hoặc trong game khi
# có --play. Bước thời gian cố định 1/60 giây nên video đúng tốc độ thật dù máy vẽ chậm. Chạy như role_panel_capture.gd,
# thêm --fixed-fps 60 trước "--". Ảnh ra <out>/<name>/%04d.jpg; chấm trắng trong ảnh là đầu ngón tay do bài quay vẽ thêm.
var finger := Finger.new()
var shot := 0

class Finger extends CanvasLayer:
	var board := Node2D.new()
	var at := Vector2.ZERO
	var down := false
	func _init():
		layer = 120
		add_child(board)
		board.draw.connect(func():
			board.draw_circle(at,17,Color(1,1,1,0.5 if down else 0.22))
			board.draw_arc(at,17,0,TAU,40,Color(0,0,0,0.6),2,true))
	func place(point:Vector2,held:bool):
		at = point
		down = held
		board.queue_redraw()

func run():
	if "--play" in OS.get_cmdline_user_args():
		if not await enter():
			return
		await until(func(): return not client.game.world.field.state.outfit.is_empty(),"hình nhân vật")
		await step(90)
	else:
		out = option("out")
		title = option("name")
		root.add_child(load("res://app/main.tscn").instantiate())
		client = root.get_child(-1).get_child(0)
		ui = client.ui.state.view
		if not await until(func(): return client.opened and ui.form.form.login.is_visible_in_tree() and ui.login_scene.texture,"màn đăng nhập"):
			return
	root.add_child(finger)
	DirAccess.make_dir_recursive_absolute(out.path_join(title))
	if "--play" in OS.get_cmdline_user_args():
		await play()
	else:
		await login()
	print("PASS captured ",shot," frames")
	quit()

func login():
	var access = ui.access
	finger.place(spot(ui.form.form.user)+Vector2(180,-60),false)
	await film(12)
	await tap(access.links.get_child(1))
	await tap(access.links.get_child(2))
	await tap(access.links.get_child(0))
	await tap(ui.form.form.sign_in)

func play():
	finger.place(root.get_visible_rect().size*0.6,false)
	await film(8)
	await tap(ui.bottom.toggle)
	await film(20)
	await tap(ui.bottom.bag)
	if ui.bag.visible:
		await tap(ui.bag.close)
	await tap(ui.profile.launch)
	if ui.profile.panel.visible and ui.profile.get("window"):
		await tap(ui.profile.window.tab_button("details"))
		await tap(ui.profile.window.tab_button("titles"))

func spot(control:Control) -> Vector2:
	return control.get_global_transform_with_canvas()*(control.size/2)

func tap(control:Control,hold:=9):
	var goal := spot(control)
	var from := finger.at
	for i in 14:
		finger.place(from.lerp(goal,smoothstep(0,1,(i+1)/14.0)),false)
		await film(1)
	await film(4)
	touch(goal,true)
	finger.place(goal,true)
	await film(hold)
	touch(goal,false)
	finger.place(goal,false)
	await film(26)

func touch(point:Vector2,down:bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = root.get_final_transform()*point
	event.global_position = event.position
	Input.parse_input_event(event)

func film(count:int):
	for i in count:
		await step()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join(title).path_join("%04d.jpg"%shot),0.92)
		shot += 1
