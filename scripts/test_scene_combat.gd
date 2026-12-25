extends SceneTree

class Sink extends "res://src/infra/network/driver/session.gd":
	func request(command:int,_body:String) -> PackedByteArray:
		assert(command==106)
		return str(role_id).to_utf8_buffer()

	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

const Codec = preload("res://src/infra/network/driver/proto.gd")
const Wire = preload("res://tests/social_wire.gd")
const World = preload("res://src/game/field.gd")

func _initialize():
	verify.call_deferred()

func packet(command:int,name:String,data:Dictionary) -> PackedByteArray:
	return Wire.frame(command,Codec.encode(name,data))

func verify():
	var d := Sink.new()
	d.role_id = 7
	d.map_id = 6
	d.active = true
	d.character = {1:7,16:100,36:[]}
	d.peers[8] = {1:8,16:90}
	d.bots[9] = {1:9,16:70}
	d.population.monsters[80] = {1:80,6:110,7:210,9:120}
	assert(verify_attributes(d))
	assert(verify_bot_results(d))
	assert(verify_results(d))
	assert(await verify_transfer(d))
	d.free()
	print("PASS scene combat, actor attributes, guild ranks and portal handoff")
	quit()

func verify_attributes(d):
	d.ingest(Wire.frame(50122,"7:34:3:11:1:4")+Wire.frame(50122,"8:23:1:16:2:5"))
	d.ingest(Wire.frame(50122,"9:15:1:1:1:2")+Wire.frame(50122,"8:99:4:12:8:bad"))
	assert([d.character[6],d.character[38],d.character[8],d.character[39],d.character[62]]==[34,3,11,1,4])
	assert([d.peers[8][6],d.peers[8][38],d.peers[8][8],d.peers[8][39],d.peers[8][62]]==[23,1,16,2,5])
	assert(not d.bots[9].has(38))
	for id in [7,8,9,80]:
		d.ingest(Wire.frame(151,"%d:2:3"%id)+Wire.frame(152,"%d:4"%id))
		d.ingest(packet(166,"sprite_life_change_data",{1:id,2:91,3:92,4:93,5:100,6:101,7:102}))
	assert(d.character[10]==2 and d.character[11]==4 and d.character[51]==3)
	assert(d.peers[8][10]==2 and d.peers[8][11]==4 and d.peers[8][51]==3)
	assert(d.population.monsters[80][12]==3 and d.population.monsters[80][10]==100)
	assert(d.bots[9][51]==3 and not d.bots[9].has(10) and not d.bots[9].has(11))
	assert([d.character[16],d.character[17],d.character[18],d.character[19],d.character[20],d.character[21]]==[91,100,92,101,93,102])
	for actor in [d.peers[8],d.bots[9]]:
		assert(actor[16]==91 and actor[17]==100 and not actor.has(18))
	return true

func verify_bot_results(d):
	# A bot can receive labels, but its health comes from the role update channel.
	var before:int = d.steering.size()
	var hp:int = d.bots[9][16]
	var batch := PackedByteArray()
	for row in [{1:7,2:9,3:1,5:0},{1:8,2:9,3:5,4:50,5:20},{1:7,2:999,3:4,4:33,5:7}]:
		Codec.append_value(batch,1,"skill_result",row)
	d.ingest(packet(45014,"skill_result",{1:7,2:9,3:5,4:30,5:40})+Wire.frame(45022,batch))
	var labels:Array = d.take_hits()
	assert(labels.size()==2 and labels[0].target==9 and labels[1].target==9)
	assert(labels[0].amount==30 and labels[0].kind==5 and labels[1].kind==1)
	assert(not labels[0].monster and not labels[0].leader and not labels[0].taken)
	assert(d.bots[9][16]==hp and d.steering.size()==before)
	return true

func verify_results(d):
	var hits := PackedByteArray()
	for row in [{1:80,2:7,3:4,4:31,5:60},{1:80,2:8,3:5,4:10,5:81},{1:8,2:80,3:0,5:0}]:
		Codec.append_value(hits,1,"skill_result",row)
	d.ingest(packet(45014,"skill_result",{1:7,2:80,3:5,4:10,5:81})+Wire.frame(45022,hits))
	assert(d.character[16]==60 and d.peers[8][16]==81 and d.population.monsters[80][9]==81)
	assert(d.hits.size()==2 and d.hits[0].target==80 and d.hits[1].target==7)
	d.ingest(packet(123,"scmap_change",{1:7,3:12,7:5,8:10}))
	assert(d.hits.size()==2 and not d.transfer)
	return true

func verify_transfer(d):
	d.level_events.append(86)
	var before := packet(45010,"g2_c_use_skill",{1:7,2:1,3:77,4:40,5:60})
	before += packet(45012,"g2_c_create_bullet",{1:7,2:77})
	before += packet(45013,"g2_c_bullet_explode",{1:7,2:77})
	before += packet(45015,"g2_c_sprite_buff",{1:7,2:77,3:21,7:1})
	before += packet(45015,"g2_c_sprite_buff",{1:8,2:18,3:23,7:1})
	d.ingest(before+packet(123,"scmap_change",{1:7,3:12,7:2}))
	assert(not d.transfer and d.hits and d.casts and d.skill_events and d.flights and d.bursts)
	assert(d.status_events.size()==1 and d.aura_events.size()==2)
	d.ingest(packet(45010,"g2_c_use_skill",{1:7,2:1,3:77,4:40,5:60})+packet(123,"scmap_change",{1:7,3:12,4:1200,5:980,7:-1}))
	assert(d.transfer and d.spawn==Vector2(1200,980))
	var game := World.new()
	root.add_child(game)
	game.hero = d.spawn
	game.motion.path = [Vector2(1400,1000)]
	game.receive_casts({"hits":d.take_hits(),"casts":d.take_casts(),"local_id":7})
	assert(game.hero==d.spawn and not game.striking and game.motion.path.size()==1,"An old cast moved the player or stopped the new route")
	game.free()
	assert(not d.take_skill_events() and not d.take_flights() and not d.take_bursts())
	assert(not d.take_levels())
	assert(d.character[16]==60 and d.character[38]==3 and d.character[36][0][1]==77)
	assert(d.status_events.size()==1 and d.aura_events.size()==1 and d.aura_events[0][1]==7)
	d.transfer = false
	preload("res://tests/entry_ready.gd").prepare(d.entry,d.role_id,Codec)
	assert(await d.begin_play())
	d.ingest(packet(45010,"g2_c_use_skill",{1:7,2:3,3:78,4:1210,5:985}))
	assert(d.take_casts()[0].point==Vector2(1210,985))
	return true
