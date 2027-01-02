extends RefCounted

static func run(root,Field,Spells,config:Dictionary):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	# An open map of 256 by 256 cells.
	var mask := PackedByteArray()
	mask.resize(65536)
	mask.fill(1)
	game.terrain.configure({"side":256,"bounds":[5120,5120,256,256],"mask":mask,"zones":mask},{"HorizontalCount":0,"VerticalCount":0})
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
	# Unity giữ nút chính tới hết lượt; ở đây chiêu hồi xong thì dùng lại ngay (#402).
	state.now = 500
	game.tick_auto_button(state,1200)
	assert(game.casting.pending==3)
	game.casting.reset()
	state.now = 100
	game.tick_auto_button(state,1400)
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
	state.now = 500
	game.interrupt_activity()
	game.skill_buttons.mode = game.skill_buttons.PK
	game.tick_auto_button(state,1600)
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
	game.casting.reset()
	# Vừa đổi trạng thái cưỡi thì server từ chối trong 15 giây: chờ, không xin lại mỗi nửa giây (#409).
	state.riding = true
	game.ride(true,3000)
	for moment in [3000,3600,8000,17400]:
		assert(game.tick_auto_button(state,moment)=={"wait":true})
	assert(game.tick_auto_button(state,18000)=={"dismount":true})
	for moment in [18500,22800]:
		assert(not game.tick_auto_button(state,moment).has("dismount"))
	assert(game.tick_auto_button(state,23000)=={"dismount":true} and game.casting.pending==-1)
	state.riding = false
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
	game.set_combat(0)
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
	game.set_combat(game.skill_buttons.FARM)
	var main:Dictionary = skills["1"]
	skills.erase("1")
	assert(game.quest_action(state,0).warning=="Dữ liệu kỹ năng tân thủ bị lỗi!" and not game.combat_indicator())
	skills["1"] = main
	game.set_combat(game.skill_buttons.FARM)
	assert(game.quest_action({},0).warning=="Chưa thiết lập chọn kỹ năng tự đánh!" and not game.combat_indicator())
	config[3][10] = false
	state.monsters = {7:{6:110,7:100,9:100,11:99,12:2,17:0}}
	game.set_combat(game.skill_buttons.FARM)
	for i in 2:
		game.tick_auto_button(state,i*200)
		assert(game.casting.pending==2)
		game.casting.reset()
	game.set_combat(game.skill_buttons.PK)
	assert(game.combat_indicator()==game.skill_buttons.PK)
	game.update_auto(config)
	assert(not game.combat_indicator() and not game.combat.mode)
	game.set_combat(game.skill_buttons.FARM)
	game.quest_action(state,0)
	game.combat.return_at = 500
	game.session({"phase":"loading_region"})
	assert(not game.combat.return_at and not game.combat_indicator() and not game.motion.path)
	game.free()
	print("PASS combat run, combo priority, resources, fallback, dismount, quest, radius and cancellations")

# Thiết Lập Tự Đánh trống thì đánh bằng các chiêu trên vòng nút (#402).
static func ring(root,Field,Spells,config:Dictionary):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(100,100)
	var skills := {}
	var state := {"role":20,"auto_config":config,"camp":1,"faction":0,"route":0,"goods":[],
		"monsters":{7:{6:110,7:100,9:100,11:99,12:2,17:0}},"now":100,"learned":[],
		"vitals":{"values":[25,50,50]},"hits":[],"casts":[],"riding":false}
	# Đánh thường, ba chiêu đánh, buff bản thân, khinh công, vòng sáng hại địch, chiêu đánh không cần ghi mục tiêu.
	for row in [[1,5,"enemy",11],[21,5,"enemy",0],[24,5,"enemy",0],[27,5,"enemy",0],[26,2,"self",0],[10,1,"",0],[78,4,"enemy",0],[31,5,"",0]]:
		skills[str(row[0])] = {"ID":row[0],"Type":row[1],"WeaponLimit":row[3],"FactionID":0,"TargetType":row[2],"IsArua":row[0]==78,
			"RawPropertiesConfig":"","SkillCostType":1,"IsSkillNoTarget":row[0] in [26,10,78],"AttackRadius":100}
		state.learned.append({2:row[0],3:1,4:0,5:0,6:0})
	game.spells = Spells.new({"skills":skills,"curves":{}})
	assert(game.combat.Quick.attacks(skills,[1,26,10,78,31,-1,-1,-1,21])==[31])
	# Ba ô thêm theo cùng luật, hai chỗ cuối của chuỗi không có nút nên không tính (KiemTheMobile#509).
	assert(game.combat.Quick.attacks(skills,[-1,99,21,24,27,31,26,-1,21,21])==[21,24,27,31])
	game.bar = [27,24,10,26,78,-1,-1,-1,21,-1]
	assert(config[3][4]==[-1,-1,-1,-1,-1] and not config[3][10] and not config[1][19])
	var clock := [0]
	var play := func(count:int) -> Array:
		var used := []
		for i in count:
			clock[0] += 200
			game.tick_auto_button(state,clock[0])
			used.append(game.attack_step(state).get("skill",-1))
			game.casting.resolve(0)
		return used
	for mode in [game.skill_buttons.FARM,game.skill_buttons.PK]:
		game.interrupt_activity()
		game.skill_buttons.mode = mode
		if mode==game.skill_buttons.PK:
			# Kẻ địch là người chơi thì cần cả bảng quan hệ, ở đây chỉ xét chiêu được chọn.
			game.combat.start(mode,game.map_id,game.hero,clock[0])
			var picked := []
			for i in 3:
				picked.append(game.attack_choice(state,clock[0],false).id)
				game.combat.used()
			assert(picked==[27,24,27])
			continue
		assert(play.call(4)==[27,24,27,24])
		# Chiêu phụ đang hồi thì đánh tiếp bằng chiêu chính, hồi xong thì dùng ngay.
		state.learned[2][5] = 5000
		assert(play.call(3)==[27,27,27])
		state.now = 5000
		assert(play.call(2)==[24,24])
		# Đổi chiêu trên vòng nút giữa lượt thì dùng chiêu mới, không phải tắt bật lại.
		game.bar[2] = 21
		assert(play.call(3)==[27,24,21])
		# Chiêu không hợp phái thì bỏ qua như danh sách tự chọn.
		skills["21"].FactionID = 9
		game.spells = Spells.new({"skills":skills,"curves":{}})
		game.interrupt_activity()
		game.skill_buttons.mode = mode
		assert(play.call(3)==[27,24,27])
	# Người chơi đã chọn chiêu trong Thiết Lập Tự Đánh thì chỉ dùng đúng các chiêu đó, theo thứ tự đã đặt.
	game.interrupt_activity()
	game.train_skills = [24,-1,-1,-1,-1]
	game.skill_buttons.mode = game.skill_buttons.FARM
	assert(play.call(3)==[24,24,24])
	# Danh sách chỉ có buff thì dùng buff lúc chưa có, còn lại đánh bằng vòng nút.
	game.interrupt_activity()
	game.train_skills = [26,26,-1,-1,-1]
	game.bar = [27,24,-1,-1,-1,-1,-1,-1,-1,-1]
	game.skill_buttons.mode = game.skill_buttons.FARM
	assert(play.call(1)==[26])
	state.effects = [[0,26]]
	assert(play.call(4)==[27,24,27,24])
	state.effects = []
	assert(play.call(1)==[26])
	# Danh sách có chiêu đánh thì không lấy vòng nút, buff đứng trước cũng không giành hết lượt.
	game.interrupt_activity()
	game.train_skills = [26,24,-1,-1,-1]
	game.skill_buttons.mode = game.skill_buttons.FARM
	assert(play.call(1)==[26])
	# Chiêu đánh có hiệu ứng cùng mã trên người thì vẫn đánh.
	state.effects = [[0,26],[0,24]]
	assert(play.call(3)==[24,24,24])
	# Vòng nút chỉ có đánh thường: vẫn đánh bằng nút chính.
	game.interrupt_activity()
	game.train_skills = [-1,-1,-1,-1,-1]
	game.bar = [1,26,10,-1,-1,-1,-1,-1,-1,-1]
	game.skill_buttons.mode = game.skill_buttons.FARM
	assert(play.call(2)==[1,1])
	game.free()
	print("PASS auto fight uses the skill ring when its own list is empty")

# Chọn Train, PK hoặc Tắt lúc đang kéo cần: nhân vật vẫn đi theo tay, thả cần mới tự đánh (KiemTheMobile#530).
static func steering(root,Field,Spells,config:Dictionary):
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.speed = 20
	var mask := PackedByteArray()
	mask.resize(65536)
	mask.fill(1)
	game.terrain.configure({"side":256,"bounds":[5120,5120,256,256],"mask":mask,"zones":mask},{"HorizontalCount":0,"VerticalCount":0})
	game.bar = [1]
	var state := {"role":20,"auto_config":config,"camp":1,"faction":0,"route":0,"goods":[],"monsters":{},"now":100,
		"learned":[{2:1,3:1,4:0,5:0,6:0}],"vitals":{"values":[25,50,50]},"hits":[],"casts":[],"riding":false}
	game.spells = Spells.new({"skills":{"1":{"ID":1,"Type":5,"WeaponLimit":0,"FactionID":0,"TargetType":"enemy",
		"RawPropertiesConfig":"","SkillCostType":1,"IsSkillNoTarget":false,"AttackRadius":100}},"curves":{}})
	var view:Vector2 = game.get_viewport_rect().size
	var rest:Vector2 = game.pad.presentation(view).center
	var now := 10000
	for mode in [game.skill_buttons.FARM,game.skill_buttons.PK,0]:
		game.interrupt_activity()
		game.skill_buttons.mode = 0 if mode else game.skill_buttons.FARM
		game.hero = Vector2(1000,1000)
		now += 2000
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.pressed = true
		touch.position = rest
		game.accept(touch)
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = rest+Vector2(100,0)
		game.accept(drag)
		game.advance_leader(now,0.1)
		game.advance_leader(now+100,0.1)
		assert(game.hero.x>1000 and game.motion.path)
		game.set_combat(mode,true)
		var half:float = game.hero.x
		assert(game.skill_buttons.mode==mode and game.pad.owner_finger==0 and not game.pad.intent.is_zero_approx())
		# Không dừng khung nào, và chưa đánh khi tay còn kéo.
		state.monsters = {7:{6:int(half)+150,7:1000,9:100,11:99,12:2,17:0}}
		game.advance_leader(now+200,0.1)
		game.advance_leader(now+300,0.1)
		assert(game.hero.x>=half+40,"đi %s rồi %s"%[half,game.hero.x])
		game.tick_auto_button(state,now+300)
		assert(game.casting.pending==-1)
		# Thả ra: báo server dừng đúng chỗ, rồi mới tự đánh.
		touch = touch.duplicate()
		touch.pressed = false
		game.accept(touch)
		game.advance_leader(now+400,0.1)
		assert(game.motion.packet.get("stop")==Vector2i(game.hero) and not game.motion.path,str(game.motion.packet))
		game.tick_auto_button(state,now+400)
		assert(game.casting.pending==(1 if mode==game.skill_buttons.FARM else -1),str([mode,game.casting.pending]))
	# Các việc dừng nhân vật khác vẫn nhả cần.
	for other in [func(): game.interrupt_activity(),func(): game.set_combat(game.skill_buttons.FARM),func(): game.pause()]:
		game.pad.owner_finger = 0
		game.pad.intent = Vector2.RIGHT
		other.call()
		assert(game.pad.owner_finger==-1 and game.pad.intent==Vector2.ZERO)
	# Ngón đặt trên cần mà chưa kéo: đường tự đi vẫn dừng, cần vẫn thuộc ngón đó.
	game.start_route({"path":[Vector2(1000,1000),Vector2(1200,1000)],"origin":Vector2(1000,1000),"target":Vector2(1200,1000)})
	game.pad.owner_finger = 0
	game.set_combat(0,true)
	assert(not game.motion.path and game.pad.owner_finger==0)
	game.free()

# Không có quái đánh được trong tầm: người chơi bấm thì được báo, tự đánh thì im (KiemTheMobile#528).
static func untargeted(root,Field,Spells,Notices,config:Dictionary):
	const NOBODY := "Không tìm thấy mục tiêu xung quanh!"
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(100,100)
	game.bar = [1]
	var far := {6:5000,7:100,9:100,11:99,12:2,17:0}
	var state := {"role":20,"auto_config":config,"camp":1,"faction":0,"route":0,"goods":[],"monsters":{},"now":100,
		"learned":[{2:1,3:1,4:0,5:0,6:0}],"vitals":{"values":[25,50,50]},"hits":[],"casts":[],"riding":false}
	game.spells = Spells.new({"skills":{"1":{"ID":1,"Type":5,"WeaponLimit":0,"FactionID":0,"TargetType":"enemy",
		"RawPropertiesConfig":"","SkillCostType":1,"IsSkillNoTarget":false,"AttackRadius":100}},"curves":{}})
	for monsters in [{},{7:far}]:
		state.monsters = monsters
		game.queue_cast(0)
		var answer:Dictionary = game.attack_step(state)
		assert(answer=={"warning":NOBODY} and game.casting.pending==-1 and not game.casting.waiting,str(answer))
	# Giữ nút hai giây rồi nhả: thử nhiều lần, kể cả lần cuối lúc nhả, nhưng chỉ báo một lần.
	var board = Notices.new()
	root.add_child(board)
	board.layout(Vector2(1280,720))
	var tries := [0]
	var step := func(actions:Array) -> Dictionary:
		for action in actions:
			if action:
				game.queue_cast(action.slot,action.directional)
				tries[0] += 1
		var answer:Dictionary = game.attack_step(state)
		board.push(answer.get("warning",""))
		board._process(1.0/60)
		return answer
	var hold := func(frames:int):
		game.skill_buttons.press(0,0,1)
		for i in frames:
			step.call(game.skill_buttons.advance(1.0/60))
	var said := func() -> Array:
		return board.messages.map(func(entry): return [entry.text,entry.count])
	hold.call(120)
	step.call([game.skill_buttons.release(0,false)])
	assert(tries[0]>10 and said.call()==[[NOBODY,1]] and board.pending.is_empty(),"%d lần thử, %s"%[tries[0],said.call()])
	# Bấm lại thì báo lại: giữ, chạm nhanh, và chạm nhanh ngay sau lượt giữ bị hủy.
	hold.call(30)
	step.call([game.skill_buttons.release(0,false)])
	assert(said.call()==[[NOBODY,2]],str(said.call()))
	for total in [3,4]:
		game.skill_buttons.press(0,0,1)
		step.call([game.skill_buttons.release(0,false)])
		assert(said.call()==[[NOBODY,total]],str(said.call()))
	hold.call(30)
	game.skill_buttons.release(0,true)
	step.call([])
	game.skill_buttons.press(0,0,1)
	step.call([game.skill_buttons.release(0,false)])
	assert(said.call()==[[NOBODY,6]],str(said.call()))
	# Đang giữ mà có lý do khác thì vẫn báo lý do đó.
	board.reset()
	hold.call(30)
	state.has_stall = true
	hold.call(30)
	state.has_stall = false
	assert(said.call().map(func(row): return row[0])==[NOBODY,game.casting.STALL],str(said.call()))
	# Đang giữ mà quái vào tầm thì ra chiêu ở ngay lần thử kế tiếp.
	state.monsters = {7:far.merged({6:110},true)}
	var shots := 0
	for i in 7:
		shots += int(step.call(game.skill_buttons.advance(1.0/60)).get("target",-1)==7)
	assert(shots==1,"%d chiêu"%shots)
	game.casting.resolve(0)
	game.skill_buttons.release(0,true)
	state.monsters = {7:far}
	# Tự đánh không có quái: không báo câu nào.
	for mode in [game.skill_buttons.FARM,game.skill_buttons.PK]:
		game.interrupt_activity()
		game.skill_buttons.mode = mode
		for i in 20:
			game.tick_auto_button(state,20000+i*200)
			assert(not game.attack_step(state).has("warning"))
	# Quái vào tầm thì ra chiêu như trước.
	game.interrupt_activity()
	game.skill_buttons.mode = 0
	state.monsters = {7:far.merged({6:110},true)}
	game.queue_cast(0)
	var strike:Dictionary = game.attack_step(state)
	assert(strike.get("skill")==1 and strike.target==7,str(strike))
	board.free()
	game.free()
