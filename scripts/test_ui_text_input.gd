extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	var chat = preload("res://src/ui/chat.gd").new()
	var people = preload("res://src/ui/people.gd").new()
	var guild = preload("res://src/ui/guild.gd").new()
	var family = preload("res://src/ui/family_editor.gd").new()
	var box = preload("res://src/ui/message_box.gd").new()
	var filter = preload("res://src/ui/ignored_items.gd").new()
	var stall = preload("res://src/ui/stall_name.gd").new()
	var fields := [chat,people,guild,family,box,filter,stall]
	for field in fields:
		root.add_child(field)
	var padded := "\u3000\u00a0  An\t  Bình\u2009"
	var marked := "<i>"+padded+"</i>"
	var name := "An Bình"
	chat.recipient.text = padded
	chat.confirm_private()
	assert(chat.target.text==name)
	chat.draft.text = marked
	chat.submit()
	assert(chat.events.back()=={"op":"chat","channel":7,"to":name,"content":name})
	guild.name_box.text = padded
	guild.create.pressed.emit()
	assert(guild.events.back().title==name)
	family.text = padded
	assert(family.normalized()==name)
	people.name_input.text = padded
	people.choose("find",{})
	assert(people.events.back().name==name)
	stall.text = padded
	assert(stall.submit().text==name)
	box.present({1:9,2:2,3:"",4:"",5:[]})
	box.edit.text = "<i>\u2009\u3000</i>"
	box.reply(true)
	assert(box.visible and box.events.is_empty() and box.warning=="Hãy nhập giá trị!")
	box.edit.text = marked
	box.reply(true)
	assert(box.events.back().value==name)
	# This search panel has no launch button in the game.
	filter.open({"1":{"Name":name,"IsEquip":false}})
	filter.input.text = marked
	filter.find_items()
	assert(filter.matches.item_count==1)
	assert(guild.normalize(" A\u2002 B \n C\t D ")=="A\u2002 B \n C D")
	assert(chat.normalize("\u0085\u00a0\u2028\u205f\u1680").is_empty())
	assert(chat.normalize("\u200bA\u200b")=="\u200bA\u200b")
	for field in fields:
		field.free()
	print("PASS UI text normalization for chat, contacts, guild, family, stalls, prompts and item search")
	quit()
