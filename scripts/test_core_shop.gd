extends SceneTree

# NPC shop tab, buyback rows, token catalog, orders and top-up replies.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Driver = preload("res://infra/network/driver/shop.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("shop")
	assert((Driver.new().bridge!=null)==(mode!="script"))
	preload("res://tests/token_shop.gd").run(root,preload("res://ui/tokens.gd"),preload("res://game/shop.gd"),Driver,Proto)
	var steps := sequences()
	for text in ["-1:5","-01:","\t-001 :x"," -1","-1","-2:1","1:1","-10:1","- 1:1","-1x:1","",":"]:
		var prompts := []
		Driver.pack_reply(text.to_utf8_buffer(),prompts)
		steps += 1
	print("PASS shop ",mode," ",steps)
	quit()

func sequences() -> int:
	var tab := {1:"Store",2:25,3:[{1:33,2:3141,12:9,13:-1},{1:34,2:3142}],5:75,8:[{1:70,2:37,9:3}]}
	var bare := {1:"Bare",2:26,3:[]}
	var catalog := {1:[{1:"A",2:5,3:[{1:40},{1:41}]}],2:[{1:"B",2:6,3:[{1:42}]}],3:[{1:"pkg",2:"Demo"},{1:"gói-Ưu🎁",2:"VN"}]}
	var sold := {1:"",2:{1:71,2:38,9:2},3:900}
	var again := {1:"",2:{1:70,2:37,9:3},3:901}
	var goods := [{1:80,2:3141,3:-1,4:0,7:0,9:2,10:0,11:4},{1:81,2:3141,3:2,4:0,7:0,9:1,10:0,11:5},{1:82,2:3141,3:-1,4:1,7:0,9:2,10:1,11:6}]
	var frames := [[50032,Proto.encode("shop_tab",tab)],[50032,Proto.encode("shop_tab",bare)],[50043,Proto.encode("token_shop",catalog)],
		[128,"1:9:70".to_utf8_buffer()],[128,"1:9:99".to_utf8_buffer()],[128,"0:9:70".to_utf8_buffer()],[128,"1:x:70".to_utf8_buffer()],
		[129,Proto.encode("g2_c_player_sell_item_to_npcshop",sold)],[129,Proto.encode("g2_c_player_sell_item_to_npcshop",again)]]
	var requests := [{"action":"buy","id":33,"count":2},{"action":"buy","id":35,"count":1},{"action":"buy","id":33,"count":0},
		{"action":"recover","id":70},{"action":"recover","id":71},{"action":"close"},{"action":"close_catalog"},{"action":"catalog"},
		{"action":"purchase","id":41,"count":1,"group":1,"store":5,"coupon":-1},{"action":"purchase","id":42,"count":2,"group":2,"store":6,"coupon":3},
		{"action":"purchase","id":42,"count":2,"group":1,"store":6,"coupon":3},{"action":"purchase","id":40,"count":1,"group":3,"store":5,"coupon":-1},
		{"action":"pack","id":"pkg"},{"action":"pack","id":"gói-Ưu🎁"},{"action":"pack","id":"none"},
		{"action":"sell","id":80,"key":{"owner":9,"id":3141,"slot":4,"count":2,"bind":0,"forge":0}},
		{"action":"sell","id":81,"key":{"owner":9,"id":3141,"slot":5,"count":1,"bind":0,"forge":0}},
		{"action":"sell","id":82,"key":{"owner":9,"id":3141,"slot":6,"count":2,"bind":1,"forge":1}},
		{"action":"sell","id":80,"key":{"owner":8,"id":3141,"slot":4,"count":2,"bind":0,"forge":0}},{"action":"other"}]
	var steps := 0
	for seed in 60:
		var random := RandomNumberGenerator.new()
		random.seed = seed
		var driver := Driver.new()
		var role := {41:0}
		for i in 50:
			match random.randi_range(0,4):
				0,1:
					var frame:Array = frames[random.randi_range(0,frames.size()-1)]
					driver.receive(frame[0],frame[1],role)
				2: driver.request(requests[random.randi_range(0,requests.size()-1)].duplicate(true),9,goods)
				3: driver.snapshot()
				4: if random.randi_range(0,3)==0: driver.take_catalog()
				_: pass
			if random.randi_range(0,40)==0:
				driver.clear()
			steps += 1
	return steps
