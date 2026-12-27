extends SceneTree
# Bảng cộng điểm tiềm năng trên khung dựng từ prefab (KiemTheMobile#302).
const Window_ = preload("res://src/ui/allocation_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Panel_ = preload("res://src/ui/allocation.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR allocation window: "+label)

static func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	made.put("Overlay",{"rect":[0,0,2230,1080],"anchor":[0,0,1,1],"image":{"color":[0,0,0,0.2]}})
	made.picture("Frame",[770,193,689,694],{"anchor":[0.5,0.5,0.5,0.5]})
	made.put("Frame/Base Attributes Box",{"rect":[30,221,629,360]})
	for i in 4:
		made.put(Window_.VALUES[i].get_base_dir().get_base_dir(),{"rect":[80,75*i,470,60]})
		made.button(Window_.LESS[i],[110,0,60,60])
		made.put(Window_.VALUES[i].get_base_dir(),{"rect":[190,0,200,60]})
		made.words(Window_.VALUES[i],[0,0,200,60])
		made.button(Window_.MORE[i],[410,0,60,60])
	made.words(Window_.LEFT)
	made.button(Window_.ACCEPT,[103,598,220,65])
	made.button(Window_.RESET,[361,598,220,65])
	made.button(Window_.CLOSE,[589,0,100,100])
	return made.layout(without)

func opened(layout:Dictionary) -> Control:
	var ui := Panel_.new()
	root.add_child(ui)
	ui.dress(layout)
	ui.layout(Vector2(root.size))
	ui.stats = {1:45,13:14,14:15,15:16,16:17}
	return ui

func numbers(ui) -> Array:
	return (Window_.VALUES+[Window_.LEFT]).map(func(path): return ui.window.at(path).text)

func locked(ui,path:String) -> bool:
	var plain:bool = ui.window.at(path).texture.region==Rect2(0,0,8,8)
	check(plain==ui.window.press(path).disabled,"hình của %s theo trạng thái nút"%path)
	return plain

# Gói cũ hoặc thiếu node: bảng vẽ bằng code còn nguyên, bấm được.
func old_pack():
	for layout in [{},plan(Window_.LESS[1]),plan(Window_.LEFT),plan(Window_.RESET)]:
		var ui = opened(layout)
		ui.open()
		check(ui.window==null and ui.size==Vector2(638,465) and ui.position==(Vector2(root.size)-ui.size)/2,"bảng cũ")
		check(ui.remaining.is_visible_in_tree() and ui.remaining.text.ends_with("45"),"chữ của bảng cũ")
		await Fixture.tap(root,ui.rows[0][2])
		check(ui.delta==[1,0,0,0] and ui.rows[0][0].text.contains("15 (+1)"),"cộng ở bảng cũ")
		ui.free()

func points():
	var ui = opened(plan())
	var window = ui.window
	check(window!=null and not ui.visible,"dựng khung mới, chưa mở")
	ui.open()
	check(ui.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.remaining.visible,"phủ cả màn hình, ẩn chữ cũ")
	check(numbers(ui)==["14","15","16","17","45"],"số %s"%[numbers(ui)])
	for path in Window_.LESS+[Window_.ACCEPT,Window_.RESET]:
		check(locked(ui,path),"chưa cộng thì khóa "+path)
	for path in Window_.MORE:
		check(not locked(ui,path),"còn điểm thì cộng được "+path)
	for i in 4:
		await Fixture.tap(root,window.press(Window_.MORE[i]))
		check(ui.delta[i]==1 and not locked(ui,Window_.LESS[i]),"nút cộng %d"%i)
	check(numbers(ui)==["15","16","17","18","41"] and not locked(ui,Window_.ACCEPT) and not locked(ui,Window_.RESET),"sau khi cộng %s"%[numbers(ui)])
	await Fixture.tap(root,window.press(Window_.LESS[1]))
	check(ui.delta==[1,0,1,1] and locked(ui,Window_.LESS[1]),"nút trừ")
	# Hỏi lại trước khi gửi; từ chối thì giữ nguyên, đồng ý mới gửi theo thứ tự Sức, Nội, Thân, Ngoại.
	await Fixture.tap(root,window.press(Window_.ACCEPT))
	check(ui.popup.dialog.visible and ui.events.is_empty() and locked(ui,Window_.MORE[0]),"hỏi trước khi lưu")
	ui.popup.dialog.cancel.pressed.emit()
	check(ui.events.is_empty() and ui.delta==[1,0,1,1] and not locked(ui,Window_.MORE[0]),"không lưu")
	await Fixture.tap(root,window.press(Window_.ACCEPT))
	ui.popup.dialog.accept.pressed.emit()
	check(ui.events==[{"op":"attributes","points":[1,1,0,1]}],"gửi %s"%[ui.events])
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(ui.visible and ui.popup.dialog.visible,"đóng khi chưa lưu thì hỏi")
	ui.popup.dialog.accept.pressed.emit()
	check(not ui.visible,"đồng ý đóng")
	ui.open()
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(not ui.visible,"chưa cộng gì thì đóng luôn")
	ui.open()
	ui.change(0,45)
	check(numbers(ui)==["59","15","16","17","0"] and locked(ui,Window_.MORE[3]),"hết điểm")
	await Fixture.tap(root,window.press(Window_.RESET))
	ui.popup.dialog.accept.pressed.emit()
	check(numbers(ui)==["14","15","16","17","0"],"làm mới như Unity %s"%[numbers(ui)])
	ui.free()

# Giữ nút thì điểm chạy liên tục như bảng cũ.
func hold():
	var ui = opened(plan())
	ui.open()
	var button:Button = ui.window.press(Window_.MORE[2])
	button.button_down.emit()
	ui._process(0.2)
	ui._process(0.05)
	check(ui.delta[2]==2,"giữ nút %s"%[ui.delta])
	button.button_up.emit()
	check(not ui.is_processing(),"thả nút")
	ui.free()

func watching():
	var ui = opened(plan())
	ui.read_only()
	ui.open()
	check(numbers(ui)==["14","15","16","17","45"],"người xem thấy số")
	for path in Window_.LESS+Window_.MORE+[Window_.ACCEPT,Window_.RESET]:
		check(not ui.window.at(path).is_visible_in_tree(),"ẩn "+path)
	await Fixture.tap(root,ui.window.press(Window_.CLOSE))
	check(not ui.visible,"người xem đóng được")
	ui.free()

func screens():
	var ui = opened(plan())
	ui.open()
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1560,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		for path in ["Frame",Window_.CLOSE,Window_.ACCEPT,Window_.RESET]:
			check(Rect2(Vector2.ZERO,screen).encloses(ui.window.at(path).get_global_rect()),"%s nằm trong %s"%[path,screen])
	ui.free()

func real_pack():
	var layout := Fixture.real("role_points")
	if layout.is_empty():
		print("SKIP real role_points layout")
		return
	var window := Window_.new()
	check(window.build(layout),"prefab thật còn đủ node")
	window.free()
	print("PASS real role_points layout")

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	await old_pack()
	await points()
	await hold()
	await watching()
	await screens()
	real_pack()
	if failures==0:
		print("PASS allocation window: old packs, add and subtract, confirmations, hold, spectator and screen sizes")
	quit(failures)
