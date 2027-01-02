extends RefCounted

static func run(root,Buttons,Bar):
	var inputs = Buttons.new()
	inputs.press(3,0,10)
	assert(inputs.advance(0.09).is_empty())
	assert(inputs.advance(0.011)==[{"slot":0,"skill":10,"directional":false}])
	assert(inputs.advance(0.41).size()==1)
	assert(inputs.release(3,false).skill==10 and not inputs.release(3,false))
	inputs.press(2,1,-1)
	assert(not inputs.advance(1.0) and inputs.release(2,false)=={"edit":true})
	inputs.press(0,Buttons.Quick.AURA,9)
	assert(not inputs.advance(2.0) and inputs.release(0,false).skill==9)
	# Ba ô thêm đánh và giữ như các ô khác, kể cả ô 5 trước đây là Vòng sáng (KiemTheMobile#509).
	for slot in [5,6,7]:
		inputs.press(0,slot,9)
		assert(inputs.advance(0.11)==[{"slot":slot,"skill":9,"directional":false}] and inputs.release(0,false).slot==slot)
	inputs.directional = true
	inputs.press(0,3,20)
	inputs.press(1,4,21)
	assert(inputs.advance(0.11).size()==2 and inputs.release(1,false).directional)
	assert(not inputs.release(0,true) and not inputs.fingers)
	for mode in [Buttons.FARM,Buttons.PK,0]:
		inputs.mode = mode
		inputs.next_attack = 0
		assert(inputs.due(10)==(mode!=0) and not inputs.due(209))
	inputs.reset()
	assert(not inputs.directional and not inputs.mode)
	var session := {"learned":[{2:8,4:10,5:200}],"now":100,"faction":2,"route":1}
	var skills := {"8":{"Type":1,"WeaponLimit":0,"FactionID":0},"3":{"Type":1,"WeaponLimit":0,"FactionID":0}}
	assert(Buttons.choose([8],3,session,skills,{})==3)
	session.now = 300
	assert(Buttons.choose([8],3,session,skills,{})==8)
	var view = Bar.new()
	root.add_child(view)
	var row := {"id":8,"icon":[],"timer":{"duration":3.0,"left":1.5}}
	var state := {"bar":[row,row,{},row,row,row,{},row],"margin":0,"aura":{"id":4,"active":true}}
	var bounds := Vector2(1280,720)
	view.refresh(state,{},bounds,1000)
	assert(view.cells.size()==9 and view.cooldowns[0].remaining==0.5 and view.aura_since==1000)
	# Ô trống không nhận chạm (KiemTheMobile#509).
	for index in 9:
		assert(view.at(view.cells[index][0])==(-1 if index in [2,6] else index))
	assert(view.at(view.hub(bounds,0)+Vector2(50,0))==0)
	row.timer.left = 0
	view.refresh(state,{},bounds,1200)
	assert(view.cooldowns[0].done==1200 and view.aura_since==1000)
	state.skill_shift = Vector2(0,720)
	state.aura.active = false
	view.refresh(state,{},bounds,1700)
	assert(not view.cooldowns and view.aura_since==-1 and view.at(view.hub(bounds,0))==-1)
	view.refresh({}, {},bounds,2000)
	assert(not view.visible and not view.cells)
	view.free()
	print("PASS skill pointer timing, direction, hover, casts, cooldown and aura")

static func integration(root,Field,Spells):
	var field = Field.new()
	root.add_child(field)
	field.online = true
	field.alive = true
	field.hero = Vector2.ZERO
	field.map_id = 6
	field.tables = {"rules":{"6":{"AllowPK":true}}}
	field.spells = Spells.new({"skills":{"10":{"ID":10,"Type":5,"AttackRadius":140,
		"IsSkillNoTarget":false,"TargetType":"enemy","WeaponLimit":0,"FactionID":0,"SubID":0,"RawPropertiesConfig":"test"}},"curves":{}})
	# Đặt lại lưu "1_0". 1 là đòn đánh thường nên ô vòng sáng trống, cả khi vào lại bản đồ (KiemTheMobile#480).
	field.effect_tables = {"icons":{}}
	field.spells.data.skills["1"] = {"ID":1,"IsArua":false,"Icon":"hand","WeaponLimit":11}
	field.spells.data.skills["2"] = {"ID":2,"IsArua":true,"Icon":"halo","WeaponLimit":0}
	assert(not field.quick_aura("1_0") and not field.quick_aura("-1_0") and not field.quick_aura("2x_0") and not field.quick_aura("2"))
	assert(field.quick_aura("2_0").id==2 and not field.quick_aura("2_0").active and field.quick_aura("2_1").active)
	field.bar = [10,-1,-1,-1,-1,-1,-1,-1,-1,-1]
	var data := {"local_id":9,"monsters":{11:{6:23,7:0,9:50,12:1,17:0}},"camp":0,"faction":0,"route":0,"now":1230,
		"learned":[{2:10,3:1,4:0,5:0,6:0}],"vitals":{"values":[15,25,50]},"hits":[],"casts":[],
		"nearby":{12:{10:3}},"members":{},"hostile":{},"duel_id":12,"relation":{10:3}}
	field.skill_buttons.mode = field.skill_buttons.FARM
	field.tick_auto_button(data)
	assert(field.casting.selected==11 and field.casting.pending==10)
	field.casting.reset()
	field.players = {12:{"hp":1,"point":Vector2(12,14)}}
	field.skill_buttons.mode = field.skill_buttons.PK
	field.skill_buttons.next_attack = 0
	field.tick_auto_button(data)
	assert(field.casting.selected==12 and field.casting.pending==10)
	field.casting.reset()
	field.queue_cast(0,true)
	assert(field.casting.directional and field.casting.pending==10)
	var aimed:Dictionary = field.cast_step(data)
	assert(aimed.skill==10 and aimed.target==-1 and aimed.direction==field.motion.facing)
	field.casting.resolve(0)
	field.queue_cast(0)
	assert(not field.casting.directional)
	field.free()
	print("PASS skill field, farm to PK retargeting and direction reset")
