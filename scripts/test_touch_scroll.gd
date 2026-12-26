extends SceneTree

# Vuốt trên màn cảm ứng đi qua đúng đường của máy thật: Input nhận chạm, đổi thành chuột, rồi tới Control nằm trên cùng.
const View = preload("res://src/ui/view.gd")
const SIZES := [Vector2i(1280,720),Vector2i(2504,2256)]
var ui

func _initialize():
	verify.call_deferred()

func frames(count:=2):
	for i in count:
		await process_frame

func touch(point:Vector2,pressed:bool):
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform()*point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(point:Vector2):
	touch(point,true)
	await frames()
	touch(point,false)
	await frames()

func swipe(point:Vector2,travel:Vector2):
	touch(point,true)
	await frames()
	for i in 10:
		var event := InputEventScreenDrag.new()
		event.position = root.get_final_transform()*(point+travel*(i+1)/10.0)
		event.relative = root.get_final_transform().basis_xform(travel/10.0)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
	touch(point+travel,false)
	await frames()

# Ngón tay thật luôn rung vài điểm ảnh trong lúc chạm.
func shaky_tap(point:Vector2):
	touch(point,true)
	await frames()
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform()*(point+Vector2(1,-2))
	event.relative = root.get_final_transform().basis_xform(Vector2(1,-2))
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames()
	touch(point+Vector2(1,-2),false)
	await frames()

func middle(control:Control) -> Vector2:
	return control.get_global_transform()*(control.size/2)

# Kéo cho tới khi hết đường, luôn bắt đầu trên một nút đang thấy.
func swipe_to_end(scroll:ScrollContainer,button:Callable,axis:Vector2):
	for i in 40:
		var before := Vector2(scroll.scroll_horizontal,scroll.scroll_vertical)
		await swipe(middle(button.call()),axis)
		if before==Vector2(scroll.scroll_horizontal,scroll.scroll_vertical):
			return

func shown(scroll:ScrollContainer,buttons:Array) -> Control:
	var area := scroll.get_global_rect()
	for button in buttons:
		if button.is_visible_in_tree() and area.has_point(middle(button)):
			return button
	return null

func conversation():
	var choices := {}
	for i in 12:
		choices[i+1] = "Nơi đến %d"%(i+1)
	ui.show_dialog({"title":"Xa Phu","body":"Đi đâu?","items":[],"choices":choices,"selectable":false,"id":7,"npc":9})
	await frames()
	var list:ScrollContainer = ui.dialogue.scroll
	var rows:Array = ui.dialogue.content.get_children()
	await shaky_tap(middle(rows[1]))
	assert(ui.dialogue.events==[{"op":"answer","id":7,"npc":9,"choice":2}],"conversation tap before scrolling")
	ui.dialogue.events.clear()
	await swipe(middle(rows[1]),Vector2(0,-90))
	assert(list.scroll_vertical>0,"conversation swipe")
	assert(ui.dialogue.events.is_empty(),"conversation swipe chose a row")
	await swipe_to_end(list,shown.bind(list,rows),Vector2(0,-60))
	assert(list.get_global_rect().grow(1).encloses(rows[-1].get_global_rect()),"conversation last row")
	assert(ui.dialogue.events.is_empty(),"conversation swipes chose a row")
	await tap(middle(rows[-1]))
	assert(ui.dialogue.events==[{"op":"answer","id":7,"npc":9,"choice":12}],"conversation tap")
	ui.dialogue.events.clear()
	ui.show_dialog({"close":true})

func places():
	var points := []
	for i in 40:
		points.append([i,"NPC %d"%i,100+i,200])
	ui.local_map.present({"id":1,"world":Vector2(5000,5000),"hero":Vector2(100,100),"name":"Biện Kinh","points":{"npc":points}})
	await frames()
	var list = ui.local_map.quick
	await tap(middle(list.column.get_child(0)))
	var rows:Array = list.section.npc.get_children()
	assert(rows[0].is_visible_in_tree(),"places group")
	await swipe(middle(rows[3]),Vector2(0,-90))
	assert(list.scroll_vertical>0,"places swipe")
	assert(list.destinations.is_empty() and list.selected==null,"places swipe chose a row")
	var row:Button = shown(list,rows)
	await tap(middle(row))
	assert(list.selected==row,"places tap")
	ui.local_map.dismiss()

func settings():
	var values := []
	for i in ui.settings.controls.size():
		values.append(200 if i==2 else 0)
	ui.settings.show()
	ui.settings.open(values)
	await frames()
	var list:ScrollContainer = ui.settings.scroll
	var boxes := []
	for index in ui.settings.OPTIONS:
		boxes.append(ui.settings.controls[index])
	await swipe_to_end(list,shown.bind(list,boxes),Vector2(-120,0))
	assert(list.scroll_horizontal>0,"settings swipe")
	assert(boxes.all(func(box): return not box.button_pressed),"settings swipe toggled a box")
	assert(list.get_global_rect().grow(1).encloses(boxes[-1].get_global_rect()),"settings last column")
	await tap(middle(boxes[-1]))
	assert(boxes[-1].button_pressed,"settings tap")
	ui.settings.finish(false)
	ui.settings.hide()

func verify():
	for size in SIZES:
		root.size = size
		for case in [conversation,places,settings]:
			ui = View.new()
			root.add_child(ui)
			ui.startup.hide()
			ui.first_screen.hide()
			await frames()
			ui.layout(root.get_visible_rect().size)
			await case.call()
			ui.free()
	print("PASS swipes that start on a button scroll and never press it")
	quit()
