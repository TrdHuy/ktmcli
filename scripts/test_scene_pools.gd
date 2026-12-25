extends SceneTree

const Factory = preload("res://src/object_factory.gd")

func _initialize():
	launch.call_deferred()

func launch():
	var source = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	check_actors(source.pools)
	check_actor_cleanup(source.pools)
	check_controls(source.pools)
	check_passes(source.renders)
	preload("res://tests/portals.gd").run(preload("res://src/game/actors/portals.gd").new())
	preload("res://tests/fx_pool.gd").run(preload("res://src/game/actors/magic.gd").new())
	preload("res://tests/role_previews.gd").run(root,preload("res://src/ui/view.gd").new(),preload("res://src/game/actors/wardrobe.gd").new())
	print("PASS scene pools, display limits, isolated previews and group scheduling")
	quit()

func check_actors(meta:Dictionary):
	var crowd = preload("res://src/game/actors/crowd.gd").new()
	var role = preload("res://src/game/character_background.gd").new()
	var slots = preload("res://src/game/actors/sprite_trail.gd").Slots.new()
	var pools := {"Leader":role.groups[0],"OtherRole":role.groups[1],"Bot":role.groups[2],
		"Monster":crowd.monsters,"NPC":crowd.npcs,"GrowPoint":crowd.gathering,
		"DynamicArea":crowd.zones,"Teleport":crowd.gates,"SpriteRenderer":slots}
	var records := {"Monster":[1,1,true],"NPC":[2,1,false],"GrowPoint":[3,1,false,"gather"],
		"DynamicArea":[4,1,false,"zone"],"Teleport":[5,"gate",false]}
	for key in pools:
		var pool = pools[key]
		var limit := int(meta[key][1])
		assert(pool.idle.size()==int(meta[key][0]))
		var values := []
		for i in limit:
			var cell = pool.take()
			assert(cell!=null and (i==0 or not is_same(cell,values.back())))
			values.append(cell)
		assert(pool.take()==null)
		if pool==slots:
			var halves := [values[0],values[1]]
			slots.retire(halves)
			assert(not halves)
		elif pool in role.groups:
			pool.retire(values[0])
			pool.retire(values[1])
		else:
			var actor:Array = records[key]
			assert(crowd.clocks(actor)==pool)
			for i in 2:
				crowd.players[actor] = values[i]
				crowd.release_track(actor)
				crowd.release_track(actor)
		assert(is_same(pool.take(),values[0]) and is_same(pool.take(),values[1]) and pool.take()==null)
	# The direct paths remain available after every scene slot has been rented.
	check_direct_actors()
	for pool in pools.values():
		assert(pool.take()==null)
	check_direct_effects()
	var item = preload("res://src/game/loot.gd").new()
	var audio = preload("res://src/infra/content/spell_players.gd").new()
	for d in [["Item",item],["StandaloneAudioPlayer",audio]]:
		assert(d[1].idle.size()==int(meta[d[0]][0]) and d[1].LIMIT==int(meta[d[0]][1]))
	audio.free()
	var magic = preload("res://src/game/actors/magic.gd").new()
	assert(magic.FLIGHT_LIMIT==int(meta.Bullet[1]) and magic.EXPLOSION_LIMIT==int(meta.ExplodeEffect[1]) and magic.AURA_LIMIT==int(meta.Effect[1]))

# Fill every actor group concurrently, then replace each viewport at its
# limit. No retained frame, playback cursor or pending clip may cross owners.
func check_actor_cleanup(meta:Dictionary):
	var crowd = preload("res://src/game/actors/crowd.gd").new()
	var display := [0,0,0,0,0,0,0,0]
	var groups := {"Monster":[0,1,true],"NPC":[0,1,false],"GrowPoint":[0,1,false,"gather"],
		"DynamicArea":[0,1,false,"zone"],"Teleport":[0,"portal",false]}
	var records := []
	var admitted := 0
	for key in groups:
		var limit := int(meta[key][1])
		for i in limit+1:
			var actor:Array = groups[key].duplicate()
			actor[0] = records.size()+1
			records.append({"actor":actor,"portal":key=="Teleport","key":key,"overflow":i==limit})
		admitted += limit
	crowd.animate(records,1.0,display)
	assert(crowd.players.size()==admitted)
	var originals := {}
	for row in records:
		var track = crowd.players.get(row.actor)
		assert((track==null)==row.overflow)
		if track==null:
			assert(row.silent and row.slot==-1)
			continue
		track.image = 1
		track.rect = Rect2(1,1,1,1)
		track.cursor = 4
		originals[track] = row.key
	assert(originals.size()==admitted)
	var entering := []
	for old in records:
		if not old.overflow:
			var actor:Array = old.actor.duplicate()
			actor[0] += records.size()
			entering.append({"actor":actor,"portal":old.portal,"key":old.key})
	crowd.animate(entering,2.0,display)
	assert(crowd.players.size()==admitted)
	for row in entering:
		var track = crowd.players[row.actor]
		assert(originals[track]==row.key and originals.erase(track))
		assert(not row.has("held") and not track.image and track.rect==null and track.cursor==0)
	var old_job := {"key":"Monster","generation":crowd.generation}
	crowd.pending = old_job.key
	crowd.reset(false,{})
	crowd.reset(true,{})
	crowd.pending = old_job.key
	crowd.complete(old_job,{"frames":[1]})
	assert(not crowd.players and not crowd.clips and crowd.pending==old_job.key)
	for key in groups:
		var pool = crowd.clocks(groups[key])
		assert(pool.idle.size()==int(meta[key][1]) and pool.count==pool.idle.size())
		for track in pool.idle:
			assert(track.seen==0 and not track.image and track.rect==null)
	print("PASS viewport replacement, scene return and stale clip rejection across ",admitted," actor clocks")

func check_controls(meta:Dictionary):
	var gains := preload("res://src/ui/gains.gd").new()
	var signs := preload("res://src/ui/stall_labels.gd").new()
	for entry in [["UIBottomText",gains],["UIRoleShopName",signs]]:
		var node = entry[1]
		root.add_child(node)
		assert(node.pool.idle.size()==int(meta[entry[0]][0]))
		assert(node.pool.capacity==int(meta[entry[0]][1]))
		if node==signs:
			check_sign_cleanup(signs,node.pool.capacity)
		node.free()
	# Direct draws have no inactive Control instances to preallocate.
	for key in ["UIRoleHeader","UIItemHeader","UIMonsterHeader","UIMinimapReference"]:
		assert(preload("res://src/ui/hud/header_slots.gd").CAPACITY==int(meta[key][1]))
	for key in ["UITextLeaderDamageTaken","UITextLeaderDamage","UITextLeaderDamageCrit","UITextMiss"]:
		assert(hit_pool()==int(meta[key][1]))

# Labels of one style shown together when more targets are hit at once.
func hit_pool() -> int:
	var hits = preload("res://src/game/hits.gd").new()
	for id in 600:
		hits.queue({"target":id+1,"show":true,"kind":1,"amount":0,"monster":true,"taken":false,"leader":false},Vector2.ZERO)
	return hits.advance(1000,Vector2.ZERO).size()

func check_sign_cleanup(signs,limit:int):
	var rows := []
	var vendors := {}
	for id in range(1,limit+2):
		rows.append({"id":id,"leader":false,"point":Vector2.ONE,"mounted":false})
		vendors[id] = str(id)
	signs.update_rows(rows,vendors,"",1,1,0)
	signs.update_rows(rows,vendors,"",1,1,100)
	assert(signs.active.size()==limit and signs.get_child_count()==limit)
	assert(not signs.active.has(limit+1) and not signs.pool.can_grow())
	var first:Dictionary = signs.active[1]
	var sign:Button = first.sign
	sign.pressed.emit()
	assert(signs.selected==1)
	rows.pop_front()
	signs.update_rows(rows,vendors,"",1,1,101)
	assert(signs.take()==0 and not sign.visible and sign.position==Vector2.ZERO)
	assert(signs.active[limit+1].sign==sign and not signs.pool.release(sign,first.token))
	signs.update_rows(rows,vendors,"",1,1,201)
	assert(sign.text==str(limit+1) and sign.pressed.get_connections().size()==1)
	sign.pressed.emit()
	assert(signs.take()==limit+1)
	signs.update_rows([],{},"",1,2,202)
	assert(signs.pool.size()==limit and not signs.pool.busy and not signs.active)
	for child in signs.get_children():
		assert(not child.visible and child.text=="" and child.position==Vector2.ZERO)
		assert(child.pressed.get_connections().is_empty())
	print("PASS full seller pool, click transfer, stale release and scene cleanup for ",limit," signs")

func check_passes(renders:Array):
	var registry := preload("res://src/game/actors/scene_objects.gd").new()
	for kind in renders.size():
		var cap := int(renders[kind][0])
		var enabled:bool = renders[kind][1]
		for i in cap+2:
			registry.add(kind,i,{"id":i})
		# The reference yields only after exceeding the limit.
		assert(registry.frame(kind).size()==(cap+1 if enabled else 0))
		assert(registry.frame(kind).size()==(1 if enabled else 0))

func check_direct_actors():
	var hero := Factory.make_leader()
	var peer := Factory.make_other_role()
	assert(hero.show_mp and not peer.show_mp)
	assert(hero.map_color!=peer.map_color and hero.name_color!=peer.name_color)
	hero.action.play("attack1",3,0.2)
	peer.refresh_peer("enemy")
	assert(hero.action.facing==3 and peer.action.pose.is_empty())
	assert(Factory.make_leader().action.pose.is_empty())
	assert(peer.name_color!=Factory.make_other_role().name_color)
	var monster := Factory.make_monster()
	var npc := Factory.make_npc()
	var gate := Factory.make_teleport()
	assert(monster.hostile and not npc.hostile)
	for actor in [monster,npc,gate]:
		actor.bind("1/0/normalstand1",1,{},0.0)
		assert(actor.sample(0.0,2,false)==0)
		assert(actor.sample(0.5,2,false)==1)
	assert(Factory.make_monster().key.is_empty() and Factory.make_npc().key.is_empty())
	gate.visual.tint = Color.TRANSPARENT
	var second := Factory.make_teleport()
	assert(second.key.is_empty() and second.visual=={"tint":Color.WHITE,"depth":0.0,"phase":-1.0})
	print("PASS standalone roles, creatures and gate with all scene slots occupied")

func check_direct_effects():
	var bullet := Factory.make_bullet()
	var blast := Factory.make_explode_effect()
	var flight := {1:4,2:1,3:0,4:0,5:100,6:0,7:-1,8:100,9:1.0,10:true,11:0.0}
	var impact := {2:1,3:20,4:40,5:0.0,6:9}
	var points := {9:Vector2(30,60)}
	var clip := {"image":ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8)),
		"frames":[Rect2(0,0,1,1),Rect2(1,0,1,1)]}
	bullet.bind(flight,points,60,false)
	blast.bind(impact,points,60,false)
	for effect in [bullet,blast]:
		var player = effect.playback
		var old:Dictionary = player.take()
		effect.bind(flight if effect==bullet else impact,points,60,false)
		player.complete(old,clip)
		assert(player.clips.is_empty())
		var job:Dictionary = player.take()
		assert(job.phase==("Fly" if effect==bullet else "Explode"))
		player.complete(job,clip)
	assert(Factory.make_bullet().playback.motion.is_empty())
	assert(Factory.make_explode_effect().playback.running.is_empty())
	assert(bullet.playback.advance(0.25,points)[0].point==Vector2.ZERO)
	assert(bullet.playback.advance(0.25,points)[0].point==Vector2(25,0))
	assert(blast.playback.advance(0.25,points)[0].point==points[9])
	points[9] += Vector2(2,5)
	assert(blast.playback.advance(0.25,points)[0].point==points[9])
	assert(blast.playback.advance(0.01,points).is_empty() and bullet.playback.motion.size()==1)
	print("PASS standalone effect movement, target tracking, stale loads and separate expiry")
