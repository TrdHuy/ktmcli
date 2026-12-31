extends SceneTree
# Tiếng, rung và hiệu ứng nhấn của mọi nút, hiệu ứng mở đóng cửa sổ (KiemTheMobile#300, #416), chạm qua đúng đường của client.
const Kit = preload("res://src/ui/kit.gd")
const Table = preload("res://src/ui/motion_table.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const SOUNDS := ["jade_click","paper_touch","antique_metal","wooden_knock","silk_whoosh"]
var failures := 0
var ui

class Ink:
	func bytes(_entry:String) -> PackedByteArray:
		var picture := Image.create(128,128,false,Image.FORMAT_RGBA8)
		picture.fill(Color.RED)
		return picture.save_webp_to_buffer()

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		print("FAIL ",text)

func send(point:Vector2,down:bool,finger:=0,canceled:=false):
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform()*point
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func slide(point:Vector2,by:Vector2):
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform()*point
	event.relative = root.get_final_transform().basis_xform(by)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

static func centre(node:Control) -> Vector2:
	return node.get_global_transform_with_canvas()*(node.size/2)

static func size_of(node:Control) -> float:
	return node.offset_transform_scale.x if node.offset_transform_enabled else 1.0

func add(parent:Node,at:Vector2) -> Button:
	var button := Button.new()
	button.position = at
	button.custom_minimum_size = Vector2(180,60)
	parent.add_child(button)
	return button

# Tự bước hiệu ứng để máy chậm không nhảy qua đỉnh nảy.
func step(milliseconds:float):
	for i in ceili(milliseconds*0.06):
		if ui.clicks.motion.chay:
			ui.clicks.motion._process(1.0/60)

# Cỡ lớn nhất của nút từ lúc này tới khi về yên.
func peak(button:BaseButton) -> float:
	var node:Control = ui.clicks.shown(button)
	var most := size_of(node)
	while ui.clicks.motion.chay:
		ui.clicks.motion._process(1.0/60)
		most = maxf(most,size_of(node))
	check(size_of(node)==1 and node.offset_transform_scale==Vector2.ONE and node.material==null and ui.clicks.motion.kho.size()==8,"nút không về như cũ")
	return most

# Các tiếng báo ra từ lúc này, kể cả tiếng chờ xem cửa sổ có đóng không.
func heard() -> Array:
	for i in ui.clicks.PATIENCE:
		await process_frame
	return Array(ui.clicks.take())

func run():
	root.size = Vector2i(2340,1080)
	ui = load("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.startup.hide()
	ui.clicks.follow(ui.layers)
	var names := {}
	for sound in SOUNDS:
		names[sound] = {}
	ui.clicks.dress(Kit.new({"am":names}))                   # gói chưa có vệt mực
	check(ui.clicks.voices==names and ui.clicks.grain.get_width()==1 and ui.clicks.spots.size()==2,"mở bộ hình: sai bảng âm, vệt mực hoặc không vẽ sẵn")
	ui.clicks.cool()
	check("chuyen-dong" in Pack.EXTRAS,"gói chuyển động phải được tải")
	var kit := Kit.new({"am":names,"chuyen-dong":{"vet_muc":{"pack":Ink.new(),"rong":128,"cao":128}}})
	ui.clicks.dress(kit)
	kit.settle(["chuyen-dong/vet_muc"])
	check(ui.clicks.grain.get_width()==128 and ui.clicks.motion.khuon.get_shader_parameter("vet")==ui.clicks.grain,"có gói mà chưa dùng vệt mực")
	ui.clicks.cool()
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.layers.add_static(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await check_tap(page)
	await check_stopped(page)
	await check_refusal(page)
	await check_swipe(page)
	await check_kinds(page)
	await check_calm(page)
	await check_glow()
	await check_own_buttons()
	await check_windows(page)
	ui.free()
	print("FAIL press effect %d"%failures if failures else "PASS press effect: tap, bounce, second finger, drag out, disabled, hidden, freed, swipe, kinds, calm, glow, windows, bag close and action buttons")
	quit(int(failures>0))

func check_tap(page:Control):
	var button := add(page,Vector2(300,200))
	var other := add(page,Vector2(700,200))
	await process_frame
	var area := button.get_global_rect()
	var count := [0]
	button.pressed.connect(func(): count[0] += 1)
	for finger in 2:
		if finger==1:
			send(centre(other),true)
			step(100)
			check(ui.clicks.take()==PackedStringArray(["jade_click"]) and ui.clicks.take_buzz()==12,"ngón kia không kêu hoặc không rung")
		send(centre(button),true,finger)
		check(ui.clicks.take()==PackedStringArray(["jade_click"]),"ngón %d: không kêu ngay lúc chạm"%finger)
		check(ui.clicks.take_buzz()==12 and ui.clicks.take_buzz()==0,"ngón %d: không rung đúng một lần"%finger)
		step(100)
		check(size_of(button)<0.96 and size_of(button)>0.94,"ngón %d: chạm xuống không co 4–6%%"%finger)
		check(button.material and button.material.get_shader_parameter("cham").distance_to(centre(button))<1,"ngón %d: vệt loang sai chỗ chạm"%finger)
		check(button.get_global_rect()==area and button.scale==Vector2.ONE,"bố cục bị lệch khi nhấn")
		send(centre(button),false,finger)
		check(count[0]==finger+1,"ngón %d: cú bấm không tới ngay lúc nhả"%finger)
		if finger==1:
			step(100)
			check(size_of(other)<1,"nhả ngón này làm mất hiệu ứng của ngón kia")
			send(centre(other),false)
		check(peak(button)>1.005,"ngón %d: nhả ra không nảy"%finger)
		check(await heard()==[] and ui.clicks.take_buzz()==0,"ngón %d: nhả ra còn kêu hoặc rung lần nữa"%finger)
	# Bấm dồn: nhịp nảy của lần trước không được kéo nút ra khi ngón tay đang giữ. Không tạo node hay vật liệu nào.
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i in 20:
		send(centre(button),true)
		step(20)
		send(centre(button),false)
		step(20)
	check(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)==nodes and ui.clicks.motion.kho.size()==7,"bấm dồn thì tạo thêm node hoặc giữ nhiều vật liệu")
	send(centre(button),true)
	step(300)
	check(size_of(button)<0.96,"bấm dồn thì nút bật ra khi còn giữ")
	send(centre(button),false)
	peak(button)
	ui.clicks.take()
	ui.clicks.take_buzz()
	button.pressed.emit()
	check(await heard()==[] and ui.clicks.take_buzz()==0,"code tự phát `pressed` mà vẫn kêu hoặc rung")
	# Bấm bằng phím: có tiếng, không rung.
	button.grab_focus()
	for down in [true,false]:
		var submit := InputEventAction.new()
		submit.action = "ui_accept"
		submit.pressed = down
		root.push_input(submit,true)
	check(await heard()==["jade_click"] and ui.clicks.take_buzz()==0,"bấm bằng phím mà rung hoặc không kêu")
	# Hai bản nội dung: chưa có gói âm thì mọi nút vẫn kêu tiếng cũ, và nút mờ, cửa sổ thì im.
	var voices:Dictionary = ui.clicks.voices
	ui.clicks.voices = {}
	send(centre(button),true)
	send(centre(button),false)
	button.disabled = true
	send(centre(button),true)
	send(centre(button),false)
	check(await heard()==["click"],"chưa có gói âm mà không kêu đúng một tiếng cũ")
	ui.clicks.voices = voices
	peak(button)
	ui.clicks.take_buzz()
	button.free()
	other.free()

# Cú bấm không thành: nút về cỡ thật, không nảy, không kêu thêm. Tiếng lúc chạm thì đã kêu rồi.
func check_stopped(page:Control):
	for way in ["kéo ra ngoài","hủy chạm","ẩn nút","khóa nút","xóa nút"]:
		var button := add(page,Vector2(300,200))
		await process_frame
		var point := centre(button)
		send(point,true)
		step(100)
		check(size_of(button)<1 and ui.clicks.take()==PackedStringArray(["jade_click"]),"%s: sai hiệu ứng lúc chạm"%way)
		match way:
			"kéo ra ngoài": slide(point+Vector2(0,200),Vector2(0,200))
			"ẩn nút": button.hide()
			"khóa nút": button.disabled = true
			"xóa nút": button.free()
		if way not in ["hủy chạm","xóa nút"]:
			check(peak(button)<=1,"%s: vẫn nảy"%way)
		send(point+Vector2(0,200 if way=="kéo ra ngoài" else 0),false,0,way=="hủy chạm")
		if way!="xóa nút":
			check(peak(button)<=1,"%s: vẫn nảy"%way)
			button.free()
		else:
			step(500)
			check(ui.clicks.motion.kho.size()==8,"xóa nút thì mất vật liệu")
		check(await heard()==[] and ui.clicks.held.is_empty(),"%s: vẫn kêu hoặc còn giữ nút"%way)
	ui.clicks.take_buzz()

func check_refusal(page:Control):
	var button := add(page,Vector2(300,200))
	button.disabled = true
	await process_frame
	for finger in 2:
		if finger==1:
			send(Vector2(1500,800),true)
		send(centre(button),true,finger)
		step(50)
		check(size_of(button)<=1 and button.offset_transform_position.x!=0 and button.material,"ngón %d: nút mờ không lắc"%finger)
		send(centre(button),false,finger)
		send(Vector2(1500,800),false)
		peak(button)
		check(button.offset_transform_position==Vector2.ZERO and await heard()==["wooden_knock"] and ui.clicks.take_buzz()==0,"ngón %d, nút mờ: sai tiếng hoặc có rung"%finger)
	button.free()

func check_swipe(page:Control):
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(300,100)
	scroll.size = Vector2(300,200)
	page.add_child(scroll)
	var rows := VBoxContainer.new()
	scroll.add_child(rows)
	var list := []
	for i in 12:
		list.append(add(rows,Vector2.ZERO))
	list[2].disabled = true
	await process_frame
	await process_frame
	for row in [1,2]:
		scroll.scroll_vertical = 0
		await process_frame
		var point := centre(list[row])
		send(point,true)
		step(50)
		check(size_of(list[row])<1 or list[row].disabled,"nút trong danh sách không phản hồi khi chạm")
		for i in 12:
			slide(point-Vector2(0,5*(i+1)),Vector2(0,-5))
			await process_frame
		check(scroll.scroll_vertical>0 and peak(list[row])<=1,"vuốt danh sách mà nút còn co hoặc nảy")
		send(point-Vector2(0,60),false)
		check(peak(list[row])<=1 and await heard()==[],"vuốt xong nút nảy hoặc kêu")
	scroll.scroll_vertical = 0
	await process_frame
	for row in [1,2]:
		send(centre(list[row]),true)
		check(ui.clicks.take().is_empty(),"nút trong danh sách kêu trước khi biết là bấm hay vuốt")
		send(centre(list[row]),false)
		check(await heard()==[["jade_click"],["wooden_knock"]][row-1],"bấm nút trong danh sách: sai tiếng")
		peak(list[row])
	scroll.free()
	ui.clicks.take_buzz()

# Loại nút theo hình đang mặc, không có thì theo cách nút hoạt động.
func check_kinds(page:Control):
	for key in Table.PIECES:
		check(Table.TABLE.nut.has(Table.PLAIN.merged(Table.PIECES[key],true).loai),"loại nút lạ ở "+key)
	var button := add(page,Vector2(300,200))
	await process_frame
	for row in [["chung/nut_chinh",["jade_click"],[]],["chung/tab_ngang",["paper_touch"],[]],["chung/o_thuong",["antique_metal"],[]],
			["chung/nut_dong",[],["jade_click"]],["chung/nut_phu",[],["paper_touch"]],["bat tat",["antique_metal"],[]],["nhom",["paper_touch"],[]]]:
		for name in Table.PLAIN:
			button.remove_meta(name)
		Table.mark(button,row[0])
		button.toggle_mode = row[0] in ["bat tat","nhom"]
		button.button_group = ButtonGroup.new() if row[0]=="nhom" else null
		send(centre(button),true)
		check(Array(ui.clicks.take())==row[1],"%s: sai tiếng lúc chạm"%row[0])
		send(centre(button),false)
		check(await heard()==row[2],"%s: sai tiếng lúc bấm xong"%row[0])
		peak(button)
	button.free()
	# Nút trong suốt đặt trên hình: hình nhúc nhích, con của hình cùng đổi màu rồi trả lại như cũ.
	var picture := Panel.new()
	page.add_child(picture)
	picture.position = Vector2(300,200)
	picture.size = Vector2(120,120)
	var glyph := Label.new()
	picture.add_child(glyph)
	var clear := Button.new()
	clear.flat = true
	picture.add_child(clear)
	clear.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clear.set_meta("picture",picture)
	Table.mark(picture,"chung/nut_dong")
	picture.set_meta("vung",Vector2(60,0))
	await process_frame
	send(centre(clear),true)
	step(100)
	check(size_of(picture)<1 and size_of(clear)==1 and picture.material and glyph.use_parent_material,"hình của nút không nhúc nhích")
	check(picture.material.get_shader_parameter("o")==Vector4(330,230,60,60) and picture.material.get_shader_parameter("bo")==30.0,"viền sáng không ôm theo hình nhỏ trong nút")
	send(centre(clear),false)
	peak(clear)
	check(not glyph.use_parent_material,"con của hình không về như cũ")
	picture.free()
	await heard()
	ui.clicks.take_buzz()

# Giảm chuyển động: không co, nảy, lắc, loang; vẫn đổi màu và kêu.
func check_calm(page:Control):
	ui.clicks.calm(true)
	var button := add(page,Vector2(300,200))
	await process_frame
	send(centre(button),true)
	step(100)
	check(size_of(button)==1 and button.material and button.material.get_shader_parameter("giu")>0 and button.material.get_shader_parameter("loang")==1.0,"giảm chuyển động mà nút vẫn co, hoặc không đổi màu")
	send(centre(button),false)
	check(peak(button)==1 and await heard()==["jade_click"] and ui.clicks.take_buzz()==12,"giảm chuyển động mà nút vẫn nảy, hoặc mất tiếng, mất rung")
	button.disabled = true
	send(centre(button),true)
	step(50)
	check(button.offset_transform_position==Vector2.ZERO and button.material,"giảm chuyển động mà nút mờ vẫn lắc")
	send(centre(button),false)
	peak(button)
	check(await heard()==["wooden_knock"],"giảm chuyển động mà nút mờ im")
	button.free()
	ui.clicks.calm(false)

# Khóa di chuyển đang bật thì có viền sáng, đi theo nút, tắt thì về như cũ.
func check_glow():
	var button:Button = ui.bottom.lock_move
	ui.bottom.lit.connect(ui.clicks.glow)
	ui.bottom.set_locked(true)
	check(button.material and button.material.get_shader_parameter("bat")==1.0 and not ui.clicks.motion.is_processing(),"khóa di chuyển bật mà không sáng, hoặc tốn CPU lúc đứng yên")
	button.position += Vector2(5,0)
	check(button.material.get_shader_parameter("o").x==button.global_position.x,"viền sáng không đi theo nút")
	ui.clicks.calm(true)
	check(button.material==null,"giảm chuyển động mà viền vẫn chạy")
	ui.clicks.calm(false)
	check(button.material!=null,"tắt giảm chuyển động mà viền không sáng lại")
	ui.bottom.set_locked(false)
	check(button.material==null,"tắt khóa mà viền còn sáng")

# Cửa sổ mở, đóng: kêu một tiếng, hiện như mực, đóng rồi thì không nhận chạm.
func check_windows(page:Control):
	var bloom = ui.clicks.bloom
	var window := Panel.new()
	window.position = Vector2(300,200)
	window.size = Vector2(400,300)
	window.hide()
	page.add_child(window)
	var label := Label.new()
	window.add_child(label)
	var close := add(window,Vector2(20,20))
	Table.mark(close,"chung/nut_dong")
	close.pressed.connect(window.hide)
	ui.layers.add_window(window)
	ui.bag.hide()
	await heard()
	bloom._process(1.0)
	for quiet in [false,true]:
		ui.clicks.calm(quiet)
		window.show()
		window.hide()
		window.show()
		check(await heard()==["silk_whoosh"],"mở cửa sổ không kêu đúng một tiếng")
		check(bloom.running.size()==1 and (window.material!=null)!=quiet and label.use_parent_material!=quiet,"cửa sổ không hiện như mực")
		window.hide()
		window.show()
		check(await heard()==[],"làm mới cửa sổ mà kêu")
		bloom._process(1.0)
		check(bloom.running.is_empty() and window.material==null and not label.use_parent_material and size_of(window)==1,"cửa sổ hiện xong không về như cũ")
		send(centre(close),true)
		send(centre(close),false)
		check(not window.visible and await heard()==["silk_whoosh"],"đóng cửa sổ không kêu đúng một tiếng")
		check(bloom.running.size()==1 and ui.layers.topmost(window,centre(close))==null,"cửa sổ đang tan mà còn nhận chạm")
		peak(close)
		bloom._process(1.0)
		check(bloom.running.is_empty() and window.material==null and bloom.spare.size()==4 and not bloom.is_processing(),"cửa sổ tan xong không về như cũ")
	ui.clicks.calm(false)
	# Mở lại lúc đang tan, và cửa sổ bị xóa lúc đang hiện.
	window.show()
	await heard()
	window.hide()
	await heard()
	window.show()
	await heard()
	check(bloom.running.size()==1 and not bloom.running[0].closing,"mở lại lúc đang tan thì sai")
	window.free()
	bloom._process(0.01)
	check(bloom.running.is_empty() and bloom.spare.size()==4,"xóa cửa sổ thì mất vật liệu")
	ui.clicks.take_buzz()

# Nút có cách dựng riêng: đóng túi, nút phủ lên hình prefab, và thanh nút. Mỗi cú bấm đúng một tiếng.
func check_own_buttons():
	ui.show_session({"phase":"playing","role":1,"name":"An","enabled":true})
	var bar = ui.bottom
	bar.available = true
	bar.authorized = true
	bar.select(true,true)
	for row in [[bar.jump,"jump",0],[bar.jump,"jump",1],[bar.sit,"sit",0],[bar.lock_move,"lock_move",0],[bar.bag,"open_bag",0],[bar.bag,"open_bag",1],[bar.admin,"open_admin",0]]:
		var button:Button = row[0]
		var title := "%s, ngón %d"%[row[1],row[2]]
		button.move_to_front()
		for i in 2:
			button.show()
			button.size = Vector2(60,60)
			button.position = Vector2(400,300)
			if i==0:
				await process_frame    # khung này có thể xếp lại thanh nút
		ui.drain()
		if row[2]==1:
			send(Vector2(20,900),true)
		send(centre(button),true,row[2])
		step(100)
		check(size_of(ui.clicks.shown(button))<1,"%s: không phản hồi"%title)
		send(centre(button),false,row[2])
		send(Vector2(20,900),false)
		check(ui.drain().any(func(event): return event.op==row[1]),"%s: không gửi thao tác"%title)
		check(ui.clicks.take().size()==1 and ui.clicks.take_buzz()==12,"%s: không kêu, không rung đúng một lần"%title)
		check(peak(button)>1.005,"%s: không nảy"%title)
		button.hide()
	ui.bag.show()
	await process_frame
	await process_frame
	send(centre(ui.bag.close),true)
	step(100)
	check(size_of(ui.bag.close)<1 and ui.bag.close.graphic.scale==Vector2.ONE,"nút đóng túi không co, hoặc co hai lần")
	send(centre(ui.bag.close),false,0,true)
