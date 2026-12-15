extends RefCounted

static func run(game,driver,codec):
	var expected := [0,72,73,74,73,0,0,74,0,0,0,0]
	for kind in expected.size():
		var id := 900+kind
		driver.population.receive(122,codec.encode("monster_data",{1:id,6:100,7:100,9:100,10:100,11:9,17:kind}),55)
	var data := {"monsters":driver.population.monsters,"steering":[],"rate":21}
	game.creature_step(data,0)
	assert(game.magic.auras.size()==5 and game.magic.pending.size()==3)
	for kind in expected.size():
		if expected[kind]:
			var buff:Dictionary = game.magic.auras[Vector2i(900+kind,expected[kind])]
			assert(buff.time==-1.0 and not buff.has("cast"))
			buff.age = 0.3
	game.creature_step(data,0)
	for buff in game.magic.auras.values():
		assert(buff.age==0.3)
	data.monsters.clear()
	game.creature_step(data,0)
	game.magic.overlays(game.magic_points(),false,0.1)
	assert(game.magic.auras.is_empty())
	game.magic.clear()
	driver.population.receive(122,codec.encode("monster_data",{1:903,6:100,7:100,9:100,10:100,11:9,17:3}),55)
	data.rate = 20
	game.creature_step(data,0)
	assert(game.magic.pending.is_empty() and game.magic.auras.is_empty())
	data.monsters.clear()
	game.creature_step(data,0)
