extends RefCounted

static func frame(code:int,data:PackedByteArray) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(6)
	bytes.append_array(data)
	bytes.encode_u32(0,bytes.size()-4)
	bytes.encode_u16(4,code)
	return bytes

static func run(root,Field,Spells,Driver,codec,Quick):
	var driver = Driver.new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7}
	var list := PackedByteArray()
	codec.append_value(list,1,"int",8)
	for id in [11,12]:
		codec.append_value(list,2,"skill_data",{2:id,3:1,4:1000,5:2000})
	var start := 63870566522893
	driver.ingest(frame(45000,list)+frame(45011,codec.encode("g2_c_skill_cooldown",{1:12,2:start,3:3210})))
	var skills:Array = driver.character[28]
	assert(driver.character[49]==8 and skills[1][4]==start and skills[1][5]==3210)
	assert(Quick.cooldown(skills,12,start+3209).left==0.001)
	assert(Quick.cooldown(skills,12,start+3210).left==0)
	driver.ingest(frame(45011,codec.encode("g2_c_skill_cooldown",{1:33,2:start,3:2000})))
	assert(skills.size()==2 and skills[0][4]==1000)
	driver.ingest(frame(45024," 12 :bad".to_ascii_buffer()))
	assert(skills[0][4]==0 and skills[1][4]==start)
	driver.ingest(frame(45024,PackedByteArray()))
	assert(skills[1][4]==0 and skills[1][5]==3210)
	assert(Quick.cooldown(skills,12,start).left==0)
	var entry := {1:11,2:start,3:5000,4:1}
	driver.ingest(frame(110,codec.encode("role_data_mini",{2:9,3:"A",8:20,9:10,11:100,13:[entry]})))
	driver.player_stage.advance(5,driver.steering)
	driver.population.monsters[20] = {1:20,6:1,7:2,8:0,9:100,13:100,14:[entry],17:0}
	var game = Field.new()
	root.add_child(game)
	game.spells = Spells.new({"skills":{"11":{"StateEffectID":80},"12":{"StateEffectID":81}}})
	game.players[9] = {"hp":100}
	var state := {"rate":60,"now":start+1000,"local_id":7,"monsters":driver.population.monsters,
		"casts":[],"hits":[],"steering":driver.take_motion()}
	game.receive_casts(state)
	game.creature_step(state,0)
	for id in [9,20]:
		assert(game.magic.auras[Vector2i(id,80)].time==4.0)
	var add := {1:7,2:11,3:80,4:start,5:-1,6:5,7:1,8:"private"}
	for id in [7,9,20]:
		add[1] = id
		var packet := frame(45015,codec.encode("g2_c_sprite_buff",add))
		driver.ingest(packet+packet)
	assert(driver.take_auras().size()==6 and driver.take_status().size()==2)
	assert(driver.character[36].size()==1 and driver.character[36][0][6]=="private")
	for entries in [driver.peers[9][36],driver.population.monsters[20][14]]:
		assert(entries.size()==1 and entries[0][4]==5 and entries[0][3]==-1 and entries[0][6]==null)
	game.magic.recover_buffs(7,driver.character[36],game.spells.data.skills,start+99999,60)
	assert(game.magic.auras[Vector2i(7,80)].time==-1)
	game.magic.recover_buffs(30,[entry],game.spells.data.skills,start+5000,60)
	assert(not game.magic.auras.has(Vector2i(30,80)))
	add[1] = 31
	driver.ingest(frame(45015,codec.encode("g2_c_sprite_buff",add)))
	assert(not driver.take_auras() and not driver.take_status())
	add[7] = 0
	for id in [7,9,20]:
		add[1] = id
		driver.ingest(frame(45015,codec.encode("g2_c_sprite_buff",add)))
	assert(not driver.character[36] and not driver.peers[9][36] and not driver.population.monsters[20][14])
	state.auras = driver.take_auras()
	state.steering = []
	game.receive_casts(state)
	assert(not game.magic.auras and driver.take_status().size()==1)
	for id in [7,9,20]:
		driver.ingest(frame(45020,codec.encode("g2_c_fly_to_position",{1:id,2:90,3:40,4:1.0,5:3})))
		driver.ingest(frame(45025,codec.encode("g2_c_attack_speed_changed",{1:id,2:77,3:85})))
	assert(driver.take_motion().size()==2 and driver.population.monsters[20][15]==77)
	for role in [driver.character,driver.peers[9]]:
		assert(role[13]==90 and role[14]==40 and role[48]==77 and role[55]==85)
	game.free()
	driver.free()
	print("PASS skill sync, long cooldown, exclusions, private and nearby effects, flight and speed")
