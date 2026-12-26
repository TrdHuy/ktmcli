extends SceneTree
# Hiệu ứng nhấn chung cho mọi nút (KiemTheMobile#300): thấy ngay ở khung chạm, nhả ra có nhịp bật rồi về đúng chỗ, không
# đổi bố cục và vùng chạm, không giữ thao tác, vuốt danh sách thì thôi, nút mờ thì không có. Chạm qua đúng đường của client.
const View = preload("res://src/ui/view.gd")
var failures := 0
var ui
var effect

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

func slide(point:Vector2,by:Vector2,finger:=0):
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = root.get_final_transform()*point
	event.relative = root.get_final_transform().basis_xform(by)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

static func centre(node:Control) -> Vector2:
	return node.get_global_transform_with_canvas()*(node.size/2)

static func size_of(node:Control) -> float:
	return node.offset_transform_scale.x if node.offset_transform_enabled else 1.0

func add(parent:Node,text:String,rect:Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.custom_minimum_size = rect.size
	parent.add_child(button)
	return button

func run():
	root.size = Vector2i(2340,1080)
	ui = View.new()
	root.add_child(ui)
	ui.startup.hide()
	effect = ui.get("presses")
	if not effect:
		print("FAIL chưa có hiệu ứng nhấn dùng chung")
		quit(1)
		return
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.layers.add_static(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await check_tap(page)
	await check_slow_frame(page)
	await check_swipe(page)
	await check_quiet(page)
	await check_cover(page)
	await check_fingers(page)
	await check_prefab(page)
	await check_freed(page)
	await check_real_buttons()
	await check_action_sound()
	ui.free()
	if failures:
		print("FAIL press effect ",failures)
		quit(1)
		return
	print("PASS press effect: first frame, release, layout, swipe, drag out, disabled, covered, two fingers, prefab, freed and real buttons")
	quit()

func settle():
	for i in 60:
		if not effect.is_processing():
			return
		await create_timer(0.02).timeout
	check(false,"hiệu ứng không dừng")

func check_tap(page:Control):
	var button := add(page,"Thử",Rect2(300,200,180,60))
	button.modulate = Color(0.8,0.8,0.8)
	var count := [0]
	button.pressed.connect(func(): count[0] += 1)
	var area := button.get_global_rect()
	var point := centre(button)
	send(point,true)
	# Chưa qua khung nào: khung vẽ kế tiếp đã phải thấy.
	check(size_of(button)<0.97,"chạm xuống chưa co ngay")
	check(effect.sparks.visible and effect.sparks.glows.size()==1,"chạm xuống chưa có quầng sáng")
	check(button.get_global_rect()==area and button.size==area.size and button.scale==Vector2.ONE,"bố cục bị lệch khi nhấn")
	check(button.modulate==Color(0.8,0.8,0.8),"màu của bảng bị ghi đè")
	check(centre(button).is_equal_approx(point) and effect.trail(ui.layers,area.position+Vector2(1,1)).back()==button,"vùng chạm bị thu nhỏ")
	await process_frame
	check(button.button_pressed or button.is_pressed(),"nút của Godot không nhận cú chạm")
	send(point,false)
	check(count[0]==1,"cú bấm không tới ngay lúc nhả")
	check(effect.sparks.rings.size()==1,"nhả ra không có vòng sáng")
	var most := 0.0
	var start := Time.get_ticks_msec()
	while effect.is_processing() and Time.get_ticks_msec()-start<2000:
		most = maxf(most,size_of(button))
		await process_frame
	check(most>1.01,"nhả ra không có nhịp bật (%.3f)"%most)
	check(Time.get_ticks_msec()-start<600,"chuyển động nhả quá dài")
	check(not button.offset_transform_enabled and size_of(button)==1.0 and not effect.sparks.visible,"xong mà còn dấu vết")
	check(ui.clicks.take()==1,"một cú bấm phải kêu đúng một lần")
	button.free()

# Chạm và nhả gọn trong một khung vẫn phải thấy nhịp bật từ đầu.
func check_slow_frame(page:Control):
	var button := add(page,"Nhanh",Rect2(300,200,180,60))
	send(centre(button),true)
	send(centre(button),false)
	check(size_of(button)<0.97 and effect.sparks.rings.size()==1,"chạm rất nhanh thì mất hiệu ứng")
	effect._process(0.5)
	check(size_of(button)<0.97,"khung đến muộn nuốt mất hiệu ứng")
	await settle()
	check(ui.clicks.take()==1,"chạm rất nhanh mất tiếng")
	button.free()

func check_swipe(page:Control):
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(300,100)
	scroll.size = Vector2(300,200)
	scroll.scroll_deadzone = 8
	page.add_child(scroll)
	var rows := VBoxContainer.new()
	scroll.add_child(rows)
	var list := []
	var count := [0]
	for i in 12:
		var row := add(rows,"Dòng %d"%i,Rect2(0,0,280,60))
		row.pressed.connect(func(): count[0] += 1)
		list.append(row)
	await process_frame
	await process_frame
	var point := centre(list[1])
	send(point,true)
	check(size_of(list[1])<1,"nút trong danh sách không phản hồi khi chạm")
	var starts := 0
	for i in 12:
		slide(point-Vector2(0,5*(i+1)),Vector2(0,-5))
		await process_frame
		if effect.presses[0].inside:
			starts += 1
	check(scroll.scroll_vertical>0,"danh sách không cuộn được")
	check(starts<=2,"vuốt mà hiệu ứng còn giữ hoặc phát lại (%d khung)"%starts)
	# Kéo ngược về đúng nút cũ cũng không sáng lại.
	slide(point,Vector2(0,60))
	check(not effect.presses[0].inside and effect.sparks.glows.is_empty(),"kéo về thì hiệu ứng phát lại")
	send(point,false)
	check(effect.sparks.rings.is_empty() and count[0]==0,"vuốt mà vẫn có vòng sáng hoặc vẫn bấm")
	await settle()
	check(list.all(func(row): return not row.offset_transform_enabled),"vuốt xong còn nút bị co")
	check(ui.clicks.take()==0,"vuốt mà vẫn kêu")
	# Run tay dưới vùng chết vẫn là một cú bấm.
	await process_frame
	var path:Array = effect.trail(ui.layers,point)
	send(point,true)
	slide(point+Vector2(0,3),Vector2(0,3))
	send(point+Vector2(0,3),false)
	check(path.back() in list and count[0]==1 and effect.sparks.rings.size()==1,"run tay nhẹ thì mất cú bấm hoặc mất hiệu ứng")
	await settle()
	ui.clicks.take()
	scroll.free()

func check_quiet(page:Control):
	var button := add(page,"Mờ",Rect2(300,200,180,60))
	button.disabled = true
	send(centre(button),true)
	check(effect.presses.is_empty() and not button.offset_transform_enabled and not effect.sparks.visible,"nút mờ vẫn có hiệu ứng")
	send(centre(button),false)
	check(effect.sparks.rings.is_empty() and ui.clicks.take()==0,"nút mờ vẫn có vòng sáng hoặc tiếng")
	button.disabled = false
	# Kéo ra ngoài thì trả về, kéo vào lại thì nhấn tiếp, nhả ở ngoài thì không có vòng sáng.
	var point := centre(button)
	send(point,true)
	slide(point+Vector2(0,120),Vector2(0,120))
	check(not effect.presses[0].inside and effect.sparks.glows.is_empty(),"kéo ra ngoài mà nút còn sáng")
	slide(point,Vector2(0,-120))
	check(effect.presses[0].inside,"kéo vào lại mà nút không nhấn")
	slide(point+Vector2(0,120),Vector2(0,120))
	send(point+Vector2(0,120),false)
	check(effect.sparks.rings.is_empty(),"nhả ngoài nút mà có vòng sáng")
	await settle()
	# Hệ điều hành thu cú chạm, hoặc mất cửa sổ.
	send(point,true)
	send(point,false,0,true)
	check(effect.sparks.rings.is_empty(),"cú chạm bị hủy mà có vòng sáng")
	await settle()
	send(point,true)
	effect.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not button.offset_transform_enabled and not effect.is_processing(),"mất cửa sổ mà nút còn bị nhấn")
	send(point,false)
	button.free()
	ui.clicks.take()
	# Lớp trong suốt phủ màn hình không phải là nút người chơi thấy.
	var shield := add(page,"",Rect2(0,0,1500,700))
	shield.flat = true
	send(Vector2(600,300),true)
	check(effect.presses.is_empty(),"lớp phủ màn hình cũng nháy")
	send(Vector2(600,300),false)
	shield.free()
	ui.clicks.take()

# Bảng nằm trên che nút thì nút phía dưới không được sáng.
func check_cover(page:Control):
	var button := add(page,"Dưới",Rect2(300,200,180,60))
	var panel := Panel.new()
	panel.position = Vector2(250,150)
	panel.size = Vector2(400,300)
	page.add_child(panel)
	send(centre(button),true)
	check(effect.presses.is_empty(),"nút bị che vẫn sáng")
	send(centre(button),false)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	send(centre(button),true)
	check(effect.presses.size()==1,"hình không nhận chạm mà chặn hiệu ứng")
	send(centre(button),false)
	await settle()
	button.free()
	panel.free()
	ui.clicks.take()

func check_fingers(page:Control):
	var first := add(page,"Một",Rect2(200,200,100,60))
	var second := add(page,"Hai",Rect2(500,200,100,60))
	send(centre(first),true,0)
	send(centre(second),true,1)
	check(size_of(first)<1 and size_of(second)<1,"hai ngón không cùng có hiệu ứng")
	send(centre(first),false,0)
	check(effect.presses.size()==1 and effect.presses.has(1),"nhả một ngón làm mất ngón kia")
	send(centre(second),false,1)
	# Bấm dồn một nút: chỉ một hiệu ứng điều khiển nút đó.
	for i in 3:
		send(centre(first),true)
		send(centre(first),false)
	check(effect.leaving.filter(func(old): return old.shown==first).size()==1,"bấm dồn để lại nhiều hiệu ứng trên một nút")
	await settle()
	check(not first.offset_transform_enabled and not second.offset_transform_enabled,"bấm dồn xong nút không về cỡ thật")
	first.free()
	second.free()
	ui.clicks.take()

# Bảng dựng từ prefab: nút trong suốt nằm trên hình, hình phải nhúc nhích.
func check_prefab(page:Control):
	var picture := ColorRect.new()
	picture.position = Vector2(300,200)
	picture.size = Vector2(120,50)
	page.add_child(picture)
	var button := add(picture,"",Rect2(0,0,120,50))
	button.flat = true
	send(centre(button),true)
	check(size_of(picture)<1 and size_of(button)==1,"hình dưới nút trong suốt đứng yên")
	send(centre(button),false)
	await settle()
	check(not picture.offset_transform_enabled,"hình không về cỡ thật")
	picture.free()
	ui.clicks.take()

# Bấm nút đóng: bảng ẩn hoặc nút bị xóa ngay trong lúc nhả.
func check_freed(page:Control):
	var button := add(page,"Xóa",Rect2(300,200,180,60))
	var point := centre(button)
	send(point,true)
	button.free()
	slide(point+Vector2(2,0),Vector2(2,0))
	send(point,false)
	await settle()
	var panel := Control.new()
	page.add_child(panel)
	var close := add(panel,"Đóng",Rect2(300,200,180,60))
	close.pressed.connect(panel.hide)
	send(centre(close),true)
	send(centre(close),false)
	check(not panel.visible and effect.sparks.rings.size()==1,"nút đóng bảng không có vòng sáng")
	await settle()
	panel.show()
	check(not close.offset_transform_enabled,"mở lại bảng thấy nút còn bị co")
	panel.free()
	ui.clicks.take()

# Vài nút thật ở các màn khác nhau, không bảng nào phải khai báo.
func check_real_buttons():
	ui.show_session({"phase":"guest","role":0,"name":"","enabled":true})
	ui.layout(root.get_visible_rect().size)
	await process_frame
	var links:Array = ui.access.links.get_children()
	for button in [links[0],ui.form.form.sign_in,ui.form.form.remember,links[1]]:
		send(centre(button),true)
		check(size_of(button)<1,"nút %s không phản hồi"%button.text)
		send(centre(button),false)
		await settle()
	ui.access.cancel()
	ui.drain()
	ui.clicks.take()
	ui.bag.show()
	await process_frame
	await process_frame
	var close:Button = ui.bag.close
	send(centre(close),true)
	check(size_of(close)<1 and close.graphic.scale==Vector2.ONE,"nút đóng túi co hai lần")
	effect.reset()
	send(Vector2(5,5),false)
	ui.bag.hide()

# Nhảy, ngồi, khóa di chuyển tự nhận chạm để ngón thứ hai bấm được, nên không phát `pressed`. Túi và GM thì có phát.
# Unity kêu đúng một tiếng cho cả năm nút, dù bấm bằng ngón đầu hay ngón thứ hai.
func check_action_sound():
	var bar = ui.bottom
	ui.show_session({"phase":"playing","role":1,"name":"An","enabled":true})
	bar.available = true
	bar.authorized = true
	bar.select(true,true)
	for row in [[bar.jump,"jump",0],[bar.jump,"jump",1],[bar.sit,"sit",0],[bar.lock_move,"lock_move",0],[bar.bag,"open_bag",0],[bar.admin,"open_admin",0]]:
		var button:Button = row[0]
		var name := "%s, ngón %d"%[row[1],row[2]]
		button.show()
		button.size = Vector2(60,60)
		button.position = Vector2(400,300)
		button.move_to_front()
		await process_frame
		# Khung vừa qua có thể xếp lại thanh nút.
		button.show()
		button.size = Vector2(60,60)
		button.position = Vector2(400,300)
		ui.drain()
		ui.clicks.take()
		check(button.is_visible_in_tree(),"%s chưa hiện để thử"%name)
		send(centre(button),true,row[2])
		check(size_of(button)<1,"%s không phản hồi"%name)
		send(centre(button),false,row[2])
		check(ui.drain().any(func(event): return event.op==row[1]),"%s không gửi thao tác"%name)
		var heard:int = ui.clicks.take()
		check(heard==1,"%s kêu %d tiếng"%[name,heard])
		await settle()
		button.hide()
	# Mở túi bằng đường khác thì không phải là bấm nút.
	bar.bag.show()
	bar.request_bag()
	ui.drain()
	check(ui.clicks.take()==0,"mở túi không qua nút mà vẫn kêu")
