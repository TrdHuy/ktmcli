extends SceneTree
const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

func _initialize():
	check_duel()
	var driver := Driver.new()
	driver.role_id = 1
	driver.character = {1:1,16:90}
	var frames = driver.combat_frames
	if frames.mode!="script":
		assert(frames.bridge and frames.codec)
	driver.population.monsters = {2:{6:50,7:30,9:20}}
	driver.peers = {3:{16:50}}
	var body := Proto.encode("skill_result",{1:1,2:2,3:1,4:13,5:7})
	driver.results_frame(45014,body)
	var hits := driver.take_hits()
	assert(hits.size()==1 and hits[0].point==Vector2(50,30) and hits[0].amount==13)
	assert(driver.population.monsters[2][9]==7)
	var batch := PackedByteArray()
	for id in [1,3,8]:
		Proto.append_value(batch,1,"skill_result",{1:2,2:id,3:1,4:5,5:31},true)
	driver.results_frame(45022,batch.compress(FileAccess.COMPRESSION_DEFLATE))
	assert(driver.character[16]==31 and driver.peers[3][16]==31)
	assert(driver.take_hits().size()==1)
	for code in [45014,45022]:
		assert(frames.decode(code,PackedByteArray([8])).is_empty())
	for id in [1,2,3]:
		var owner:Dictionary = driver.character if id==1 else (driver.population.monsters[2] if id==2 else driver.peers[3])
		for state in [1,1,0]:
			driver.status_frame(Proto.encode("g2_c_sprite_buff",{1:id,2:5,4:3000000000,7:state,8:"Thử"}))
			assert(owner[14 if id==2 else 36].size()==state)
	var skills := PackedByteArray()
	Proto.append_value(skills,1,"int",5)
	for id in [1,2]:
		Proto.append_value(skills,2,"skill_data",{2:id,4:100},true)
	assert(frames.update(driver.character,45000,skills))
	assert(driver.character[49]==5)
	assert(frames.update(driver.character,45011,Proto.encode("g2_c_skill_cooldown",{1:1,2:20000,3:400})))
	assert(frames.update(driver.character,45024,"1".to_utf8_buffer()))
	assert(driver.character[28][0][4]==20000 and driver.character[28][1][4]==0)
	assert(not frames.update(driver.character,45011,PackedByteArray([8])))
	print("PASS combat_frames ",frames.mode)
	driver.free()
	quit()

class Capture extends "res://infra/network/driver/session.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

func check_duel():
	var sender := Capture.new()
	sender.role_id = 9
	preload("res://tests/combat_order.gd").check_duel(sender,preload("res://infra/network/session.gd"))
	for text in ["9:1","9:3","9:-1","2:3","9:2147483648"]:
		sender.duel.receive(50139,text,[],[],9,false)
	assert(sender.duel.take_attackers()==[1,3])
	assert(sender.duel.take_attackers().is_empty())
	assert(sender.duel.take_result().is_empty())
	var tips := []
	assert(sender.duel.request({"role":2},{},tips).is_empty() and tips.size()==1)
	sender.free()
