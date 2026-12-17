extends SceneTree

# Exchange window: invitations, answers, server lines, sheets and changes.
# compare reports any C++ difference. native must pass the same UI flow.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Trade = preload("res://infra/network/driver/trade.gd")
const Codec = preload("res://infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("trade")
	assert((Trade.new().bridge!=null)==(mode!="script"))
	preload("res://tests/exchange.gd").run(root,preload("res://game/field.gd"),preload("res://ui/trade.gd"),Trade,
		preload("res://game/exchange.gd"),Codec)
	var steps := sequences()
	print("PASS trade ",mode," ",steps)
	quit()

# Lines and requests in orders the server or player may produce, including
# stale tickets, wrong peers and replays after the window has closed.
func sequences() -> int:
	var peers := {93:{2:"Một"},94:{2:"Hai"}}
	var item := {1:41,2:37,3:-1,4:0,7:0,9:2,10:0,11:3}
	var lines := ["7:9:93:1","7:93:9:3","8:93:9:3","7:94:9:1","-1:9:93:1","-2:93:9:3","-3:9:93:3","-10:9:93:1",
		"5:93:9:1","0:93:9:2","7:93:9:4","7:9:93:10","7:93:9:10","1:9:93:11","-1:93:9:11","-11:9:93:11","-1001:9:93:11",
		"-12:9:93:11","-2:93:9:11","x:9:93:1","7:9:93","7:9:95:1","7:94:9:4"]
	var sheets := [{1:7,2:93,3:9,4:{93:[item]},5:{9:100},6:{9:0,93:0}},{1:0,2:9,3:93,6:{9:1,93:1}},
		{1:8,2:9,3:93},{1:7,2:9,3:94},{2:9,3:93,4:{9:[item,item]},5:{93:5},6:{9:1}}]
	var requests := [{"action":9},{"action":11},{"action":7,"amount":50},{"action":7,"amount":-1},
		{"action":5,"row":{"id":41,"amount":2,"locked":false}},{"action":5,"row":{"id":41,"amount":2,"locked":true}},
		{"action":6,"row":{"id":41,"amount":0}},{"action":4,"ticket":6},{"action":3},{"action":4},
		{"role":93,"ticket":7,"accepted":true},{"role":93,"ticket":7,"accepted":false}]
	var steps := 0
	for seed in 40:
		var random := RandomNumberGenerator.new()
		random.seed = seed
		var driver := Trade.new()
		for i in 60:
			var prompts := []
			var tips := []
			match random.randi_range(0,4):
				0: driver.receive(lines[random.randi_range(0,lines.size()-1)],9,peers,prompts,tips)
				1: driver.update(Codec.encode("exchange_data",sheets[random.randi_range(0,sheets.size()-1)]),9)
				2: driver.request(requests[random.randi_range(0,requests.size()-1)].duplicate(true),9,100)
				3: driver.invite([93,94,95][random.randi_range(0,2)],9,peers,tips)
				4: driver.snapshot(9,peers)
			steps += 1
	return steps
