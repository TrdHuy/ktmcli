extends SceneTree

const Codec = preload("res://src/infra/network/driver/proto.gd")
const Game = preload("res://src/game/field.gd")

class Sink extends "res://src/infra/network/driver/session.gd":
	var sent := []
	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		preload("res://tests/social_wire.gd").mask_range(raw,0,raw.size(),Wire.MASK)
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
	check_population_health(driver,game)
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

	check_same_position(driver,game)

func check_same_position(driver:Sink,game:Game):
	# Both kinds of coordinate assignment reset Z, even without a change in XY.
	for id in [9,41,40]:
		var shade = game.conditions.opacity if id==9 else game.players[id].conditions.opacity
		var point:Vector2 = game.hero if id==9 else game.players[id].point
		var stop := frame(413,Codec.encode("sprite_stop_move",{1:id,2:point.x,3:point.y,4:30,5:11,6:2}))
		for packet in [frame(161,("%d:%d:%d:2"%[id,point.x,point.y]).to_utf8_buffer()),stop]:
			shade.apply_cell(point,PackedByteArray(),0)
			assert(shade.depth==point.y and point.y>0)
			driver.ingest(packet)
			game.apply_motion(driver.take_motion())
			assert(shade.depth==0)
			assert(point==(game.hero if id==9 else game.players[id].point))
	print("PASS 161 and 413 depth reset without coordinate drift for leader, peer and bot")

func life(id:int,hp:int) -> PackedByteArray:
	return frame(120,Codec.encode("sprite_relife_data",{1:id,2:4,3:6,4:1,5:hp,6:8,7:11}))

func check_vitals(driver:Sink,game:Game):
	driver.ingest(life(9,41)+life(41,27)+life(900,2))
	assert(driver.character[16]==41 and driver.character[18]==8 and driver.character[20]==11)
	assert(driver.character[17]==95 and driver.character[13]==540 and driver.character[15]==2)
	assert(driver.steering==[{"peer":41,"hp":27,"refresh":true}])
	game.apply_motion(driver.take_motion())
	assert(game.players[41].hp==27 and game.players[41].point==Vector2(790,220))
	assert(game.hero==Vector2(540,80) and not driver.revival)

func totals(id:int,hp:int,limit:int) -> PackedByteArray:
	return frame(166,Codec.encode("sprite_life_change_data",{1:id,2:hp,5:limit}))

func check_population_health(driver:Sink,game:Game):
	var pop = driver.population
	driver.ingest(frame(122,Codec.encode("monster_data",{1:101,2:"M",6:81,7:72,8:3,9:62,10:90})))
	driver.ingest(life(101,21))
	assert(pop.monsters[101][9]==21 and pop.stage.pending[0][9]==21)
	driver.advance_monsters(5)
	assert(pop.drain().units.size()==1)
	driver.ingest(life(101,19))
	assert(pop.changed and pop.stage.live[101][9]==19)
	assert(pop.monsters[101][10]==90 and pop.monsters[101][6]==81 and pop.monsters[101][8]==3)
	pop.drain()
	driver.ingest(life(101,19)+life(40,21))
	assert(not pop.changed and not driver.steering and driver.bots[40][16]!=21)
	driver.ingest(life(101,0))
	assert(not pop.drain().units)
	driver.ingest(life(101,55)+totals(101,60,95))
	assert(pop.monsters[101][9]==60 and pop.monsters[101][10]==95 and pop.stage.live[101][9]==0)
	driver.ingest(frame(119,Codec.encode("monster_realive_data",{1:101,2:11,3:24,4:3,5:4,6:80})))
	assert(pop.drain().units.size()==1 and pop.stage.live[101][9]==80 and pop.stage.live[101][4]==4)
	driver.take_motion()
	driver.ingest(totals(40,22,77))
	game.apply_motion(driver.take_motion())
	assert(driver.bots[40][16]==22 and driver.bots[40][17]==77 and game.players[40].hp==22)
	driver.ingest(life(41,0))
	game.apply_motion(driver.take_motion())
	driver.ingest(life(41,16))
	game.apply_motion(driver.take_motion())
	assert(driver.peers[41][16]==16 and game.players[41].hp==0)
	driver.ingest(frame(127,"101:2".to_utf8_buffer())+life(101,10))
	assert(not pop.monsters.has(101) and not pop.stage.live.has(101))

	# A unit first reported dead has no pending scene slot.
	driver.ingest(frame(122,Codec.encode("monster_data",{1:151,9:0,10:90})))
	var revive := frame(119,Codec.encode("monster_realive_data",{1:151,2:7,3:8,5:2,6:25}))
	driver.ingest(revive+revive)
	assert(pop.stage.pending.size()==1)
	driver.advance_monsters(10)
	assert(pop.stage.live[151][9]==25 and pop.stage.live[151][4]==2)
