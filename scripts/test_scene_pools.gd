extends SceneTree

func _initialize():
	launch.call_deferred()

func launch():
	var source = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	check_actors(source.pools)
	check_controls(source.pools)
	check_passes(source.renders)
	preload("res://tests/fx_pool.gd").run(preload("res://game/actors/magic.gd").new())
	preload("res://tests/role_previews.gd").run(root,preload("res://ui/view.gd").new(),preload("res://game/actors/wardrobe.gd").new())
	print("PASS scene pools, display limits, isolated previews and group scheduling")
	quit()

func check_actors(meta:Dictionary):
	var crowd = preload("res://game/actors/crowd.gd").new()
	var role = preload("res://game/character_background.gd").new()
	var slots = preload("res://game/actors/sprite_trail.gd").Slots.new()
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
	var item = preload("res://game/loot.gd").new()
	var audio = preload("res://infra/content/spell_players.gd").new()
	for d in [["Item",item],["StandaloneAudioPlayer",audio]]:
		assert(d[1].idle.size()==int(meta[d[0]][0]) and d[1].LIMIT==int(meta[d[0]][1]))
	audio.free()
	var magic = preload("res://game/actors/magic.gd").new()
	assert(magic.FLIGHT_LIMIT==int(meta.Bullet[1]) and magic.EXPLOSION_LIMIT==int(meta.ExplodeEffect[1]) and magic.AURA_LIMIT==int(meta.Effect[1]))

func check_controls(meta:Dictionary):
	var gains := preload("res://ui/gains.gd").new()
	var signs := preload("res://ui/stall_labels.gd").new()
	for entry in [["UIBottomText",gains],["UIRoleShopName",signs]]:
		var node = entry[1]
		root.add_child(node)
		assert(node.pool.idle.size()==int(meta[entry[0]][0]))
		assert(node.pool.capacity==int(meta[entry[0]][1]))
		node.free()
	# Direct draws have no inactive Control instances to preallocate.
	for key in ["UIRoleHeader","UIItemHeader","UIMonsterHeader","UIMinimapReference"]:
		assert(preload("res://ui/hud/header_slots.gd").CAPACITY==int(meta[key][1]))
	for key in ["UITextLeaderDamageTaken","UITextLeaderDamage","UITextLeaderDamageCrit","UITextMiss"]:
		assert(preload("res://game/hits.gd").LIMIT_PER_STYLE==int(meta[key][1]))

func check_passes(renders:Array):
	var registry := preload("res://game/actors/scene_objects.gd").new()
	for kind in renders.size():
		var cap := int(renders[kind][0])
		var enabled:bool = renders[kind][1]
		for i in cap+2:
			registry.add(kind,i,{"id":i})
		# The reference yields only after exceeding the limit.
		assert(registry.frame(kind).size()==(cap+1 if enabled else 0))
		assert(registry.frame(kind).size()==(1 if enabled else 0))
