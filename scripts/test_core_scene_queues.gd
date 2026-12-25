extends SceneTree

# Frame-slotted scene queues: other roles, monsters, gathering points, areas
# and dropped packs. Each run feeds the same seeded operations to a queue with
# the ktmcore mirror and to a GDScript-only queue.
# compare: the mirror reports any differing decision as a mismatch error.
# native: decisions come from C++ and the visible state must equal GDScript.
const RoleQueue = preload("res://src/infra/network/driver/role_queue.gd")
const RoleQueueOld = preload("../out/baseline/infra/network/driver/role_queue.gd")
const MonsterQueue = preload("res://src/infra/network/driver/monster_queue.gd")
const MonsterQueueOld = preload("../out/baseline/infra/network/driver/monster_queue.gd")
const Objects = preload("res://src/infra/network/driver/field_objects.gd")
const ObjectsOld = preload("../out/baseline/infra/network/driver/field_objects.gd")
const Drops = preload("res://src/infra/network/driver/drop_queue.gd")
const DropsOld = preload("../out/baseline/infra/network/driver/drop_queue.gd")
const RUNS := 40
const STEPS := 400

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("scene queues %s: %s != %s"%[label,actual,expected])

func pair(script:Script,original:Script,argument=null) -> Array:
	var tested = script.new() if argument==null else script.new(argument)
	var plain = original.new() if argument==null else original.new(argument)
	plain.mirror = null
	expect(tested.mirror!=null,mode!="script","mirror")
	return [tested,plain]

func reply(rng:RandomNumberGenerator,id:int) -> Dictionary:
	var action:int = [1,2,3,10,8][rng.randi_range(0,4)]
	var path = "" if rng.randi_range(0,2) else "1,2;3,4"
	var far := rng.randi_range(0,1)
	return {1:id,2:10,3:20,4:rng.randi_range(0,7),5:action,6:path,7:10+far*5 if rng.randi_range(0,3) else -1,
		8:20,9:rng.randi_range(0,3)}

func roles(rng:RandomNumberGenerator):
	var queues := pair(RoleQueue,RoleQueueOld)
	var actors := [{},{}]
	var now := 0
	for step in STEPS:
		var id := rng.randi_range(1,8)
		var op := rng.randi_range(0,5)
		now += rng.randi_range(0,400)
		var r := reply(rng,id)
		var outputs := []
		for side in 2:
			var queue = queues[side]
			var steering := []
			match op:
				0,1:
					var row:Dictionary = {1:id,2:"n",3:0,13:1,14:2,15:0,16:9,33:"stall" if id==3 else "",36:[],50:5,51:0,54:0,
						"appearance":[],"forge":0,"series":0}
					actors[side][id] = row
					queue.push(row)
				2:
					actors[side].erase(id)
					queue.remove(id)
				3:
					queue.loaded(r,actors[side],id%2==0,steering)
				_:
					outputs.append(queue.advance(step,steering,now))
			outputs.append(steering)
		expect(outputs.slice(0,outputs.size()/2),outputs.slice(outputs.size()/2),"role steering")
		expect(queues[0].live,queues[1].live,"role live")
		expect(queues[0].fallen_at.keys(),queues[1].fallen_at.keys(),"role corpses")

func roles_loaded(rng:RandomNumberGenerator):
	# Movement decisions from identical replies.
	var queues := pair(RoleQueue,RoleQueueOld)
	var actors := {}
	for id in range(1,7):
		actors[id] = {1:id,2:"n",3:0,13:1,14:2,15:0,16:9,33:"stall" if id==3 else "",36:[],50:5,51:0,54:0,
			"appearance":[],"forge":0,"series":0}
		for queue in queues:
			queue.push(actors[id].duplicate())
	for frame in range(0,40,5):
		for queue in queues:
			queue.advance(frame,[],0)
	for step in STEPS:
		var r := reply(rng,rng.randi_range(1,8))
		var player := rng.randi_range(0,1)==1
		var a := []
		var b := []
		var left := actors.duplicate(true)
		var right := actors.duplicate(true)
		queues[0].loaded(r,left,player,a)
		queues[1].loaded(r,right,player,b)
		expect(a,b,"role steering")
		expect(left,right,"role camp")

func monsters(rng:RandomNumberGenerator):
	var queues := pair(MonsterQueue,MonsterQueueOld)
	var table := [{},{}]
	for step in STEPS:
		var id := rng.randi_range(1,8)
		var op := rng.randi_range(0,5)
		var r := reply(rng,id)
		var hp := rng.randi_range(0,2)
		var results := []
		for side in 2:
			var queue = queues[side]
			var steering := []
			match op:
				0,1:
					var row:Dictionary = {1:id,6:0,7:0,8:0,9:hp,11:id+100}
					table[side][id] = row
					queue.receive(row)
				2:
					queue.depart(id)
				3:
					results.append(queue.loaded(r,steering))
				4:
					# Combat changes the shared row before its frame slot.
					if table[side].has(id):
						table[side][id][9] = hp
				_:
					results.append(queue.advance(step))
			results.append(steering)
		expect(results.slice(0,results.size()/2),results.slice(results.size()/2),"monster decision")
		expect(queues[0].live,queues[1].live,"monster live")
		expect(queues[0].pending.size(),queues[1].pending.size(),"monster pending")

func objects(rng:RandomNumberGenerator,base:int):
	var queues := pair(Objects,ObjectsOld,base)
	for step in STEPS:
		var id := rng.randi_range(1,6)
		var op := rng.randi_range(0,3)
		var results := []
		for queue in queues:
			match op:
				0:
					var row:Dictionary = {1:id,2:id+10,3:id+20,4:id,5:id*2}
					queue.pending.append(row)
					if queue.mirror:
						queue.mirror.receive(id)
				1:
					results.append(queue.erase(id))
				_:
					results.append(queue.advance(step))
		expect(results.slice(0,results.size()/2),results.slice(results.size()/2),"object decision")
		expect(queues[0].rows,queues[1].rows,"object rows")
		expect(queues[0].serial,queues[1].serial,"object serial")

func drops(rng:RandomNumberGenerator):
	var queues := pair(Drops,DropsOld)
	var local := 0
	for step in STEPS:
		var id := rng.randi_range(1,9)
		var op := rng.randi_range(0,5)
		local += rng.randi_range(0,4000)
		var delta := rng.randi_range(-2000,2000)
		for queue in queues:
			match op:
				0,1:
					queue.pending.append({2:id,5:1})
					if queue.mirror:
						queue.mirror.receive(id)
				2:
					queue.receive(148,("%d:1"%id).to_utf8_buffer())
				_:
					queue.advance(step,local,delta)
		expect(queues[0].live.keys(),queues[1].live.keys(),"drop live")
		expect(queues[0].slots,queues[1].slots,"drop slots")
		expect(queues[0].expires,queues[1].expires,"drop expiry")

func _initialize():
	for run in RUNS:
		for suite in ["roles","roles_loaded","monsters","points","areas","drops"]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 7919*run+suite.hash()
			match suite:
				"roles": roles(rng)
				"roles_loaded": roles_loaded(rng)
				"monsters": monsters(rng)
				"points": objects(rng,Objects.POINT_BASE)
				"areas": objects(rng,Objects.AREA_BASE)
				"drops": drops(rng)
	if failures:
		print("FAIL scene_queues %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS scene_queues %s %d checks"%[mode,checks])
	quit()
