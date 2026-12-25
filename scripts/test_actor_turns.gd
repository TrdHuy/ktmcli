extends SceneTree

const Field = preload("res://src/game/field.gd")
const Index = preload("res://src/game/actors/sprite_index.gd")

func _initialize():
	check_scene.call_deferred()

func check_scene():
	quit.call_deferred()
	var scene := Field.new()
	root.add_child(scene)
	scene.online = true
	scene.local_actor = 1
	scene.alive = true
	scene.frozen = true
	scene.clips = {"MeleeWNormalStand":{"period":100,"count":8}}
	scene.terrain.mask.resize(1024*1024)
	scene.tables = {"maps":{str(scene.map_id):{"Name":"Map"}}}
	var bots := {}
	var events := []
	var snapshot := {"bot_headers":bots,"monsters":{},"residents":{},"steering":[]}
	for i in range(7):
		for base in [10,80]:
			var record := {1:base+i}
			if base==80:
				bots[base+i] = record
			events.append({"peer":base+i,"role_record":record,"spawn":Vector2.ZERO,
				"direction":0,"speed":1,"hp":3,"name":"A","sex":0})
		snapshot.monsters[30+i] = {6:10,7:10,8:0,9:20,10:20,11:10,13:10}
		snapshot.residents[50+i] = {1:50+i,2:15,5:50,6:100}
	scene.apply_motion(events,snapshot)
	scene.creature_step(snapshot,0)
	for id in [86,36,16,80,30,10,1]:
		scene.hits.queue({"target":id,"kind":1,"show":true,"leader":id==1,
			"monster":id in [30,36],"amount":1},Vector2.ZERO)
	var npc := Index.NPC_BASE+56
	scene.queue_other_action(npc,{"id":npc})
	# No actor was created for this hit. A later spawn cannot inherit it.
	scene.hits.queue({"target":90,"kind":1,"amount":1,"show":true,"monster":true},Vector2.ZERO)
	scene.advance(0.01,{"actors":0},0)
	assert(scene.hits.waiting()==[86,36,16])
	assert(scene.hits.recent()==[1,10,30,80])
	assert(scene.other_actions[npc].drain().is_empty())
	scene.advance(0.01,{"actors":0},0)
	assert(not scene.hits.waiting() and scene.hits.flying.size()==7)
	assert(scene.other_actions[npc].drain()==[{"id":npc}])
	# The leader group exceeds its one-slot limit on pass two and yields on pass three.
	scene.hits.reset_intervals()
	scene.hits.queue({"target":1,"amount":1,"kind":1,"show":true,"leader":true,"monster":false},Vector2.ZERO)
	scene.advance(0.01,{"actors":0},0)
	assert(scene.hits.waiting().has(1))
	scene.advance(0.01,{"actors":0},0)
	assert(not scene.hits.waiting())
	# The seventh player is waiting for its next turn. Releasing it must
	# also cancel queued text before an ID can be reused on the next map.
	scene.hits.queue({"target":16,"kind":1,"amount":1,"show":true,"monster":false},Vector2.ZERO)
	scene.update_player({"peer":16,"leave":true})
	assert(not scene.hits.waiting().has(16))
	scene.session({"phase":"loading_region"})
	assert(not scene.hits.flying and not scene.hits.waiting())
	scene.free()
	check_state_pass()
	print("PASS actor turns, independent roles, monsters, NPCs, bots and map cleanup")
	quit()

# A status consumes one host delta per actor turn. An aura reaching its
# deadline on a skipped frame waits to be removed, even while downloading.
func check_state_pass():
	var game := Field.new()
	root.add_child(game)
	game.local_actor = 1
	game.online = true
	game.alive = true
	game.frozen = true
	game.tables = {"maps":{str(game.map_id):{"Name":"Map"}}}
	game.clips = {"MeleeWNormalStand":{"period":100,"count":8},"MeleeWCut":{"period":100,"count":8}}
	game.terrain.mask.resize(1024*1024)
	var spell := {"CastActionID":11,"CastEffectID":0,"FixedAttackActionCount":0,
		"IsSkillNoAddAttackSpeedCooldown":true,"MaleCastSound":"","FemaleCastSound":""}
	game.spells = preload("res://src/game/spells.gd").new({"skills":{"42":spell}})
	var data := {"local_id":1,"monsters":{},"steering":[],"rate":60,"now":1000,
		"casts":[],"hits":[],"skill_events":[{1:16,2:1,3:42}]}
	for i in 7:
		game.update_player({"peer":10+i,"spawn":Vector2.ZERO,"speed":1,"sex":0,"hp":10,"name":"Peer","direction":0})
		data.monsters[30+i] = {6:10,7:10,8:0,9:20,10:20,11:10,13:10}
	var peer:Dictionary = game.players[16]
	var poison := {2:21,3:0.25,4:1}
	game.apply_motion([{"peer":16,"condition":poison}])
	data.steering = [{"monster":36,"condition":poison},{"monster":36,"spell":42,
		"point":Vector2(10,10),"direction":0,"speed":0,"special":false}]
	var aura := {1:16,3:99,4:1000,5:125,7:1}
	data.auras = [aura]
	frame(game,data)
	var monster:Dictionary = game.creatures[36]
	assert(peer.conditions.elapsed[21]==0 and monster.conditions.elapsed[21]==0)
	assert(peer.conditions.tint()==Color.WHITE and monster.conditions.tint()==Color.WHITE)
	assert(peer.combat_pose.waiting.name=="Magic" and monster.queued.name=="attack1")
	assert(game.magic.auras[Vector2i(16,99)].time==0)
	data.steering = []
	data.skill_events = []
	data.auras = []
	frame(game,data)
	assert(peer.conditions.elapsed[21]==0.125 and monster.conditions.elapsed[21]==0.125)
	assert(peer.conditions.tint()==Color("149900") and monster.conditions.tint()==Color("149900"))
	assert(peer.combat_pose.pose=="Magic" and monster.action=="attack1")
	assert(not game.magic.auras.has(Vector2i(16,99)))
	# The leader's third pass yields. A server removal still wins immediately.
	game.apply_motion([{"condition":poison}])
	aura[1] = 1
	aura[5] = -1
	game.magic.aura(aura,1000,60)
	aura[7] = 0
	data.auras = [aura]
	data.skill_events = [{1:1,2:0,3:42}]
	frame(game,data)
	assert(not game.magic.auras.has(Vector2i(1,99)))
	assert(game.conditions.elapsed[21]==0 and game.leader_action.waiting.name=="Magic")
	data.skill_events = []
	frame(game,data)
	assert(game.leader_action.pose=="Magic" and game.conditions.elapsed[21]==0.125)
	# HP from the server interrupts an action even outside the display slot.
	game.apply_motion([{"peer":16,"hp":0}])
	data.monsters[36][9] = 0
	frame(game,data)
	assert(peer.combat_pose.dead and peer.combat_pose.pose=="Die")
	assert(game.fallen.has(36) and not game.creatures.has(36))
	assert(not peer.conditions.active.has(21))
	game.apply_motion([{"peer":16,"hp":10}])
	data.monsters[36][9] = 20
	frame(game,data)
	assert(not peer.combat_pose.dead and not game.fallen.has(36))
	assert(game.creatures.has(36) and not game.creatures[36].has("queued"))
	game.free()
	var condition = preload("res://src/game/actors/conditions.gd").new()
	var motion = Field.Motion.new()
	condition.change({2:6,3:1.0,4:1},Vector2.ZERO,motion)
	condition.refresh(0.1,false)
	assert(not condition.stunned() and not condition.move_allowed())
	condition.refresh(0.1,true)
	assert(condition.stunned())
	condition.change({2:6,3:0.0,4:0},Vector2.ZERO,motion)
	condition.refresh(0.1,false)
	assert(condition.stunned() and condition.move_allowed())
	condition.refresh(0.1,true)
	assert(not condition.stunned())
	print("PASS actor state clocks, deferred cast, explicit removal, death and revival")

func frame(game,data:Dictionary):
	game.begin_actor_frame(0.125)
	game.receive_casts(data)
	game.creature_step(data,0.125)
	game.advance(0.125,{"actors":0},0)
