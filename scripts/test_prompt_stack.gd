extends SceneTree

const Codec = preload("res://src/infra/network/driver/proto.gd")

class Local extends "res://src/infra/network/driver/session.gd":
	var sent := []
	func send_text(command:int,body:String) -> bool:
		sent.append([command,body])
		return true

func _initialize():
	call_deferred("verify")

func tap(point:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.startup.hide()
	var view := root.get_visible_rect().size
	ui.layout(view)
	var driver := Local.new()
	for row in [{1:31,2:2,3:"",4:"Name",5:["a"]},{1:32,2:1,3:"",4:"Count",5:["1","9","3"]},{1:33,2:0,3:"Title",4:"Notice",5:["1"]}]:
		driver.receive_message(Codec.encode("g2_c_show_message_box",row))
	assert(driver.prompts.size()==3)
	ui.present_prompt(driver.prompts.pop_front())
	ui.message_box.edit.text = "sample"
	ui.present_prompt(driver.prompts.pop_front())
	ui.message_box.edit.text = "7"
	ui.present_prompt(driver.prompts.pop_front())
	ui.present_prompt({1:34,2:0,3:"Bad",4:"",5:[]})
	assert(ui.drain().is_empty())
	for index in 3:
		tap(view/2+Vector2(113 if index==0 else -113,123))
		var actions := ui.drain()
		assert(actions.size()==1 and actions[0].op=="message_reply")
		assert(driver.message_reply(actions[0]))
		if index==0:
			assert(ui.message_box.visible and ui.message_box.edit.text=="7")
		elif index==1:
			assert(ui.message_box.visible and ui.message_box.edit.text=="sample")
	assert(not ui.message_box.visible and not ui.drain())
	assert(driver.sent==[[50060,"33:0:Cancel:-1"],[50060,"32:1:OK:7"],[50060,"31:2:OK:sample"]])
	assert(ui.message_box in ui.layers.on_top.get_children())
	ui.present_prompt({1:34,2:0,3:"",4:"New",5:["1"]})
	tap(view/2+Vector2(113,123))
	ui.present_prompt({1:35,2:2,3:"",4:"Name",5:[]})
	var late := ui.drain()
	assert(late.size()==1 and late[0].id==34 and not late[0].accepted)
	assert(ui.message_box.visible)
	ui.present_prompt({1:36,2:0,3:"Title",4:"Notice",5:["0"]})
	ui.show_session({"phase":"guest","role":9,"enabled":false})
	assert(not ui.message_box.visible and not ui.drain())
	# Local prompts can omit either action. Server prompts still require OK.
	var panel := preload("res://src/ui/message_box.gd").new()
	root.add_child(panel)
	var local_row := {1:0,2:0,3:"Title",4:"Waiting",5:["0"],"show_ok":false}
	panel.present(local_row,true)
	assert(panel.visible and not panel.accept.visible and not panel.cancel.visible)
	panel.reply(true)
	panel.reply(false)
	assert(panel.visible and not panel.events)
	panel.dismiss()
	local_row[5] = ["1"]
	panel.present(local_row,true)
	assert(not panel.accept.visible and panel.cancel.visible)
	panel.reply(false)
	assert(not panel.visible and not panel.events.pop_front().accepted)
	panel.present(local_row)
	assert(panel.accept.visible and panel.cancel.visible)
	panel.dismiss()
	panel.free()
	ui.free()
	driver.free()
	print("PASS prompt stack preserves typed replies, cancellation, packet IDs, dismissal and invalid input")
	quit()
