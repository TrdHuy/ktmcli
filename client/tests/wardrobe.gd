extends RefCounted

static func run(Rack,Look,Updater):
	var rack = Rack.new()
	var pack = Updater.new()
	var parts := {"Rider":{"1":"horse"}}
	var items := {"7":{"ResMale":1,"ResFemale":2}}
	var order := {"DEFAULT":{"Dirs":{}},"RideMagic":{"Layers":{"13":[12.0,5.0,6.0,7.0,0.0,1.0,8.0,9.0,16.0,13.0,14.0]}}}
	for direction in 8:
		order.DEFAULT.Dirs[str(direction)] = [5.0,12.0,6.0,7.0,0.0,1.0,8.0,9.0,16.0,13.0,14.0]
	pack.actors.index = {"layers":{"actions":{"sword":{"normal":{"Magic":"Magic"},"ride":{"Magic":"RideMagic"}}},
		"order":{"Male":order,"Female":order}},"layers-Magic":{},"layers-RideMagic":{}}
	pack.actors.components = {}
	for sex in ["Male","Female"]:
		for slot in ["Armor","Head","Weapon","Mantle"]:
			parts[sex+slot] = {"0":"base","1":slot if slot!="Weapon" else "sword","2":slot if slot!="Weapon" else "sword"}
		add(pack,sex+"/Armor/Armor",{13:{5:[1],6:[1]},12:{5:[0],6:[0],7:[0]}})
		add(pack,sex+"/Helm/Head",{12:{0:[],1:[]}})
		add(pack,sex+"/Weapon/sword",{12:{8:[],9:[]}})
		add(pack,sex+"/Mantle/Mantle",{12:{16:[]}})
	add(pack,"Rider/horse",{13:{12:[0],13:[],14:[]},14:{12:[1]},15:{12:[2]}})
	for male in [true,false]:
		var prefix := "Male" if male else "Female"
		var basic:Dictionary = Look.wardrobe(parts,items,male,[],false)
		assert(basic=={"Armor":"base","Head":"base","Weapon":"base","Mantle":"","Rider":""})
		for riding in [true,false]:
			var skin:Dictionary = Look.wardrobe(parts,items,male,[7,7,7,7,7],riding)
			for direction in 8:
				assert(not rack.select(skin,male,direction,"Magic"))
				var job:Dictionary = rack.take()
				var result:Dictionary = pack.layers(job)
				assert(result.action==("RideMagic" if riding else "Magic"))
				assert(result.parts.Head.image==prefix+"/Helm/Head" and result.parts.Weapon.image==prefix+"/Weapon/sword")
				assert(result.parts.has("Rider")==riding and result.parts.Mantle.image==prefix+"/Mantle/Mantle")
				rack.complete(job,result)
				var key:String = rack.select(skin,male,direction,"Magic")
				var frames:Array = rack.cache[key]
				assert(frames.size()==2 and frames[0].size()==(11 if riding else 8))
				assert(frames[1].size()==(3 if riding else 2))
				# RideMagic direction 1 starts at body frame 12 and horse frame 13.
				if riding:
					var horse:Array = frames[0].filter(func(piece): return piece[3]==12)
					assert(horse.size()==1 and horse[0][0]==0 and horse[0][2]==[0])
					assert(frames[1].any(func(piece): return piece[3]==12 and piece[2]==[1]))
	# Cả 32 dáng đều vừa được hỏi nên không dáng nào bị bỏ. Lâu không ai hỏi thì về 24 dáng mới nhất (KiemTheMobile#364).
	assert(rack.cache.size()==32)
	var newest:Array = rack.cache.keys().slice(-24)
	for key in rack.used:
		rack.used[key] -= 60000
	rack.trim(Time.get_ticks_msec())
	assert(rack.cache.keys()==newest)
	rack.reset()
	for riding in [true,false]:
		var incomplete:Dictionary = Look.wardrobe(parts,items,false,[7,7,7],riding)
		assert(not rack.select(incomplete,false,1,"Magic"))
		var job:Dictionary = rack.take()
		var result:Dictionary = pack.layers(job)
		assert(result.action==("RideMagic" if riding else "Magic") and result.parts.size()==3)
		rack.complete(job,result)
	assert(rack.cache.size()==2)
	pack.retire_index()
	assert(not pack.actors.index and not pack.actors.has("components"))
	pack.free()
	print("PASS wardrobe routes, eight directions, missing horse and independently numbered tracks")

static func add(pack,folder:String,frames:Dictionary):
	var digest := folder.sha256_text()
	var group := {}
	for direction in 8:
		group[str(direction)] = {"sha256":digest,"url":"regions/"+digest+".zip","size":17}
	pack.actors.components[digest] = {"image":folder,"frames":frames}
	for action in ["Magic","RideMagic"]:
		pack.actors.index["layers-"+action][folder] = group
