extends SceneTree

# Player stalls: inventories, titles, orders and server replies in random order.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Driver = preload("res://infra/network/driver/stalls.gd")
const Codec = preload("res://infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("stalls")
	assert((Driver.new().bridge!=null)==(mode!="script"))
	var mine := {1:7,2:9,4:"Mine",5:[{1:60,2:37,3:-1,4:0,9:2,10:0}],6:{60:100}}
	var other := {1:8,2:93,4:"Shop",5:[{1:61,2:37,3:-1,4:0,9:5,10:0}],6:{61:10040}}
	var stray := {1:9,2:94,4:"Far",5:[],6:{}}
	var inventories := [mine,other,stray,{1:7,2:9,4:"Empty",5:[],6:{}},{2:0}]
	var lines := []
	for status in ["1","0","-1","-2","-8","-9","-11","-13","x"]:
		for action in ["1","2","3","6","7","8","9"]:
			lines.append("%s:9:%s"%[status,action])
	lines.append_array(["1:8:2","1:9","","1:9:2:extra"])
	var titles := ["9:Sạp","93:Bán","94:Xa","x:y","93","93:a:b"]
	var intents := [{"action":1},{"action":2},{"action":3},{"action":4,"id":60,"price":500},{"action":4,"id":60,"price":0},
		{"action":4,"id":60,"price":10000001},{"action":5,"id":60},{"action":5,"id":99},{"action":6,"text":"Tên"},
		{"action":6,"text":""},{"action":7,"id":93},{"action":7,"id":95},{"action":8,"id":61,"vendor":93,"price":10040,"kind":37,"amount":5},
		{"action":8,"id":61,"vendor":93,"price":1,"kind":37,"amount":5},{"action":8,"id":61,"vendor":94,"price":10040,"kind":37,"amount":5},
		{"action":0},{"action":12}]
	var steps := 0
	for seed in 60:
		var random := RandomNumberGenerator.new()
		random.seed = seed
		var driver := Driver.new()
		var peers := {93:{2:"Một"},94:{2:"Hai"}}
		for i in 50:
			var tips := []
			var riding := random.randi_range(0,5)==0
			match random.randi_range(0,5):
				0: driver.receive(176,Codec.encode("stall_data",inventories[random.randi_range(0,inventories.size()-1)]),9,riding,tips)
				1: driver.receive(175,lines[random.randi_range(0,lines.size()-1)].to_utf8_buffer(),9,riding,tips)
				2: driver.request(intents[random.randi_range(0,intents.size()-1)].duplicate(),9,riding,tips,peers)
				3: driver.announce(titles[random.randi_range(0,titles.size()-1)].to_utf8_buffer(),9,peers)
				4: driver.snapshot()
				5: if random.randi_range(0,9)==0: driver.clear()
			steps += 1
	print("PASS stalls ",mode," ",steps)
	quit()
