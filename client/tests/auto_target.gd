extends RefCounted

static func frame(body:String) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(6)
	bytes.append_array(body.to_utf8_buffer())
	bytes.encode_u32(0,bytes.size()-4)
	bytes.encode_u16(4,50139)
	return bytes

static func mob(x:int,hp:int,type:int,code:=23) -> Dictionary:
	return {6:x,7:0,9:hp,11:code,12:1,17:type}

static func state() -> Dictionary:
	return {"camp":0,"nearby":{3:{4:2,10:3},4:{4:3,10:3},5:{4:3,10:3}},
		"relation":{10:3},"members":{},"hostile":{},"duel_id":-1,"faction":1,
		"auto_config":{1:{8:true,9:false,10:false},3:{3:1,6:false,7:false}},
		"monsters":{21:mob(5,40,3),22:mob(25,10,0),23:mob(45,1,5),24:mob(4,1,10)},
		"vitals":{"values":[50,40,30]},"learned":[{2:1,3:1,4:0,5:0,6:0}],
		"route":0,"now":0,"hits":[],"casts":[],"attackers":[]}

static func people() -> Dictionary:
	return {3:{"point":Vector2(10,0),"hp":10},4:{"point":Vector2(20,0),"hp":50},5:{"point":Vector2(30,0),"hp":30}}

static func run(root,Target,Hunt,Field,Spells,Driver):
	check_ties(Target)
	var target = Target.new()
	var driver = Driver.new()
	driver.role_id = 9
	driver.active = true
	driver.ingest(frame("8:3")+frame("9:x")+frame("9:3:4")+frame("9:4")+frame("9:5"))
	assert(driver.duel.take_attackers()==[4,5] and not driver.duel.take_attackers())
	driver.free()
	var data := state()
	var actors := people()
	var factions := {"1":{"Elemental":1},"2":{"Elemental":2},"3":{"Elemental":3}}
	var hero := Vector2.ZERO
	assert(target.find(data,actors,hero,true,factions,false,40)==21)
	assert(target.find(data,actors,hero,false,factions,true,40)==-1)
	data.auto_config[3][6] = true
	assert(target.find(data,actors,hero,true,factions,false,40)==3)
	data.auto_config[3][7] = true
	assert(target.find(data,actors,hero,true,factions,false,40)==22)
	assert(target.find(data,actors,hero,true,factions,false,45)==23)
	assert(target.find(data,actors,hero,true,factions,false,45,{23:true},22)==3)
	for type in range(11):
		var check := state()
		check.monsters = {8:mob(33,20,type)}
		check.auto_config[3][6] = true
		assert(target.find(check,{},hero,false,{},false,50)==(8 if type in [0,5,6,8,9] else -1))
	var hunt = Hunt.new()
	data.monsters[25] = mob(12,1,0,77)
	assert(hunt.target(data.monsters,23,0,hero,{},6,data.auto_config)==21)
	assert(hunt.target(data.monsters,23,0,hero,{},45,data.auto_config)==23)
	assert(hunt.target({1:mob(801,1,1)},23,0,hero)==-1)
	assert(hunt.target({1:mob(801,1,1)},23,0,hero,{},802)==1)
	data.auto_config[1][9] = true
	assert(target.find(data,actors,hero,true,factions,true,45)==3)
	data.auto_config[1][10] = true
	# Both selected: false before true, then HP descending. Without a
	# range, the Unity fallback ignores both preferences.
	assert(target.find(data,actors,hero,true,factions,true,45)==4)
	assert(target.find(data,actors,hero,true,factions,true,-1)==3)
	data.auto_config[1][9] = false
	assert(target.find(data,actors,hero,true,factions,true,45)==4)
	data.members[4] = {}
	assert(target.find(data,actors,hero,true,factions,true,45)==5)
	target.force(10,5,actors,true,true)
	target.force(10,5,actors,false,false)
	assert(target.attacker==-1)
	target.force(10,5,actors,true,false)
	actors[5].point.x = 599
	assert(target.find(data,actors,hero,true,factions,false,40,{5:true})==5)
	actors[5].point.x = 600
	assert(target.find(data,actors,hero,true,factions,false,40)==3)
	target.advance(20009)
	assert(target.attacker==5)
	target.advance(20010)
	assert(target.attacker==-1)
	target.force(30000,3,actors,true,false)
	actors[3].hp = 0
	target.find(data,actors,hero,true,factions,false,40)
	assert(target.attacker==-1)
	var x := state()
	target.reset()
	assert(target.choose(0,x,{},hero,false,{},false,50)==21)
	target.failed = 21
	assert(target.choose(200,x,{},hero,false,{},false,50)==22)
	x.auto_config[3][3] = 2
	x.monsters[22][9] -= 1
	assert(target.choose(400,x,{},hero,false,{},false,50)==21)
	print("PASS 50139, forced expiry, boss and quest predicates, dual ordering, exclusions")
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = hero
	game.map_id = 6
	game.tables = {"rules":{"6":{"AllowPK":true}}}
	game.visuals = {"factions":factions}
	game.spells = Spells.new({"skills":{"1":{"ID":1,"Type":5,"AttackRadius":45,"IsSkillNoTarget":false,
		"TargetType":"enemy","WeaponLimit":0,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}},"curves":{}})
	game.players = people()
	game.bar = [1]
	check_manual(game,state())
	game.skill_buttons.mode = game.skill_buttons.PK
	x.auto_config[1][10] = true
	x.auto_config[1][9] = true
	game.tick_auto_button(x)
	assert(game.casting.selected==4 and game.sprite_index.marked!=4)
	# LeaderUseSkill searches again for a live peer in PK mode.
	assert(game.cast_step(x).target==3 and game.sprite_index.marked==3)
	game.casting.resolve(0)
	game.interrupt_activity()
	game.skill_buttons.mode = game.skill_buttons.FARM
	game.skill_buttons.next_attack = 0
	x.attackers = [5]
	assert(game.cast_step(x).target==5)
	assert(game.auto_target.attacker==5)
	game.casting.resolve(0)
	x.attackers.clear()
	game.skill_buttons.next_attack = 0
	game.tick_auto_button(x)
	assert(game.casting.selected==5)
	game.players.clear()
	# An actor who vanishes before the attack is not a request to
	# silently redirect the same packet to the closest monster.
	assert(not game.cast_step(x) and not game.casting.waiting and game.auto_target.queued==-1)
	game.free()
	print("PASS automatic PK recheck, farm retaliation and target removed before cast")

static func check_manual(game,data:Dictionary):
	var cast = game.casting
	var skill:Dictionary = game.spells.skill(1)
	# Initial mode is not training. Even a valid closer monster gives way to a player.
	cast.selected = 21
	game.queue_cast(0)
	assert(game.cast_step(data).target==3 and game.relations.target==3)
	cast.resolve(0)
	game.toggle_combat(game.skill_buttons.FARM)
	game.toggle_combat(0)
	assert(game.combat.training and not game.skill_buttons.mode)
	cast.selected = 21
	game.queue_cast(0)
	assert(game.cast_step(data).target==21 and not game.relations.target)
	cast.resolve(0)
	# With no selection in training, the unrestricted search uses distance.
	cast.selected = -1
	game.queue_cast(0)
	assert(game.cast_step(data).target==21)
	cast.resolve(0)
	cast.selected = -1
	var drawn := {21:{"point":Vector2(50,0)}}
	assert(cast.choose_target(skill,data,game.hero,game.players,true,true,true,drawn).id==3)
	game.creatures = drawn
	var selection:Dictionary = game.targeting(data)
	assert(not data.has("creatures"))
	assert(game.auto_target.find(selection,{},game.hero,false,{},false,40)==22)
	assert(game.hunt.tick(1,false,{"type":"monster","id":23},selection,game.hero,false).attack==22)
	game.creatures = {}
	game.hunt.clear()
	assert(cast.choose_target(skill,data,game.hero,game.players,true,false,false,{}).id==-1)
	cast.selected = 21
	data.nearby[3][16] = 0
	game.players[4].dead = true
	game.players[5].point = Vector2(800,0)
	assert(cast.choose_target(skill,data,game.hero,game.players,true,false,true,{}).id==5)
	game.players[5].point = Vector2(801,0)
	assert(cast.choose_target(skill,data,game.hero,game.players,true,false,true,{}).id==21)
	assert(cast.choose_target(skill,data,game.hero,game.players,false,false,true,{}).id==21)
	var revive := {"Type":2,"TargetType":"revivable"}
	cast.selected = 3
	data.members[3] = {}
	assert(cast.choose_target(revive,data,game.hero,game.players,true,false,true,{}).id==3)
	game.players[5].point = Vector2(30,0)
	assert(cast.choose_target(revive,data,game.hero,game.players,true,false,true,{}).id==-1)
	assert(cast.choose_target(revive,data,game.hero,game.players,true,true,true,{}).id==3)
	# Type 2 skips automatic retargeting if the selected ally has already recovered.
	data.nearby[3][16] = 10
	assert(cast.choose_target(revive,data,game.hero,game.players,true,false,true,{}).id==3)
	game.players = people()
	game.toggle_combat(game.skill_buttons.PK)
	game.toggle_combat(0)
	assert(not game.combat.training)
	print("PASS manual target recheck, training memory, live HP, 800-unit range and revive")

static func check_ties(Target):
	var data := state()
	data.nearby.clear()
	data.monsters.clear()
	var actors := {}
	for id in range(1,18):
		actors[id] = {"point":Vector2(10,0),"hp":5}
		data.nearby[id] = {4:2,10:3}
	# Mono sorts before excluding the first actor, switching algorithms at 17.
	assert(Target.search(data,actors,Vector2.ZERO,true,{},45,true,true,0,{1:true},-1)==15)
	data.player_slots = range(17,0,-1)
	assert(Target.search(data,actors,Vector2.ZERO,true,{},45,true,true,0,{17:true},-1)==3)
	data.monsters = {2:mob(10,5,0),3:mob(10,5,0)}
	data.monster_slots = [3,2]
	assert(Target.search(data,{},Vector2.ZERO,false,{},45,false,false,23,{},-1)==3)
