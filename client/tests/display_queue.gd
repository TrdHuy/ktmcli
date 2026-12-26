extends RefCounted

static func run(queue):
	var roles := {2:{},1:{}}
	var monsters := {1:{}}
	var residents := {1:{}}
	var bots := {2:{}}
	roles[2].role_record = bots[2]
	var old := [0]
	var saved := [1]
	queue.start(old,roles,bots,monsters,residents)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],saved)==old)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],saved)==saved)
	assert(queue.settings(queue.PEER,2,roles[2],saved)==old)
	var latest := [2]
	queue.start(saved,roles,bots,monsters,residents)
	queue.advance()
	assert(queue.settings(queue.PEER,1,roles[1],latest)==saved)
	assert(queue.settings(queue.PEER,2,roles[2],latest)==old)
	queue.advance()
	queue.advance()
	assert(queue.settings(queue.PEER,2,roles[2],latest)==latest)
	assert(queue.settings(queue.MONSTER,1,monsters[1],latest)==old)
	queue.advance()
	assert(queue.settings(queue.MONSTER,1,monsters[1],latest)==latest)
	assert(queue.settings(queue.NPC,1,residents[1],latest)==old)
	residents[1] = {}
	assert(queue.settings(queue.NPC,1,residents[1],latest)==latest)
	queue.advance()
	assert(queue.order.is_empty())
	queue.start(saved,roles,bots,monsters,residents)
	queue.reset()
	assert(queue.settings(queue.PEER,2,roles[2],latest)==latest)

static func audio(root,game,services):
	var secondary = game.get_script().new()
	root.add_child(secondary)
	reuse(secondary)
	secondary.free()
	secondary = game.get_script().new()
	root.add_child(secondary)
	scene_order(secondary)
	secondary.free()
	root.add_child(game)
	root.add_child(services)
	var clip := AudioStreamWAV.new()
	clip.data = PackedByteArray([0,0,0,0,0,0])
	services.speakers.voice.bind({"tone":clip})
	game.online = true
	game.local_actor = 11
	# The server can replace a bot with a player before withdrawing its row.
	# Queue by the live actor's record, not just presence of the stale ID.
	game.bot_headers = {13:{},12:{}}
	game.players = {13:{"role_record":game.bot_headers[13]},12:{"role_record":{}}}
	game.creatures = {14:{"point":Vector2.ZERO,"motion":{"facing":0},"opacity":{"depth":0.0}}}
	game.residents = {15:{}}
	var crowd = game.stage.sprites.crowd
	crowd.reset(true,{})
	var population := {"units":[[14,1,"Monster",0,0,0,true],[15,2,"NPC",0,0,0,false]]}
	for id in [1,2]:
		crowd.clips["%d/0/normalstand1"%id] = {"frames":[0,1],"sound":clip}
	game.state = {"origin":Vector2.ZERO,"area":Rect2(-10,-10,20,20),"action":"","cue":"","fraction":0.0}
	var before:Array = game.display.duplicate()
	before[1] = 75
	game.display = before
	var saved:Array = before.duplicate()
	saved[1] = 25
	game.apply_display(saved)
	var sequence := [12,13,[14,1,true],[15,2,false]]
	var sources := {}
	for turn in 5:
		game.display_queue.advance()
		game.state.display = game.display
		game.state.players = [{"id":12,"playback":"tone1","sound":"tone"},{"id":13,"playback":"tone1","sound":"tone"}]
		game.actor_request(population if turn==0 else {})
		game.state.voices = crowd.sounds(game.stage.sprites.onscreen,0.1)
		services.audio(game.state,false)
		assert(is_equal_approx(services.speakers.voice.volume_linear,0.25))
		for i in sequence.size():
			var source = services.speakers.units.live[sequence[i]].source
			assert(source==sources.get_or_add(i,source))
			assert(is_equal_approx(source.volume_linear,0.25 if i<turn else 0.75))
	# Without a leader, the first peer takes the current frame.
	game.online = false
	game.local_actor = -1
	game.apply_display(before)
	game.display_queue.advance()
	assert(game.display_queue.settings(0,12,game.players[12],before)==before)
	assert(game.display_queue.settings(0,13,game.players[13],before)==saved)
	services.free()
	game.free()
	print("PASS staggered leader, peer, bot, monster and NPC volume, absent leader and live source reuse")

static func reuse(game):
	game.bot_headers = {41:{},42:{},43:{},44:{}}
	var queue = game.display_queue
	for id in [1,41,2,42,3,43,4,44]:
		game.update_player({"peer":id,"spawn":Vector2.ONE,"role_record":game.bot_headers.get(id,{}),
			"direction":0,"speed":10,"name":str(id),"sex":0,"hp":1})
	# Release two peers and two bots in opposite orders. Each manager group
	# fills its most recently vacated position before appending a new ID.
	for id in [1,43,3,41]:
		game.update_player({"peer":id,"leave":true})
	game.bot_headers.merge({45:{},46:{}})
	for id in [45,5,46,6]:
		game.update_player({"peer":id,"spawn":Vector2.ONE,"role_record":game.bot_headers.get(id,{}),
			"direction":0,"speed":10,"name":str(id),"sex":0,"hp":1})
	for pass_id in 2:
		game.apply_display(game.display.duplicate())
		assert(queue.order.map(func(row):return row.y)==[6,2,5,4,45,42,46,44])
		while queue.order:
			queue.advance()
	print("PASS settings snapshot reuses released peer and bot slots independently")

static func scene_order(game):
	var data := {"monsters":{},"steering":[],"residents":{}}
	for id in [11,12,13]:
		data.monsters[id] = {6:50,7:100,8:0,9:20,10:20,11:10,13:10}
		data.residents[id+10] = {1:id+10,2:15,5:50,6:100}
	game.creature_step(data,0)
	data.monsters.erase(12)
	data.residents.erase(21)
	game.creature_step(data,0)
	data.monsters[14] = data.monsters[13].duplicate()
	data.residents[24] = {1:24,2:15,5:50,6:100}
	game.creature_step(data,0)
	var queue = game.display_queue
	var old:Array = game.display.duplicate()
	var saved:Array = old.duplicate()
	saved[1] = 10
	game.apply_display(saved)
	var ids := [11,14,13,24,22,23]
	assert(queue.order.map(func(row):return row.y)==ids)
	# A death keeps the same renderer until removal. A replacement must
	# never inherit that renderer's pending settings.
	data.monsters[14][9] = 0
	game.creature_step(data,0)
	assert(queue.settings(queue.MONSTER,14,game.fallen[14],saved)==old)
	var latest:Array = saved.duplicate()
	latest[1] = 20
	game.apply_display(latest)
	assert(queue.order.map(func(row):return row.y)==ids)
	data.monsters[14][9] = 20
	game.creature_step(data,0)
	assert(queue.settings(queue.MONSTER,14,game.creatures[14],latest)==latest)
	print("PASS settings on monsters, fallen actors, revived actors and residents")
