extends SceneTree

class Local extends "res://src/infra/network/driver/session.gd":
	var messages := []

	func send_text(command:int,body:String) -> bool:
		messages.append([command,body])
		return true

func _initialize():
	verify.call_deferred()

func tap(button:Button):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)

func verify():
	var box := preload("res://src/ui/message_box.gd").new()
	var wire := Local.new()
	root.add_child(box)
	box.layout(root.get_visible_rect().size)
	for id in [22,23]:
		var row := {1:id,2:1,3:"",4:"Count",5:["3","5","0"]}
		wire.receive_message(preload("res://src/infra/network/driver/proto.gd").encode("g2_c_show_message_box",row))
		box.present(wire.prompts.pop_front())
		await process_frame
		assert(box.edit.text=="3" and box.less.disabled and not box.more.disabled)
		for invalid in ["","-","1.0","8a","2147483648","-2147483649"]:
			box.edit.text = invalid
			box.edit.text_changed.emit(invalid)
			assert(box.less.disabled and box.more.disabled and box.accept.disabled)
			tap(box.accept)
			assert(box.events.is_empty() and box.visible and not box.cancel.disabled)
		if id==22:
			tap(box.cancel)
		else:
			box.edit.text = "99"
			box.edit.text_changed.emit(box.edit.text)
			assert(box.edit.text=="5" and box.more.disabled and not box.less.disabled and not box.accept.disabled)
			tap(box.less)
			assert(box.edit.text=="4" and not box.less.disabled and not box.more.disabled)
			tap(box.more)
			assert(box.edit.text=="5" and box.more.disabled)
			tap(box.accept)
		assert(box.events.size()==1 and wire.message_reply(box.events.pop_front()))
	assert(wire.messages==[[50060,"22:1:Cancel:-1"],[50060,"23:1:OK:5"]])
	box.present({1:24,2:1,3:"",4:"",5:[]})
	box.edit.clear()
	box.edit.text_changed.emit("")
	box.reply(false)
	box.present({1:25,2:0,3:"",4:"",5:["0"]})
	assert(not box.accept.disabled and not box.less.visible and not box.more.visible)
	box.free()
	wire.free()
	print("PASS number prompt validation, clamping, taps, cancel and reply packets")
	quit()
