extends RefCounted

static func learned(id:int) -> Dictionary:
	return {2:id,3:1,4:0,5:0,6:0}

static func snapshot() -> Dictionary:
	return {"group_id":8,"role":9,"faction":5,"route":0,"now":9000,"learned":[learned(98),learned(110)],
		"members":{7:{"name":"A","hp":49,"max_hp":100},8:{"name":"B","hp":0,"max_hp":100}},
		"vitals":{"values":[49,600,100],"limits":[100,1000,100]},
		"nearby":{},"duel_id":-1,"hostile":{},"relation":{10:0},"effects":[],
		"auto_config":{1:{5:true,6:50,7:true}},"casts":[],"hits":[],"monsters":{},"camp":0}

static func setup(root,Field,book):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(20,40)
	game.motion.facing = 6
	game.map_id = 6
	game.tables = {"rules":{"6":{"AllowPK":true}}}
	game.spells = book
	game.casting.selected = 56
	game.relations.target = 90
	game.players = {7:{"point":game.hero+Vector2(599,0),"hp":49},8:{"point":game.hero+Vector2(499,0),"hp":0}}
	return game

static func verify(transport,codec,action:Dictionary,id:int,target:int):
	assert(action.has("skill") and transport.cast(action))
	var packet:PackedByteArray = transport.frames.pop_front()
	for i in packet.size():
		packet[i] ^= 0x8c
	assert(packet.decode_u16(4)==45009 and packet.decode_u32(0)==packet.size()-4)
	var request = codec.decode("c2_g_use_skill",packet.slice(11))
	assert(request=={1:id,2:6,3:target,4:20,5:40})

static func check_wire(root,Field,book,Sender,codec):
	var game = setup(root,Field,book)
	var transport = Sender.new()
	transport.active = true
	var state := snapshot()
	assert(not game.auto_support(state,0))
	game.skill_buttons.mode = game.skill_buttons.FARM
	game.conditions.active[6] = true
	assert(not game.auto_support(state,0) and game.aid.healer_at==0)
	game.conditions.active.clear()
	# A nearby teammate triggers the team-wide heal, but is not the wire target.
	# Nga My đang kéo cần vẫn cứu đồng đội (KiemTheMobile#530).
	game.pad.intent = Vector2.RIGHT
	verify(transport,codec,game.auto_support(state,0),98,-1)
	game.pad.intent = Vector2.ZERO
	assert(game.aid.drain()==["Thực hiện buff máu cho đồng đội: A","Đã hồi sinh cho đồng đội: B"])
	assert(game.casting.selected==56 and game.relations.target==90)
	assert(not game.auto_support(state,999))
	game.players.erase(7)
	game.players[8].point.x += 1
	game.casting.resolve(0)
	assert(not game.auto_support(state,1000) and not game.aid.drain())
	game.players[8].point.x -= 1
	verify(transport,codec,game.auto_support(state,2000),110,8)
	assert(game.aid.drain()==["Đã hồi sinh cho đồng đội: B"])
	# Timer advances even while waiting. No queued resurrection on a stale role.
	assert(not game.auto_support(state,3000) and game.aid.healer_at==4000)
	game.casting.resolve(0)
	game.players[8].hp = 1
	assert(not game.auto_support(state,3001))
	# The live actor has revived but the party HP snapshot is still zero.
	# Unity now heals the team instead of reusing the resurrection.
	verify(transport,codec,game.auto_support(state,4000),98,-1)
	game.casting.resolve(0)
	state.learned = [learned(98)]
	game.players[8].hp = 0
	assert(not game.auto_support(state,5000))
	state.group_id = -1
	state.vitals.values[1] = 99
	assert(not game.auto_support(state,6000))
	state.vitals.values[1] = 100
	verify(transport,codec,game.auto_support(state,7000),98,-1)
	assert(game.aid.drain().back()=="Tự buff máu cho bản thân")
	game.casting.resolve(0)
	state.learned[0][4] = 9000
	state.learned[0][5] = 500
	assert(not game.auto_support(state,8000))
	assert(game.aid.drain()==["Tự buff máu cho bản thân","Kỹ năng đang trong trạng thái phục hồi!"])
	game.skill_buttons.mode = 0
	game.reached = 97
	game.tasks.start(game.tasks.definitions,[{2:97,3:0}],[])
	game.objective = {"type":"monster"}
	state.now = 9500
	verify(transport,codec,game.auto_support(state,9000),98,-1)
	assert(game.casting.selected==56 and game.relations.target==90)
	transport.free()
	game.free()
	print("PASS 45009 heal and revive packets, range, costs, stale target and quest")

static func check_unavailable_hp(aid):
	var state := snapshot()
	var players := {7:{"point":Vector2.ONE,"hp":10}}
	state.members[7].max_hp = 0
	assert(aid.patients(98,state,players,Vector2.ZERO).is_empty())
	state.members[7].max_hp = 100
	assert(aid.recipient(98,state,players,Vector2.ZERO)==7)
	state.group_id = -1
	state.vitals.limits[0] = 0
	assert(aid.patients(98,state,players,Vector2.ZERO).is_empty())
	state.vitals.limits[0] = 100
	assert(aid.recipient(98,state,players,Vector2.ZERO)==9)

static func run(root,Field,Spells,Sender,codec):
	var data := {"skills":{},"curves":{"heal":{"1281":{"1":[0,1,[100]]}}}}
	for id in [98,110,839,861,120,121]:
		data.skills[str(id)] = {"ID":id,"Type":2,"AttackRadius":520,"TargetType":{98:"team",110:"revivable"}.get(id,"self"),
			"IsSkillNoTarget":id!=110,"WeaponLimit":0,"FactionID":0,"SubID":0,"SkillCostType":1,
			"RawPropertiesConfig":"heal" if id==98 else ""}
	var book = Spells.new(data)
	check_wire(root,Field,book,Sender,codec)
	# The normal attack picker must not reserve the same frame first.
	var first = setup(root,Field,book)
	check_unavailable_hp(first.aid)
	first.skill_buttons.mode = first.skill_buttons.FARM
	first.bar = [120]
	var fight := snapshot()
	fight.monsters[55] = {6:23,7:41,9:50,12:1,17:0}
	var initial:Dictionary = first.cast_step(fight)
	assert(initial.skill==98 and initial.target==-1 and first.casting.pending==-1)
	assert(first.casting.selected==56 and first.casting.waiting)
	first.free()
	var game = setup(root,Field,book)
	game.skill_buttons.mode = game.skill_buttons.PK
	var state := snapshot()
	state.auto_config[1][5] = false
	state.nearby[45] = {10:3}
	state.duel_id = 45
	game.players[45] = {"point":game.hero+Vector2(800,0),"hp":10}
	assert(not game.auto_support(state,0))
	assert(game.aid.drain()==["Đã hồi sinh cho đồng đội: B","Không tìm thấy mục tiêu xung quanh!"])
	game.players[45].point.x += 1
	assert(game.auto_support(state,1000).target==8)
	game.casting.resolve(0)
	state.auto_config[1][7] = false
	assert(not game.auto_support(state,2000))
	state.auto_config[1][5] = true
	game.players[7].point.x += 1
	assert(not game.auto_support(state,3000) and game.aid.drain().back()=="Thực hiện buff máu cho đồng đội: A")
	state.learned = [learned(839),learned(861),learned(120),learned(121)]
	state.effects = [{1:120}]
	state.faction = 1
	assert(not game.auto_support(state,9999))
	# Đang kéo cần thì hoãn buff, thả ra là buff.
	game.pad.intent = Vector2.RIGHT
	assert(not game.auto_support(state,10000) and not game.casting.waiting)
	game.pad.intent = Vector2.ZERO
	var buff:Dictionary = game.auto_support(state,10000)
	assert(buff.skill==121 and buff.target==-1 and game.casting.selected==56)
	game.casting.resolve(0)
	state.effects.append({1:121})
	assert(not game.auto_support(state,20000))
	state.effects = []
	state.learned[2][3] = 0
	state.learned[3][4] = 9000
	state.learned[3][5] = 1000
	assert(not game.auto_support(state,30000))
	state.now = 10000
	assert(game.auto_support(state,40000).skill==121)
	game.loot.selling = true
	assert(not game.auto_support(state,50000) and not game.skill_buttons.mode)
	game.free()
	print("PASS positive buffs, notices, server effects, cooldowns, PK and toggle gates")
