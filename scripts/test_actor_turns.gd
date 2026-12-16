extends SceneTree

const Field = preload("res://game/field.gd")
const Index = preload("res://game/actors/sprite_index.gd")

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
	assert(scene.hits.pending.keys()==[86,36,16])
	assert(scene.hits.last.keys()==[1,10,30,80])
	assert(scene.other_actions[npc].drain().is_empty())
	scene.advance(0.01,{"actors":0},0)
	assert(not scene.hits.pending and scene.hits.flying.size()==7)
	assert(scene.other_actions[npc].drain()==[{"id":npc}])
	# The leader group exceeds its one-slot limit on pass two and yields on pass three.
	scene.hits.last.clear()
	scene.hits.queue({"target":1,"amount":1,"kind":1,"show":true,"leader":true,"monster":false},Vector2.ZERO)
	scene.advance(0.01,{"actors":0},0)
	assert(scene.hits.pending.has(1))
	scene.advance(0.01,{"actors":0},0)
	assert(not scene.hits.pending)
	# The seventh player is waiting for its next turn. Releasing it must
	# also cancel queued text before an ID can be reused on the next map.
	scene.hits.queue({"target":16,"kind":1,"amount":1,"show":true,"monster":false},Vector2.ZERO)
	scene.update_player({"peer":16,"leave":true})
	assert(not scene.hits.pending.has(16))
	scene.session({"phase":"loading_region"})
	assert(not scene.hits.flying and not scene.hits.pending)
	scene.free()
	print("PASS actor turns, independent roles, monsters, NPCs, bots and map cleanup")
	quit()
