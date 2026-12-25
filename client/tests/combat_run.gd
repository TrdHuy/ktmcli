extends RefCounted

class Terrain:
	func walkable(_point:Vector2) -> bool: return true
	# An open map of 256 by 256 cells.
	func ground() -> Array:
		var mask := PackedByteArray()
		mask.resize(65536)
		mask.fill(1)
		return [mask,256,Vector2i(256,256)]
	func journey(origin:Vector2,target:Vector2,_hero:Vector2):
		return {"path":[origin,target],"origin":origin,"target":target}

static func run(root,Field,Spells,config:Dictionary):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.terrain = Terrain.new()
	game.hero = Vector2(100,100)
	game.bar = [1]
	game.train_skills = [2,3,4]
	game.duel_skills = [3,2]
	config[3][10] = true
	config[1][19] = true
	config[3][5] = false
	var state := {"role":20,"auto_config":config,"camp":1,"faction":0,"route":0,"goods":[],
		"monsters":{7:{6:110,7:100,9:100,11:99,12:2,17:0}},"now":100,"learned":[],
		"vitals":{"values":[25,50,50]},"hits":[],"casts":[],"riding":false}
	var skills := {}
	for id in [1,2,3,4]:
		skills[str(id)] = {"ID":id,"Type":5,"WeaponLimit":0,"FactionID":0,"TargetType":"enemy",
			"RawPropertiesConfig":str(id),"SkillCostType":1,"IsSkillNoTarget":false,"AttackRadius":100}
		state.learned.append({2:id,3:1 if id!=4 else 0,4:0,5:0,6:0})
	game.spells = Spells.new({"skills":skills,"curves":{"2":{"1281":{"1":[0,1,[50]]}}}})
	game.skill_buttons.mode = game.skill_buttons.FARM
	for i in 4:
		game.tick_auto_button(state,i*200)
		assert(game.casting.pending==2+i%2)
		assert(game.attack_step(state).skill==2+i%2)
		game.casting.resolve(0)
	assert(game.combat.priority=={2:2,3:2})
	state.vitals.values[1] = 49
	game.tick_auto_button(state,800)
	assert(game.casting.pending==3)
	game.casting.reset()
	state.learned[2][5] = 200
	game.tick_auto_button(state,1000)
	assert(game.casting.pending==1)
	game.casting.reset()
	# Unity leaves the main skill override set until the combat coroutine restarts.
	state.now = 500
	game.tick_auto_button(state,1200)
	assert(game.casting.pending==1)
	# Auto fight stays quiet about a skill it cannot cast yet; the player's own tap is still answered (#260).
	const COOLING := "Kỹ năng đang trong trạng thái phục hồi!"
	state.learned[0][5] = 9000
	assert(game.attack_step(state).is_empty() and game.casting.pending==-1 and not game.casting.waiting)
	for mode in [game.skill_buttons.FARM,game.skill_buttons.PK]:
		game.skill_buttons.mode = mode
		game.casting.pending = 1
		game.casting.selected = 7
		game.auto_target.queued = 7
		assert(game.attack_step(state).is_empty() and game.auto_target.queued==-1)
		game.casting.pending = 1
		assert(game.attack_step(state).get("warning")==COOLING)
	state.learned[0][5] = 0
	game.interrupt_activity()
	game.skill_buttons.mode = game.skill_buttons.PK
	game.tick_auto_button(state,1400)
	assert(game.combat.chosen==3 and game.combat.fallback==-1)
	state.vitals.values[1] = 50
	game.interrupt_activity()
	game.skill_buttons.mode = game.skill_buttons.FARM
	skills["2"].HorseLimit = true
	state.riding = true
	assert(game.tick_auto_button(state,1500)=={"dismount":true})
	state.riding = false
	game.tick_auto_button(state,1999)
	assert(game.casting.pending==-1)
	game.tick_auto_button(state,2000)
	assert(game.casting.pending==2)
	game.interrupt_activity()
	game.reached = 97
	game.objective = {"type":"monster","id":99}
	game.tasks.start(game.tasks.definitions,[{2:97,3:0}],[])
	game.quest_action(state,3000)
	assert(game.casting.quest==97 and game.casting.pending==2 and game.casting.selected==7)
	assert(game.combat.priority[2]==0)
	assert(game.attack_step(state).skill==2 and game.combat.priority[2]==1)
	game.casting.resolve(0)
	state.learned[2][5] = 9000
	state.learned[1][5] = 9000
	game.casting.queue_quest(97,99,7,2)
	assert(game.attack_step(state).is_empty() and not game.casting.quest)
	state.learned[2][5] = 200
	state.learned[1][5] = 0
	game.quest_action(state,3200)
	assert(game.casting.pending==3 and game.combat_indicator()==game.skill_buttons.FARM)
	game.toggle_combat(game.skill_buttons.FARM)
	assert(not game.combat_indicator() and not game.reached and not game.casting.quest)
	assert(not game.combat.mode and not game.casting.quest and not game.skill_buttons.mode)
	state.monsters.clear()
	for cancel in ["no","stop","stick","region","mode"]:
		game.interrupt_activity()
		game.skill_buttons.mode = game.skill_buttons.FARM
		game.quest_action(state,0)
		game.hero = Vector2(900,100)
		assert(game.tick_auto_button(state,10000)=={} and not game.combat.return_at)
		assert(game.tick_auto_button(state,10200)=={"wait":true})
		assert(game.quest_action(state,10399)=={})
		match cancel:
			"stop": game.interrupt_activity()
			"stick": game.pad.intent = Vector2.RIGHT
			"region": game.map_id += 1
			"mode": game.skill_buttons.mode = game.skill_buttons.PK
		var order:Dictionary = game.quest_action(state,10400)
		if cancel=="no":
			assert(order.target==Vector2i(100,100) and order.notice=="Quay về vị trí bãi vì chạy quá xa bán kinh đánh quái")
		else:
			assert(not order and not game.motion.path)
		game.hero = Vector2(100,100)
		game.pad.intent = Vector2.ZERO
	game.interrupt_activity()
	game.combat.start(7,6,Vector2.ZERO,0)
	assert(not game.combat.before_attack(10001,false,true,Vector2(900,0),config))
	assert(not game.combat.before_attack(10001,false,false,Vector2(799,0),config))
	assert(not game.combat.before_attack(20001,false,false,Vector2(950,0),config))
	game.combat.start(8,6,Vector2.ZERO,0)
	assert(not game.combat.before_attack(10001,false,false,Vector2(900,0),config))
	game.toggle_combat(game.skill_buttons.FARM)
	var main:Dictionary = skills["1"]
	skills.erase("1")
	assert(game.quest_action(state,0).warning=="Dữ liệu kỹ năng tân thủ bị lỗi!" and not game.combat_indicator())
	skills["1"] = main
	game.toggle_combat(game.skill_buttons.FARM)
	assert(game.quest_action({},0).warning=="Chưa thiết lập chọn kỹ năng tự đánh!" and not game.combat_indicator())
	config[3][10] = false
	state.monsters = {7:{6:110,7:100,9:100,11:99,12:2,17:0}}
	game.toggle_combat(game.skill_buttons.FARM)
	for i in 2:
		game.tick_auto_button(state,i*200)
		assert(game.casting.pending==2)
		game.casting.reset()
	game.toggle_combat(game.skill_buttons.PK)
	assert(game.combat_indicator()==game.skill_buttons.PK)
	game.update_auto(config)
	assert(not game.combat_indicator() and not game.combat.mode)
	game.toggle_combat(game.skill_buttons.FARM)
	game.quest_action(state,0)
	game.combat.return_at = 500
	game.session({"phase":"loading_region"})
	assert(not game.combat.return_at and not game.combat_indicator() and not game.motion.path)
	game.free()
	print("PASS combat run, combo priority, resources, fallback, dismount, quest, radius and cancellations")
