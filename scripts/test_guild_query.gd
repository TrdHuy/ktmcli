extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")

func _initialize():
	call_deferred("verify")

func packet(command:int,body:PackedByteArray) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(6)
	result.append_array(body)
	result.encode_u32(0,result.size()-4)
	result.encode_u16(4,command)
	return result

func verify():
	var session := preload("res://src/infra/network/session.gd").new()
	var overlay := preload("res://src/ui/query_progress.gd").new()
	var guild := preload("res://src/ui/guild.gd").new()
	for child in [session,overlay,guild]:
		root.add_child(child)
	guild.panel.show()
	var tabs := guild.actions.get_children().filter(func(button): return button.text=="Lãnh thổ")
	assert(tabs.size()==1)
	tabs[0].pressed.emit()
	var open:Dictionary = guild.events.pop_front()
	assert(open=={"op":"guild","action":"land"})
	var driver = session.driver
	driver.active = true
	driver.character = {1:9,5:1,6:24,9:0,16:1,17:1,18:1,19:1,20:1,21:1,38:2,44:1}
	session.phase = "playing"
	assert(driver.guild.request(open,driver.character,[])==[50109,"24"])
	overlay.begin(open)
	assert(overlay.visible and overlay.waiting==50109)
	assert(overlay.hint.text=="Đang tải dữ liệu lãnh thổ...")
	var rows := {1:2,2:[{2:1,3:"A",6:2,8:1},{2:6,3:"B",6:4}]}
	var reply := packet(50109,Proto.encode("territory_info",rows))
	driver.ingest(reply.slice(0,5))
	assert(session.snapshot().territory_replies.is_empty())
	driver.ingest(reply.slice(5))
	var state := session.snapshot()
	assert(state.territory_replies==[50109])
	assert(session.snapshot().territory_replies.is_empty())
	overlay.finish(state.territory_replies[0])
	assert(not overlay.visible)
	guild.receive(state.guild)
	assert(guild.land.visible and guild.land.rows.item_count==2)
	for action in ["tax","castle"]:
		overlay.begin({"op":"guild","action":action})
		assert(not overlay.visible)
	var bad := PackedByteArray([0xff])
	overlay.begin(open)
	driver.ingest(packet(50123,bad))
	state = session.snapshot()
	assert(state.territory_replies==[50123] and state.owners==null)
	overlay.finish(state.territory_replies[0])
	assert(overlay.visible)
	driver.ingest(packet(50109,bad))
	state = session.snapshot()
	assert(state.territory_replies==[50109] and not state.tip.is_empty())
	overlay.finish(state.territory_replies[0])
	assert(not overlay.visible)
	overlay.begin({"op":"territories"})
	driver.ingest(packet(50109,bad)+packet(50123,bad))
	state = session.snapshot()
	assert(state.territory_replies==[50109,50123])
	for code in state.territory_replies:
		overlay.finish(code)
	assert(not overlay.visible)
	overlay.begin(open)
	overlay.begin({"op":"guild","action":"leave_land"})
	assert(not overlay.visible)
	driver.ingest(reply)
	driver.drop()
	assert(driver.territory_replies.is_empty())
	for child in [session,overlay,guild]:
		child.free()
	print("PASS guild and world territory waits, fragmented, invalid, simultaneous and stale replies")
	quit()
