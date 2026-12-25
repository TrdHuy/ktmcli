extends SceneTree

# A monster that walks for seconds keeps its name, its life bar and its minimap dot.
const Driver = preload("res://src/infra/network/driver/session.gd")
const Frames = preload("res://tests/social_wire.gd")
const Data = preload("res://libs/gamedata/src/module.gd")
const Desk = preload("res://src/game/desk.gd")
const Project = preload("res://src/game/radar.gd")
const Headers = preload("res://src/ui/monster_headers.gd")
const Radar = preload("res://src/ui/radar.gd")
const STEP := 50
const NORMAL := 21
const ELITE := 22

class Session extends Driver:
	func write_frame(_packet:PackedByteArray) -> Error:
		return OK

var driver := Session.new()
var game = preload("res://src/game/field.gd").new()
var desk := Desk.new()
# One reads the network rows, as screen.gd does. The other reads the displayed rows.
var headers := {"network":Headers.new(),"displayed":Headers.new()}
var radar := Radar.new()
var now := 0
var tick := 0

func _init():
	verify.call_deferred()

func send(command:int,form:String,data:Dictionary):
	driver.ingest(Frames.frame(command,Driver.Proto.encode(form,data)))

func spawn(id:int,rank:int,life:int):
	send(122,"monster_data",{1:id,2:"Khi %d"%id,4:2,6:300+id,7:300,8:1,9:life,10:100,11:22,13:10,17:rank})

func step():
	now += STEP
	tick += 5
	driver.advance_monsters(tick)
	var pop = driver.population
	var frame := Data.Frame.new()
	frame.phase = "playing"
	frame.world.monsters = pop.stage.live
	frame.world.residents = pop.residents
	frame.world.population = driver.drain_population()
	frame.events.steering = driver.take_motion()
	desk.read(frame)
	desk.session.rate = 30.0
	game.creature_step(desk.session,STEP/1000.0)
	var state := {"trial":{"actors":0},"focus":Vector2(300,300),"hero":Vector2(300,300),"zoom":1.0,"elapsed":0.0,
		"display":[0,0,0,0,0,0,0,0],"players":[]}
	var entries := []
	for id in game.creatures:
		entries.append({"actor":[id,22,true],"pos":game.creatures[id].point,"phase":0.0,"key":"walk","slot":0,
			"portal":false,"hostile":true,"title":"Khi %d"%id})
	var clips := {"walk":{"frames":[[0,0,60,60]]}}
	headers.network.update_rows(state,entries,clips,frame.world.monsters,{},{},{},1,now)
	headers.displayed.update_rows(state,entries,clips,desk.session.monsters,{},{},{},1,now)
	radar.refresh(Project.project(state,desk.session,[],true,false),{},{},{},1,now)

# The server repeats a stop and a move about every second for a chasing monster.
func chase(ids:Array,ms:int,check:Callable):
	var end := now+ms
	while now<end:
		if now%1000==0:
			for id in ids:
				var from:Vector2 = game.creatures[id].point
				var side := 1 if (now/1000)%2 else -1
				send(413,"sprite_stop_move",{1:id,2:int(from.x),3:int(from.y),5:10,6:1})
				var goal := int(from.x)+side*400
				send(107,"sprite_notify_other_move_data",{1:id,2:int(from.x),3:int(from.y),4:goal,5:int(from.y),
					6:"%d_%d|%d_%d"%[from.x,from.y,goal,from.y],7:2})
		step()
		check.call()

func row(view,id:int) -> Dictionary:
	for item in view.rows:
		if item.name=="Khi %d"%id:
			return item
	return {}

func dot(id:int) -> bool:
	return radar.rows.any(func(item): return item.key=="m%d"%id)

func verify():
	for node in [driver,game,headers.network,headers.displayed,radar]:
		root.add_child(node)
	driver.character = Driver.Proto.initial("role_data")
	driver.role_id = 9
	driver.active = true
	driver.map_id = 55
	spawn(NORMAL,0,100)
	spawn(ELITE,1,100)
	while game.creatures.size()<2:
		step()
	var start := now
	var begin:Vector2 = game.creatures[NORMAL].point
	var moved := [0.0]
	chase([NORMAL,ELITE],4000,func():
		moved[0] = maxf(moved[0],begin.distance_to(game.creatures[NORMAL].point))
		if now-start<800:
			return
		for id in [NORMAL,ELITE]:
			assert(dot(id),"minimap dot of moving monster %d at %d"%[id,now-start])
			for key in headers:
				assert(row(headers[key],id),"%s header of moving monster %d at %d"%[key,id,now-start]))
	assert(moved[0]>50,"the monster walked")

	# A hit lands while both keep walking.
	send(166,"sprite_life_change_data",{1:NORMAL,2:40,5:100})
	chase([NORMAL,ELITE],1000,func():
		for key in headers:
			assert(row(headers[key],NORMAL).percent==40 and row(headers[key],ELITE).percent==100,"life bar while walking"))
	var kept = desk.session.monsters[NORMAL]
	assert(kept[9]==40 and Vector2(kept[6],kept[7])==game.creatures[NORMAL].point.floor(),"displayed row follows the actor")

	# The same ID returns with another life. Nothing of the old header may stay.
	driver.ingest(Frames.frame(127,"%d:55"%NORMAL))
	spawn(NORMAL,0,90)
	while not game.creatures.has(NORMAL) or game.creatures[NORMAL].point.y!=300 or driver.population.stage.pending:
		step()
	assert(not is_same(kept,desk.session.monsters[NORMAL]),"a new visit is a new row")
	start = now
	for key in headers:
		assert(not row(headers[key],NORMAL),"the old header left with the old monster")
	chase([NORMAL],1500,func():
		for key in headers:
			var item := row(headers[key],NORMAL)
			assert(not item if now-start<500 else true,"a new monster waits before its header")
			assert(not item or item.percent==90,"life of the new monster"))
	assert(row(headers.network,NORMAL) and row(headers.displayed,NORMAL) and dot(NORMAL))
	cost()
	for node in [driver,game,headers.network,headers.displayed,radar]:
		node.free()
	print("PASS names, life bars and minimap dots of walking monsters")
	quit()

func cost():
	for id in range(100,300):
		spawn(id,0,100)
	while driver.population.stage.pending:
		step()
	var before := Time.get_ticks_usec()
	for i in 100:
		game.creature_step(desk.session,0.0)
	print("COST 200 monsters us/frame=",(Time.get_ticks_usec()-before)/100)
