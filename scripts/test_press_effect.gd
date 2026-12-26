extends SceneTree
# Tiếng và hiệu ứng nhấn của mọi nút (KiemTheMobile#300), chạm qua đúng đường của client.
var failures := 0
var ui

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

# Cỡ lớn nhất của nút từ lúc này tới khi về yên. Tự bước 1/60 giây để máy chậm không nhảy qua đỉnh nảy.
func peak(button:BaseButton) -> float:
	var most := size_of(button)
	if button.has_meta("settling"):
		var tween:Tween = button.get_meta("settling")
		while tween.is_valid() and tween.custom_step(1.0/60):
			most = maxf(most,size_of(button))
	await process_frame
	check(size_of(button)==1,"nút không về cỡ thật")
	return most

func run():
	root.size = Vector2i(2340,1080)
	ui = load("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.startup.hide()
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.layers.add_static(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await check_tap(page)
	await check_stopped(page)
	await check_swipe(page)
	await check_own_buttons()
	ui.free()
	print("FAIL press effect %d"%failures if failures else "PASS press effect: tap, bounce, second finger, drag out, disabled, hidden, freed, swipe, bag close and action buttons")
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
		send(centre(button),true,finger)
		check(size_of(button)<0.95,"ngón %d: chạm xuống chưa co ngay"%finger)
		check(button.get_global_rect()==area and button.scale==Vector2.ONE,"bố cục bị lệch khi nhấn")
		send(centre(button),false,finger)
		check(count[0]==finger+1 and ui.clicks.take()==1,"ngón %d: cú bấm không tới ngay lúc nhả hoặc không kêu một tiếng"%finger)
		if finger==1:
			check(size_of(other)<1,"nhả ngón này làm mất hiệu ứng của ngón kia")
			send(centre(other),false)
		check(await peak(button)>1.01,"ngón %d: nhả ra không nảy"%finger)
	ui.clicks.take()
	# Bấm dồn: nhịp nảy của lần trước không được kéo nút ra khi ngón tay đang giữ.
	send(centre(button),true)
	send(centre(button),false)
	send(centre(button),true)
	await create_timer(0.3).timeout
	check(size_of(button)<0.95,"bấm dồn thì nút bật ra khi còn giữ")
	send(centre(button),false)
	ui.clicks.take()
	button.pressed.emit()
	check(ui.clicks.take()==0,"code tự phát `pressed` mà vẫn kêu")
	button.free()
	other.free()

# Cú bấm không thành: nút về cỡ thật, không nảy, không kêu.
func check_stopped(page:Control):
	for way in ["kéo ra ngoài","hủy chạm","ẩn nút","khóa nút","xóa nút","nút mờ sẵn"]:
		var button := add(page,Vector2(300,200))
		await process_frame
		var point := centre(button)
		button.disabled = way=="nút mờ sẵn"
		send(point,true)
		check((size_of(button)<1)!=button.disabled,"%s: sai hiệu ứng lúc chạm"%way)
		match way:
			"kéo ra ngoài": slide(point+Vector2(0,200),Vector2(0,200))
			"ẩn nút": button.hide()
			"khóa nút": button.disabled = true
			"xóa nút": button.free()
		if way!="xóa nút":
			check(way in ["hủy chạm","nút mờ sẵn"] or await peak(button)<=1,"%s: vẫn nảy"%way)
		send(point+Vector2(0,200 if way=="kéo ra ngoài" else 0),false,0,way=="hủy chạm")
		if way!="xóa nút":
			check(await peak(button)<=1,"%s: vẫn nảy"%way)
			button.free()
		check(ui.clicks.take()==0 and ui.clicks.held.is_empty(),"%s: vẫn kêu hoặc còn giữ nút"%way)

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
	await process_frame
	await process_frame
	var point := centre(list[1])
	send(point,true)
	check(size_of(list[1])<1,"nút trong danh sách không phản hồi khi chạm")
	for i in 12:
		slide(point-Vector2(0,5*(i+1)),Vector2(0,-5))
		await process_frame
	check(scroll.scroll_vertical>0 and await peak(list[1])<=1,"vuốt danh sách mà nút còn co hoặc nảy")
	send(point-Vector2(0,60),false)
	check(await peak(list[1])<=1 and ui.clicks.take()==0,"vuốt xong nút nảy hoặc kêu")
	scroll.free()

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
		check(size_of(button)<1,"%s: không phản hồi"%title)
		send(centre(button),false,row[2])
		send(Vector2(20,900),false)
		check(ui.drain().any(func(event): return event.op==row[1]),"%s: không gửi thao tác"%title)
		var heard:int = ui.clicks.take()
		check(heard==1,"%s: kêu %d tiếng"%[title,heard])
		check(await peak(button)>1.01,"%s: không nảy"%title)
		button.hide()
	ui.bag.show()
	await process_frame
	await process_frame
	send(centre(ui.bag.close),true)
	check(size_of(ui.bag.close)<1 and ui.bag.close.graphic.scale==Vector2.ONE,"nút đóng túi không co, hoặc co hai lần")
	send(centre(ui.bag.close),false,0,true)
