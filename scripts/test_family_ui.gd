extends SceneTree
const Main = preload("res://app/main.gd")

func _initialize():
	call_deferred("run")

func click(node):
	var point = node.get_global_rect().get_center()
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = point
		root.push_input(e,true)

func run():
	root.size = Vector2i(1280,720)
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.cover.hide()
	ui.hud.hide()
	ui.settings.show()
	ui.layout(Vector2(1280,720))
	var family = ui.family
	family.show()
	var data := {1:20,2:"Lotus",4:200,5:"Notice",6:"Condition",7:[],9:[],10:1,11:2}
	for i in 12:
		data[7].append({1:i+1,2:"Member%d"%i,3:1,4:1 if i==0 else 0,5:21,7:1})
	family.receive({"mode":"roster","data":data,"role":1,"rank":1},{"1":{"Name":"Water","Elemental":3}})
	await process_frame
	await process_frame
	assert(family.rows.get_h_scroll_bar().max_value<=family.rows.get_h_scroll_bar().page)
	family.rows.scroll_vertical = 3000
	await process_frame
	click(family.rows.buttons[-1])
	await process_frame
	assert(family.controls.get_child_count()==2)
	click(family.controls.get_child(0))
	await process_frame
	assert(family.controls.get_child_count()==3)
	click(family.controls.get_child(1))
	assert(family.page=="ranks" and family.popup.dialog.visible)
	assert(family.popup.dialog.accept.get_global_rect().has_point(Vector2(790,724)/1.5))
	click(family.close)
	assert(family.panel.visible and not ui.drain())
	click(family.popup.dialog.accept)
	var commands = ui.drain()
	assert(commands.size()==1 and commands[0].action=="appoint" and commands[0].rank==2 and commands[0].id==12)
	await process_frame
	assert(family.info.fields[2].text=="")
	data[7][11][4] = 2
	family.receive({"mode":"roster","data":data,"role":1,"rank":1},{"1":{"Name":"Water","Elemental":3}})
	assert(family.info.fields[2].text=="Member11")
	click(family.info.commands.notice)
	assert(family.page=="notice" and family.editor.visible)
	family.editor.text = "  abc   de "
	click(family.submit)
	assert(ui.drain()[0].title=="abc de")
	click(family.info.commands.cancel)
	click(family.close)
	assert(ui.drain()==[{"op":"family","action":"close"}])
	print("PASS integrated family viewport, scroll, action selection, promotion, update and close")
	ui.free()
	await process_frame
	quit()
