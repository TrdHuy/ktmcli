extends RefCounted

class Rating:
	func calculate(item:Dictionary,_forge:int,_params:Dictionary) -> Dictionary:
		return {"StarLevel":item.stars}
	func label(item:Dictionary,_forge:int) -> String:
		return item.Name

class Capture:
	var role_id := 9
	var character := {1:9,27:[]}
	var tips := []
	var sent := []
	func send_text(command:int,body:String) -> bool:
		sent.append([command,body])
		return true

static func piece(id:int,item:=107,slot:=-1,forge:=0) -> Dictionary:
	return {1:id,2:item,3:slot,4:forge,7:0,9:1,10:0,11:id,14:{}}

static func run(root,Field,Merchant,Session):
	var service = Session.new()
	var original = service.driver
	var capture := Capture.new()
	service.driver = capture
	service.phase = "playing"
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.hero = Vector2(5,9)
	game.map_id = 55
	game.markers = {"npc":[[6781,1,5,9]]}
	game.rating = Rating.new()
	game.items = {"106":{"IsEquip":true,"BindType":1,"Name":"A","stars":9},
		"107":{"IsEquip":true,"BindType":1,"Name":"B","stars":10},
		"108":{"IsEquip":true,"BindType":3,"Name":"C","stars":1}}
	var prefs := {1:true,2:800,3:true,4:1,5:true,6:1,7:true,8:true,9:5,10:true}
	var bag:Array = capture.character[27]
	var state := {"auto_config":{2:prefs},"goods":bag,"role":9}
	state.drops = {11:{2:11,3:35,4:9,5:106,10:2}}
	assert(game.quest_action(state,0)=={})
	game.skill_buttons.mode = game.skill_buttons.PK
	var pickup:Dictionary = game.quest_action(state,0)
	assert(pickup=={"take":11,"goods":106})
	service.perform("take",pickup)
	assert(capture.sent==[[150,"9:11:106"]])
	assert(game.loot.pickup.attempted.has(11))
	assert(game.quest_action(state,399)=={} and game.quest_action(state,499)=={})
	# The original tracks attempts but still retries a visible drop after 500 ms.
	assert(game.quest_action(state,500)==pickup)
	state.drops.clear()
	for i in range(1,98):
		bag.append(piece(i,106 if i<=3 else 107))
	bag.append_array([piece(98,108),piece(99,106,-1,1),piece(100),piece(101,106,0)])
	assert(game.quest_action(state,9999)=={})
	var sale:Dictionary = game.quest_action(state,10000)
	assert(sale.sell==1 and game.merchant.pending.size()==2)
	assert(game.merchant.announce(10000) and not game.merchant.announce(11000))
	assert(not Merchant.eligible(bag.back(),game.items["106"]))
	var unsafe := sale.duplicate(true)
	unsafe.snapshot = bag.back()
	unsafe.sell = 101
	service.perform("sell",unsafe)
	capture.role_id = 4
	service.perform("sell",sale)
	capture.role_id = 9
	bag[0][14][1] = 3
	service.perform("sell",sale)
	bag[0][14].clear()
	bag[0][3] = 0
	service.perform("sell",sale)
	assert(capture.sent.size()==1 and capture.tips.is_empty())
	bag[0][3] = -1
	service.perform("sell",sale)
	assert(capture.sent.back()==[129,"9:1"])
	# This is a local message even before any server acknowledgement.
	assert(capture.tips.back().ends_with("Bán vật phẩm: A thành công!"))
	bag[1][3] = 0
	assert(game.quest_action(state,10999)=={})
	assert(game.quest_action(state,11000).sell==3)
	var finish:Dictionary = game.quest_action(state,12000)
	assert(finish.sort and not prefs[8] and finish.back=={"map":55,"point":game.hero})
	service.perform("sort_bag",{"automatic":true})
	assert(capture.sent.back()==[237,"9"])
	assert(game.quest_action(state,12001)=={} and not game.merchant.active)
	assert(game.skill_buttons.mode==game.skill_buttons.FARM)
	prefs[8] = true
	bag[1][3] = -1
	assert(game.quest_action(state,22001).sell==1)
	state.role = 10
	assert(game.quest_action(state,23001)=={} and not game.merchant.active)
	state.role = 9
	bag.clear()
	game.reached = 97
	game.tasks.start(game.tasks.definitions,[{2:97,3:0}],[])
	game.objective = {"type":"monster","id":23}
	state.auto_config[3] = {5:false}
	state.drops = {11:{2:11,3:35,4:9,5:106,10:2}}
	assert(game.quest_action(state,24000)==pickup and game.merchant.fight==-97)
	game.loot.pickup.refresh(59999)
	assert(game.loot.pickup.attempted.has(11))
	game.loot.pickup.refresh(60000)
	assert(game.loot.pickup.attempted.is_empty())
	for i in range(100):
		bag.append(piece(200+i))
	var empty:Dictionary = game.quest_action(state,61000)
	assert(not empty.sort and not prefs[8])
	assert(game.quest_action(state,61001)=={} and game.merchant.fight==-97)
	assert(game.fighting_task())
	game.free()
	original.free()
	service.free()
	print("PASS auto inventory")
