extends SceneTree

const Registry = preload("res://game/actors/scene_objects.gd")
const Index = preload("res://game/actors/sprite_index.gd")
const Kind = Registry.Kind

func _initialize():
	check_identity()
	check_bound()
	check_frames()
	print("PASS scene object groups and frame schedule")
	quit()

func check_identity():
	var manager := Registry.new()
	var player := {"name":"actor","point":Vector2.ONE}
	var monster := {"name":"actor"}
	var players := {2:player}
	var monsters := {2:monster}
	manager.bind_sprites(players,monsters,{})
	manager.add(Kind.BOT,2,{"name":"bot"})
	manager.add(Kind.DROP,2,{"name":"drop"})
	assert(is_same(manager.find(2),player))
	players.erase(2)
	assert(is_same(manager.find(2),monster))
	manager.remove(Kind.MONSTER,2)
	assert(manager.find(2).name=="drop" and manager.find(2,true).is_empty())
	assert(manager.entries(Kind.DROP).size()==1 and manager.entries(41).is_empty())
	assert(manager.entries()==[{"name":"drop"},{"name":"bot"}])
	manager.clear()
	assert(manager.entries().is_empty() and manager.find(2).is_empty())
	var index := Index.new()
	index.residents[3] = monster
	assert(is_same(index.find(3,{3:player},{}),player))
	assert(is_same(index.find(3,{},{}),monster))
	index.clear()
	assert(index.find(3,{},{}).is_empty())

func check_frames():
	var manager := Registry.new()
	for group in Kind.values():
		for i in 9:
			manager.add(group,i,{"id":i})
		var expected := [2,6,6,6,6,0,0,0,2,6]
		assert(manager.frame(group).size()==expected[group])
	manager.remove(Kind.MONSTER,6)
	manager.add(Kind.MONSTER,7,{"id":17})
	manager.add(Kind.MONSTER,9,{"id":9})
	assert(manager.frame(Kind.MONSTER)==[{"id":17},{"id":8}])
	assert(manager.frame(Kind.MONSTER).size()==4)
	# An in-flight pass skips the removed ID. The next pass uses its
	# vacated dictionary slot, even though the replacement key is new.
	assert(manager.frame(Kind.MONSTER)==[{"id":4},{"id":5},{"id":9},{"id":17},{"id":8}])
	manager.remove(Kind.MONSTER,1)
	manager.remove(Kind.MONSTER,3)
	manager.add(Kind.MONSTER,23,{"id":23})
	manager.add(Kind.MONSTER,21,{"id":21})
	var ids := manager.entries(Kind.MONSTER).map(func(row):return row.id)
	assert(ids==[0,21,2,23,4,5,9,17,8])
	for batch in [[0],[21,2,23,4,5,9],[17,8]]:
		assert(manager.frame(Kind.MONSTER).map(func(row):return row.id)==batch)
	assert(manager.frame(Kind.DROP)==[{"id":2},{"id":3}])
	manager.clear()
	assert(manager.frame(Kind.DROP).is_empty())
	# A singleton group yields before the next pass after two renders.
	var solo := Registry.new()
	solo.add(Kind.LEADER,3,{"id":3})
	for count in [1,1,0,1,1,0]:
		assert(solo.frame(Kind.LEADER).size()==count)

func check_bound():
	var rows := {2:{"id":2},3:{"id":3},4:{"id":4}}
	var manager := Registry.new()
	manager.bind_sprites(rows,{},{})
	var before := manager.entries(Kind.PLAYER)
	rows.erase(3)
	rows[9] = {"id":9}
	assert(manager.frame(Kind.PLAYER)==[rows[2],rows[9],rows[4]])
	assert(before[1].id==3)
	manager.remove(Kind.PLAYER,4)
	manager.remove(Kind.PLAYER,2)
	manager.add(Kind.PLAYER,10,{"id":10})
	assert(manager.entries()==[rows[10],rows[9]])
	manager.clear()
	assert(not rows and not manager.entries())
	rows[5] = {"id":5}
	assert(manager.entries()==[rows[5]])
