extends SceneTree

const Codec = preload("res://src/infra/network/proto.gd")
const Wire = preload("res://src/infra/network/wire.gd")

class Transport extends "res://src/infra/network/driver.gd":
	var sent := PackedByteArray()
	func write_frame(packet:PackedByteArray) -> Error:
		sent = packet
		return OK

func _initialize():
	call_deferred("verify")

func packet(command:int,body:PackedByteArray) -> PackedByteArray:
	var frame := PackedByteArray()
	frame.resize(6)
	frame.encode_u32(0,2+body.size())
	frame.encode_u16(4,command)
	frame.append_array(body)
	return frame

func verify():
	var game = preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(100,100)
	game.terrain.grid.side = 32
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var crowd = game.stage.sprites.crowd
	crowd.reset(true,{})
	crowd.units = [[7,9,"Guide",140,100,0,false]]
	game.terrain.grid.mask[7*32+5] = 0
	var shortcut = preload("res://src/game/npc_shortcut.gd").new()
	shortcut.step(game,0,0,true)
	assert(shortcut.step(game,1,7,true)=={"npc":7})
	game.posture.flying = true
	assert(shortcut.step(game,2,7,true).is_empty() and game.is_flying())
	game.posture.flying = false
	crowd.units[0][3] = 200
	game.terrain.grid.mask[10*32+5] = 0
	assert(shortcut.step(game,3,7,true).is_empty() and not shortcut.approaching)
	game.terrain.grid.mask[7*32+5] = 1
	assert(shortcut.step(game,4,7,true).target==Vector2i(155,100))

	var driver := Transport.new()
	var view = preload("res://src/ui/conversation.gd").new()
	root.add_child(view)
	game.items = {"31":{"Name":"Reward","IconBundleDir":"D","Icon":"N"},"82":{"Name":"Box"}}
	var session := preload("res://src/infra/network/session.gd").new()
	session.driver.free()
	session.driver = driver
	root.add_child(session)
	session.bind_dialog_items(game.items)
	session.perform("talk",{"npc":7})
	assert(driver.sent.is_empty())
	driver.ingest(packet(50005,Codec.encode("g2_c_lua_npcdialog",{1:8,2:7,3:"Ignore"})))
	assert(driver.take_dialog().is_empty())
	driver.active = true
	session.phase = "playing"
	session.perform("talk",{"npc":7})
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50004 and driver.sent.slice(11).get_string_from_utf8()=="7")
	session.perform("collect",{"collect":91})
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50041 and driver.sent.slice(11).get_string_from_utf8()=="91")
	driver.ingest(packet(50005,Codec.encode("g2_c_lua_npcdialog",{1:9,2:0,3:"Talk",4:{3:"Exit"}})))
	assert(driver.lua_dialog.CLIENT_SERVER_LUA==50136)
	driver.ingest(packet(driver.lua_dialog.CLIENT_SERVER_LUA,PackedByteArray([8,1])))
	assert(not driver.parser.failed)
	var fields := {1:9,2:99,3:765,4:"Open",5:{3:"Take"},8:{42:"extra"}}
	driver.ingest(packet(50030,Codec.encode("g2_c_lua_item_dialog",fields)))
	view.display(driver.take_dialog())
	assert(view.header.text=="" and view.current.body=="Talk")
	view.answer(3)
	var npc:Dictionary = view.drain()[0]
	assert(driver.lua_dialog.reply(npc).command==50006)

	fields[2] = 82
	driver.ingest(packet(50030,Codec.encode("g2_c_lua_item_dialog",fields)))
	assert(driver.reply_bytes(npc).is_empty())
	view.display(game.describe_dialog(driver.take_dialog()))
	assert(view.header.text=="Box" and view.current.body=="Open")
	view.answer(3)
	var action:Dictionary = view.drain()[0]
	session.perform("answer",action)
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),Wire.MASK)
	assert(driver.sent.decode_u16(4)==50031)
	var answer = Codec.decode("c2_g_lua_item_dialog",driver.sent.slice(11))
	assert(answer[1]==9 and answer[2]==82 and answer[3]==765 and answer[4]==3 and answer[5]==null and answer[6][42]=="extra")
	fields[3] = 766
	driver.ingest(packet(50030,Codec.encode("g2_c_lua_item_dialog",fields)))
	assert(driver.reply_bytes(action).is_empty())
	fields[6] = [{1:999,2:4},{1:31,2:7,3:1}]
	fields[7] = true
	driver.ingest(packet(50030,Codec.encode("g2_c_lua_item_dialog",fields)))
	view.display(game.describe_dialog(driver.take_dialog()))
	assert(view.options.keys()==[1] and view.current.choices.is_empty())
	view.pick(1)
	view.confirm()
	action = view.drain()[0]
	answer = Codec.decode("c2_g_lua_item_dialog",driver.reply_bytes(action))
	assert(answer[3]==766 and answer[4]==0 and answer[5][1]==31 and answer[5][2]==7 and answer[5][3]==1 and answer[6][42]=="extra")
	driver.ingest(packet(50033,[]))
	view.display(driver.take_dialog())
	assert(not view.visible and driver.reply_bytes(action).is_empty() and driver.take_dialog().is_empty())
	session.free()
	view.free()
	game.free()
	print("PASS NPC and item dialogs")
	quit()
