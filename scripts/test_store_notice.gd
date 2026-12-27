extends SceneTree
class Local extends "res://src/infra/network/driver.gd":
	var frames := []

	func send_text(command:int,body:String) -> bool:
		frames.append([command,body])
		return true

func _initialize():
	verify.call_deferred()

func verify():
	var box := preload("res://src/ui/message_box.gd").new()
	root.add_child(box)
	box.layout(root.get_visible_rect().size)
	var session := preload("res://src/infra/network/session.gd").new()
	session.driver.free()
	session.driver = Local.new()
	root.add_child(session)
	session.phase = "playing"
	var driver = session.driver
	driver.shop.receive(50043,preload("res://src/infra/network/proto.gd").encode("token_shop",{3:[{1:"sample"},{1:"A𐐀"}]}),{})
	assert(driver.shop.request({"action":"pack","id":"sample"},1)==[50200,"2024:sample"])
	assert(driver.shop.request({"action":"pack","id":"A𐐀"},1)==[50200,"2024:A??"])
	assert(not driver.shop.request({"action":"pack","id":"unknown"},1))
	var prompts := []
	for status in ["-1","1:sample","-11:sample","-1.0:sample","-1x:sample","999999999999999999999999:sample"]:
		driver.shop.pack_reply(status.to_utf8_buffer(),prompts)
	assert(not prompts)
	for status in ["-1:sample"," -001\t:sample:ignored"]:
		driver.shop.pack_reply(status.to_utf8_buffer(),prompts)
		assert(prompts.size()==1 and not str(prompts).contains("sample"))
		box.present(prompts.pop_front())
		await process_frame
		assert(box.visible and box.title.text=="Nạp tiền" and box.accept.visible and box.cancel.visible)
		assert(box.details.highlights==[["Xu","66daf4"]])
		assert(box.rich.visible and not box.content.visible and box.rich.get_parsed_text()==box.content.text)
		box.reply(status.begins_with(" "))
		if box.events:
			var intent:Dictionary = box.events.pop_front()
			assert(status.begins_with(" ") and intent=={"op":"shop","action":"top_up"})
			session.perform("shop",intent)
		assert(not box.visible and not driver.frames)
	assert(driver.tips.size()==1 and driver.tips[0].contains("Chưa cấu hình"))
	var name := "[url=test]A[/url]<b>B</b>"
	driver.trade.receive("11:7:9:1",9,{7:{2:name}},prompts,[])
	driver.guild.invitation(50116,"7:A:5:A",{6:5,38:1},prompts)
	driver.guild.invitation(50118,"7:A:5:A",{6:0,39:1},prompts)
	var field := preload("res://src/game/field.gd").new()
	root.add_child(field)
	field.nearby_ids = {7:true}
	field.tables = {"rules":{str(field.map_id):{"FreePK":false}}}
	for points in [0,1]:
		prompts.append(field.confirm_fight({"name":name,"role":7,"points":points}))
	field.free()
	assert(prompts.size()==5)
	for row in prompts:
		box.present(row)
		assert(box.rich.visible and box.rich.get_parsed_text()==row[4].replace("<b>","").replace("</b>",""))
		assert(box.details.highlights.size()==(1 if row.has("trade") else 2))
		if row.has("guild"):
			assert(row.highlights==[["[A]","24c1ff"],["[A]","ffeb04"]])
		elif row.has("fight"):
			assert(row.highlights[0][1]=="0acaff" and row.highlights[1][1]=="00ff00")
		else:
			assert(row.highlights==[[name,"47b9ff"]])
		assert(not box.rich.bbcode_enabled)
		box.reply(false)
		box.events.clear()
	box.present({1:1,2:1,3:"",4:"Amount",5:["1","3","1"]})
	assert(box.content.visible and not box.rich.visible and box.content.text=="Amount")
	box.free()
	session.free()
	print("PASS offline store notice and literal trade, guild and fight highlights")
	quit()
