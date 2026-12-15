extends SceneTree

const Codec = preload("res://infra/network/driver/proto.gd")
const Game = preload("res://game/field.gd")

class Sink extends "res://infra/network/driver/session.gd":
	var sent := []
	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		Wire.mask_range(raw,0,raw.size(),Wire.MASK)
		sent.append([raw.decode_u16(4),raw.slice(11).get_string_from_utf8()])
		return OK

func _initialize():
	verify.call_deferred()

func frame(command:int,body:PackedByteArray) -> PackedByteArray:
	var head := PackedByteArray()
	head.resize(6)
	head.encode_u32(0,body.size()+2)
	head.encode_u16(4,command)
	return head+body

func verify():
	var driver := Sink.new()
	var game := Game.new()
	root.add_child(game)
	driver.role_id = 9
	driver.map_id = 6
	driver.character = {1:9,13:100,14:170,15:4,16:91,17:95,18:36,20:42}
	var order := frame(161,"9:540:80:2".to_utf8_buffer())
	driver.ingest(order)
	assert(not driver.steering and driver.character[13]==100)
	driver.active = true
	game.online = true
	game.alive = true
	game.hero = Vector2(100,170)
	game.motion.path = [Vector2(200,170)]
	game.posture.flying = true
	game.posture.lift = 58
	game.casting.selected = 41
	game.casting.waiting = true
	game.casting.chasing = 88
	game.casting.pending = 88
	game.gathering.duration = 5
	game.gathering.current = 1
	driver.ingest(order.slice(0,7))
	assert(not driver.steering)
	driver.ingest(order.slice(7))
	game.apply_motion(driver.take_motion())
	game.gathering.update(driver.progress_event,0)
	assert(game.hero==Vector2(540,80),"161 must move the leader immediately without interpolating")
	assert(game.motion.facing==2 and not game.motion.path and not game.posture.flying and game.posture.lift==0)
	assert(game.casting.selected==41 and game.casting.waiting and game.casting.chasing==-1 and game.casting.pending==-1)
	assert(not game.gathering.duration and driver.character[13]==540 and driver.character[14]==80)
	driver.progress_event = {}
	for invalid in ["9:4:1","0:8:2:3","9:-4:9:6","9:55:4:x","99:125:56:4","9:2147483648:70:1"]:
		driver.ingest(frame(161,invalid.to_utf8_buffer()))
	assert(not driver.progress_event and not driver.steering and driver.character[13]==540)
	check_peers(driver,game)
	check_vitals(driver,game)
	driver.interrupted()
	driver.ingest(order)
	assert(not driver.active and not driver.steering and not driver.progress_event)
	game.free()
	driver.free()
	print("PASS scene updates")
	quit()

func peer(code:int,id:int) -> PackedByteArray:
	return frame(code,Codec.encode("role_data_mini",{2:id,3:"A",8:25,9:60,10:3,11:50,12:55,14:8,24:6}))

func check_peers(driver:Sink,game:Game):
	driver.active = false
	var joined := frame(106,"9".to_utf8_buffer())
	var queue := peer(110,41)+peer(50073,40)+peer(110,43)+frame(161,"41:27:34:6".to_utf8_buffer())
	var reply = driver.ingest(joined+queue,106)
	assert(reply.get_string_from_utf8()=="9")
	assert(driver.peers.has(41) and driver.bots.has(40))
	driver.active = true
	for tick in range(1,5):
		driver.advance_people(tick)
	assert(not driver.sent)
	driver.advance_people(5)
	driver.advance_people(5)
	assert(driver.sent==[[211,"9:41"],[211,"9:40"]])
	game.apply_motion(driver.take_motion())
	assert(game.players[41].point==Vector2(27,34) and not game.players.has(43))
	game.players[41].posture.flying = true
	game.players[41].motion.path = [Vector2(38,64)]
	driver.ingest(frame(161,"41:790:220:5".to_utf8_buffer())+frame(161,"40:180:90:1".to_utf8_buffer()))
	game.apply_motion(driver.take_motion())
	assert(game.players[41].point==Vector2(790,220) and game.players[41].motion.facing==5)
	assert(not game.players[41].motion.path and not game.players[41].posture.flying)
	assert(game.players[40].point==Vector2(180,90) and not driver.progress_event)
	assert(game.hero==Vector2(540,80))
	driver.advance_people(10)
	assert(driver.sent.back()==[211,"9:43"])
	driver.ingest(frame(127,"43:6".to_utf8_buffer())+frame(161,"43:310:242:2".to_utf8_buffer()))
	game.apply_motion(driver.take_motion())
	assert(not game.players.has(43) and not driver.peers.has(43))

func life(id:int,hp:int) -> PackedByteArray:
	return frame(120,Codec.encode("sprite_relife_data",{1:id,2:4,3:6,4:1,5:hp,6:8,7:11}))

func check_vitals(driver:Sink,game:Game):
	driver.ingest(life(9,41)+life(41,27)+life(900,2))
	assert(driver.character[16]==41 and driver.character[18]==8 and driver.character[20]==11)
	assert(driver.character[17]==95 and driver.character[13]==540 and driver.character[15]==2)
	assert(driver.steering==[{"peer":41,"hp":27}])
	game.apply_motion(driver.take_motion())
	assert(game.players[41].hp==27 and game.players[41].point==Vector2(790,220))
	assert(game.hero==Vector2(540,80) and not driver.revival)
