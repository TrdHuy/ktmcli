extends RefCounted

static func frame(code:int,body:PackedByteArray) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(6)
	data.append_array(body)
	data.encode_u32(0,data.size()-4)
	data.encode_u16(4,code)
	return data

static func verify_wire(sender,code:int,text:String):
	var bytes:PackedByteArray = sender.frames.pop_front()
	for i in bytes.size():
		bytes[i] ^= 0x8c
	assert(bytes.decode_u16(4)==code and bytes.slice(11).get_string_from_utf8()==text)

static func check_duel(sender,Session):
	var service = Session.new()
	var original = service.driver
	service.driver = sender
	service.phase = "playing"
	# A role-entry reply can share the receive buffer with other packets.
	# Before PlayGame the duel handlers ignore them.
	sender.active = false
	sender.entered = false
	sender.ingest(frame(106,"9".to_utf8_buffer())+frame(50036,"75:An".to_utf8_buffer())+
		frame(50034,"75:An".to_utf8_buffer())+frame(50053,"75:An".to_utf8_buffer()),106)
	assert(sender.duel.opponent==-1 and not sender.duel.hostile and not sender.prompts and not sender.tips)
	sender.active = true
	sender.peers[75] = {1:75}
	service.perform("duel",{"role":75})
	verify_wire(sender,50034,"75")
	for ok in [false,true]:
		service.perform("duel",{"role":75,"accepted":ok})
		verify_wire(sender,50035,"75:"+str(int(ok)))
	service.perform("fight",{"role":75,"confirmed":false})
	assert(sender.frames.is_empty())
	service.perform("fight",{"role":75,"confirmed":true})
	verify_wire(sender,50052,"75")
	for code in [50034,50036,50053]:
		sender.ingest(frame(code,"75:An".to_utf8_buffer()))
	assert(sender.prompts.back()[4]=="Người chơi [An] muốn tỷ thí với bạn, đồng ý không?")
	assert(sender.duel.opponent==75 and sender.duel.hostile.has(75))
	assert(sender.tips.back()=="Bắt đầu tỷ thí với An!")
	sender.ingest(frame(50037,"9:75:An".to_utf8_buffer()))
	assert(sender.duel.opponent==-1 and sender.duel.hostile.has(75))
	assert(sender.tips.back()=="Kết thúc tỷ thí với An!")
	assert(sender.duel.take_result()=={"winner":9,"opponent":75})
	sender.ingest(frame(50054,"75:An".to_utf8_buffer()))
	assert(not sender.duel.hostile)
	service.free()
	original.free()
	print("PASS challenge, invitation response, duel results and hostility packets")

static func run(root,Field,Spells,config:Dictionary,Sender,codec,Session):
	var sender = Sender.new()
	sender.active = true
	sender.role_id = 9
	check_duel(sender,Session)
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(10,20)
	game.skill_buttons.mode = game.skill_buttons.FARM
	game.bar = [1]
	config[1][6] = 50
	config[3][5] = true
	game.spells = Spells.new({"skills":{
		"1":{"ID":1,"Type":5,"AttackRadius":100,"TargetType":"enemy","WeaponLimit":0,
			"FactionID":0,"RawPropertiesConfig":"","IsSkillNoTarget":false},
		"98":{"ID":98,"Type":2,"AttackRadius":520,"TargetType":"team","IsSkillNoTarget":true,
			"WeaponLimit":0,"FactionID":0,"RawPropertiesConfig":""}},"curves":{}})
	var state := {"role":9,"faction":5,"route":0,"group_id":-1,"auto_config":config,"now":0,
		"vitals":{"values":[30,100,100],"limits":[100,100,100]},"casts":[],"hits":[],"effects":[],
		"goods":[],"monsters":{1:{6:20,7:20,9:7,11:2,12:1,17:0}},"camp":0,
		"learned":[{2:1,3:1,4:0,5:0,6:0},{2:98,3:1,4:0,5:0,6:0}],
		"gather_points":{7:{1:7,2:20016,4:50,5:20}}}
	assert(not game.receive_casts(state))
	game.conditions.change({2:9,3:1.0,4:1},game.hero,game.motion)
	assert(not game.prepare_support(state,0) and not game.casting.waiting)
	game.conditions.advance(1.0)
	var action:Dictionary = game.prepare_support(state,game.aid.healer_at)
	assert(action.skill==98 and game.casting.waiting)
	assert(not game.quest_action(state,0) and not game.camp.busy())
	var ack := frame(45009,codec.encode("g2_c_use_skill_result",{1:3,2:10,3:20}))
	var broadcast := frame(45010,codec.encode("g2_c_use_skill",{1:9,2:3,3:98,4:10,5:20}))
	sender.ingest(broadcast)
	state.casts = sender.take_casts()
	assert(not game.receive_casts(state) and not game.casting.waiting and game.striking)
	assert(game.skill_timing.regular>=0 and not game.skill_finished(game.skill_timing.regular))
	assert(game.skill_finished(game.skill_timing.regular+800))
	assert(not game.quest_action(state,game.skill_timing.regular))
	# Cancelling local input leaves an outstanding server request intact.
	game.casting.waiting = true
	game.interrupt_activity()
	assert(game.casting.waiting and not game.skill_buttons.mode)
	sender.ingest(ack)
	state.casts = sender.take_casts()
	assert(game.receive_casts(state).warning=="Nội lực không đủ!" and not game.casting.waiting)
	assert(not game.quest_action(state,3000) and not game.casting.quest and not game.motion.path)
	game.casting.waiting = true
	sender.ingest(ack+broadcast)
	state.casts = sender.take_casts()
	assert(game.receive_casts(state).has("warning") and not game.casting.waiting)
	game.casting.waiting = true
	sender.ingest(broadcast+ack)
	state.casts = sender.take_casts()
	assert(game.receive_casts(state).has("warning") and not game.casting.waiting)
	game.casting.waiting = true
	sender.ingest(frame(45009,codec.encode("g2_c_use_skill_result",{1:0,2:10,3:20})))
	state.casts = sender.take_casts()
	assert(not game.receive_casts(state) and not game.casting.waiting)
	game.striking = false
	game.casting.waiting = true
	sender.ingest(frame(45010,codec.encode("g2_c_use_skill",{1:9,2:3,3:999,4:10,5:20})))
	state.casts = sender.take_casts()
	assert(not game.receive_casts(state) and game.casting.waiting and not game.striking)
	game.alive = false
	sender.ingest(broadcast)
	state.casts = sender.take_casts()
	assert(not game.receive_casts(state) and game.casting.waiting)
	assert(game.queue_cast(0)==game.casting.DEAD)
	game.casting.waiting = false
	game.alive = true
	game.skill_timing.regular = -1
	game.loot.selling = true
	assert(game.queue_cast(0)==game.casting.STALL and game.casting.pending==-1)
	game.loot.selling = false
	# The skill button checks positive movement before its action warning.
	# Root still permits items, but cannot start a cast even within range.
	for key in [2,6,9,10,12,13,14,15,18]:
		game.conditions.change({2:key,3:1.0,4:1,5:10,6:20},game.hero,game.motion)
		assert(game.conditions.action_allowed()==(key==9))
		for distance in [300,20]:
			state.monsters[1][6] = distance
			assert(game.queue_cast(0).is_empty() and game.casting.pending==-1)
			assert(not game.attack_step(state) and game.casting.chasing==-1 and not game.casting.waiting)
		game.conditions.advance(1.0)
	# A late status can arrive after tapping but before the queued send.
	assert(not game.queue_cast(0) and game.casting.pending==1)
	game.conditions.change({2:9,3:1.0,4:1},game.hero,game.motion)
	assert(not game.attack_step(state) and game.casting.pending==-1 and not game.casting.waiting)
	game.conditions.advance(1.0)
	assert(not game.attack_step(state))
	assert(not game.queue_cast(0))
	assert(game.attack_step(state).skill==1 and game.casting.waiting)
	check_refresh(game)
	game.free()
	sender.free()
	print("PASS combat order, heal before camp, animation versus result, cancellation and both packet orders")

static func check_refresh(game):
	var magic = game.magic
	magic.clear()
	var points := {9:Vector2(100,200)}
	var hit := {2:17,3:0,4:0,5:0.0,6:9}
	var shot := {1:1,2:99,3:0,4:0,5:0,6:0,7:-1,8:0,9:45.0,10:true,11:0.0}
	magic.burst(hit,points,60,false)
	var old:Dictionary = magic.take()
	magic.spawn(shot,points,60,false)
	magic.cast(9,{"CastEffectID":42,"MaleCastSound":"spell"},0,60,false)
	magic.sounds["hit"] = 1
	assert(magic.running and magic.motion and magic.voices and magic.auras)
	game.session({"phase":"loading_region","local_id":9})
	assert(not magic.running and not magic.motion and not magic.voices and not magic.auras)
	assert(not magic.pending and not magic.sounds and not magic.clips)
	magic.burst(hit,points,60,false)
	magic.complete(old,{"frames":[1],"image":null})
	assert(magic.pending.has(old.key) and not magic.clips)
	magic.spawn(shot,points,60,false)
	shot[1] = 2
	shot.ground = true
	magic.spawn(shot,points,60,false)
	for i in 1800:
		magic.advance(1.0/60,points)
		if i==178:
			assert(magic.running.size()==1)
		if i==179:
			assert(not magic.running)
		if i==299:
			assert(magic.motion.size()==1 and magic.motion[0].uid==2)
	assert(not magic.motion)
	print("PASS scene refresh, late same-resource completion, 3/5/30 second cleanup at 60 Hz")
