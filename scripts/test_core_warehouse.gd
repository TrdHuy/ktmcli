extends SceneTree

# Warehouse silver, item transfers, chat adverts and value replies.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Driver = preload("res://infra/network/driver/warehouse.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("warehouse")
	assert((Driver.new().bridge!=null)==(mode!="script"))
	preload("res://tests/warehouse.gd").run(root,Driver,preload("res://game/warehouse.gd"),preload("res://ui/warehouse.gd"),Proto)
	preload("res://tests/profile_gear.gd").run(root,preload("res://ui/profile.gd"),preload("res://game/profile_gear.gd"),
		preload("res://infra/network/driver/bag_modify.gd"),Driver)
	print("PASS warehouse ",mode," ",requests()+replies())
	quit()

func requests() -> int:
	var count := 0
	var worn := {1:5,2:30,3:2,4:0,7:0,9:1,10:0,11:0}
	var stored := {1:6,2:31,3:-1,4:0,7:1,9:4,10:0,11:2}
	var carried := {1:7,2:32,3:-1,4:0,7:0,9:2,10:1,11:3}
	var empty := {1:8,2:33,3:-1,4:0,7:1,9:0,10:0,11:4}
	for amount in [0,1,50,51,52,-1,-13,-14,-9223372036854775807]:
		for money in [[51,13],[0,0],[100,-1]]:
			var driver := Driver.new()
			var tips := []
			var character := {1:9,7:money[0],42:money[1],27:[]}
			driver.request({"action":"money","amount":amount},character,9,"A",tips)
			count += 1
	for site in [0,1]:
		for db in [5,6,7,8,99]:
			for key in [null,{"owner":9,"site":site,"db":db,"index":2,"id":31,"count":4},
					{"owner":9,"site":site,"db":db,"index":3,"id":32,"count":2},{"owner":8,"site":site,"db":db,"index":3,"id":32,"count":2}]:
				for action in ["transfer","advertise","sort"]:
					var driver := Driver.new()
					driver.rows = [stored.duplicate(),empty.duplicate()]
					var character := {1:9,7:1,42:1,27:[worn.duplicate(),carried.duplicate()]}
					var data := {"action":action,"site":site,"db":db,"to":"","content":"x","channel":1}
					if key:
						data.key = key
					driver.request(data,character,9,"A",[])
					count += 1
	return count

func replies() -> int:
	var count := 0
	for text in ["9:100","9:-3","9","9:1:2","x:1","9:x","9:+5"," 9:5","9: 5","9:9223372036854775807","9:9223372036854775808",""]:
		var driver := Driver.new()
		var character := {42:0}
		var tips := []
		driver.receive(764,text.to_utf8_buffer(),character,tips)
		driver.receive(762,text.to_utf8_buffer(),character,tips)
		count += 1
	return count
