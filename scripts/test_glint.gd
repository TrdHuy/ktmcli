extends SceneTree
# Vệt sáng lướt ở ba nút Hoạt động, Phúc lợi, Quà nạp đầu (KiemTheMobile#300): chạy khi nào, dừng khi nào, và lúc nghỉ không tốn gì.
const View = preload("res://src/ui/view.gd")
const SIZE := Vector2(2340,1080)
var failures := 0
var view
var menu

class Kit:
	const CREAM := Color.WHITE
	var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	func image(_key:String) -> Texture2D: return sheet
	func symbol(_node:Button,_key:String,_extent:float): pass
	func inscribe(_node,_text,_at,_width,_points,_color): pass

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		print("FAIL ",text)

# Ba vệt cùng chạy theo lịch, hoặc cùng dừng hẳn: ẩn, không _process, không còn hẹn giờ.
func expect(on:bool,text:String,ids:=[2,3,4]):
	for id in ids:
		var glint = menu.glints[id]
		check(glint.playing==on and glint.timer.is_stopped()!=on,"%s: nút %d"%[text,id])
		check(not glint.visible and not glint.is_processing(),"%s: nút %d chưa nghỉ"%[text,id])

func settle():
	await process_frame
	await process_frame
	view.layout(SIZE)

func run():
	root.size = Vector2i(SIZE)
	view = View.new()
	root.add_child(view)
	view.startup.hide()
	menu = view.top_functions
	var session := {"phase":"playing","role":9,"name":"Test","enabled":true}
	view.show_session(session)
	await settle()
	menu.calm = false
	check(menu.glints.is_empty() and menu.buttons[4].get_child_count()==0,"bộ hình cũ: không thêm gì vào nút")
	menu.dress(Kit.new())
	check(menu.glints.keys()==[2,3,4],"đúng ba nút Quà nạp đầu, Phúc lợi, Hoạt động")
	expect(true,"bộ hình mới")
	var beats:Array = menu.glints.values().map(func(glint): return glint.beat)
	check(beats[0]!=beats[1] and beats[1]!=beats[2] and beats[0]!=beats[2],"mỗi nút một nhịp")
	check_sweep()
	await check_pauses(session)
	view.free()
	print("FAIL glint %d"%failures if failures else "PASS glint: three buttons, own beats, rest without drawing, press, calm, windows, fold, states, background and map change")
	quit(int(failures>0))

func check_sweep():
	var glint = menu.glints[4]
	var button = menu.buttons[4]
	glint.timer.stop()
	glint.timer.timeout.emit()
	check(glint.visible and glint.is_processing(),"tới giờ thì vệt chạy")
	var before:float = glint.material.get_shader_parameter("at")
	glint._process(glint.beat*glint.RUN/2)
	check(glint.material.get_shader_parameter("at")>before,"vệt đi từ trái sang phải")
	button.button_down.emit()                                # nhấn đúng lúc vệt đang chạy
	view.clicks.motion._process(0.03)
	check(button.offset_transform_enabled and button.offset_transform_scale.x<1,"nút vẫn lún")
	check(glint.visible and glint.material.shader==glint.Light and button.material and button.material!=glint.material,"vệt và hiệu ứng nhấn mỗi bên một vật liệu")
	button.button_up.emit()
	glint._process(glint.beat*glint.RUN/2+0.01)
	check(not glint.visible and not glint.is_processing(),"chạy xong thì nghỉ")
	check(is_equal_approx(glint.timer.wait_time,glint.beat*(1-glint.RUN)),"nghỉ hết nhịp")
	glint.timer.timeout.emit()
	menu.calm = true                                         # tắt giữa lúc đang chạy
	expect(false,"giảm chuyển động")
	menu.calm = false
	expect(true,"bỏ giảm chuyển động")

func check_pauses(session:Dictionary):
	for window in [view.bag,view.settings.panel,view.client_dialog]:
		window.show()
		await settle()
		expect(false,"mở %s"%window)
		window.hide()
		await settle()
		expect(true,"đóng %s"%window)
	menu.slide(false)
	menu._process(menu.DURATION)
	expect(false,"thu gọn")
	menu.slide(true)
	menu._process(menu.DURATION)
	expect(true,"mở rộng")
	menu.apply({2:1,3:3})
	expect(false,"nút ẩn hoặc bị khóa",[2,3])
	expect(true,"nút còn lại",[4])
	menu.apply({2:0,3:4})
	expect(true,"nút trở lại")
	for row in [[NOTIFICATION_APPLICATION_PAUSED,false],[NOTIFICATION_APPLICATION_RESUMED,true],[NOTIFICATION_APPLICATION_FOCUS_OUT,false],[NOTIFICATION_APPLICATION_FOCUS_IN,true]]:
		root.propagate_notification(row[0])
		expect(row[1],"app ở nền %s"%[row])
	view.show_session(session.merged({"phase":"loading_region"},true))
	expect(false,"đang qua map")
	view.show_session(session)
	expect(true,"vào map mới")
