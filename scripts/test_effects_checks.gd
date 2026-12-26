# Hiệu ứng chiêu, hào quang, âm thanh chiêu và vũ khí phát sáng.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_glow,
		check_attention,
		check_layers,
		check_bursts,
		check_flights,
		check_ground_fx,
		check_quest_anchors,
		check_auras,
		check_cast_fx,
		check_level_fx,
		check_spell_sounds]

func check_bursts():
	preload("res://tests/fx_pool.gd").run(preload("res://src/game/magic.gd").new())
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var magic = preload("res://src/game/magic.gd").new()
	var row := {1:7,2:1,3:100,4:200,5:0.25,6:9}
	driver.active = true
	driver.ingest(packed_frame(45013,Proto.encode("g2_c_bullet_explode",row)))
	var list := PackedByteArray()
	for i in 2:
		Proto.append_value(list,1,"g2_c_bullet_explode",row)
	driver.ingest(packed_frame(45018,list))
	assert(driver.take_bursts()==[row,row,row] and not driver.take_bursts())
	driver.free()
	var points := {9:Vector2(1,2)}
	magic.burst(row,points,20,false)
	magic.burst(row,points,60,true)
	assert(not magic.running)
	for i in 2:
		magic.burst(row,points,21,false)
	assert(magic.running.size()==1)
	var job:Dictionary = magic.take()
	assert(job.phase=="Explode" and not magic.take())
	assert(not magic.advance(0.25,points))
	assert(not magic.advance(1.0,points))
	var clip := {"image":null,"frames":[1,2]}
	magic.complete(job,clip)
	assert(magic.advance(0.25,points)[0].rect==1)
	points[9] = Vector2(2,3)
	var frame:Dictionary = magic.advance(0.25,points)[0]
	assert(frame.rect==2 and frame.point==points[9])
	assert(not magic.advance(0.1,points))
	magic.clear()
	magic.complete(job,clip)
	assert(not magic.clips)

func check_flights():
	preload("res://tests/flight_playback.gd").run(preload("res://src/game/magic.gd").new())
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var magic = preload("res://src/game/magic.gd").new()
	var row := {1:8,2:100,3:10,4:30,5:110,6:30,7:-1,8:100,9:2.0,10:true,11:0.25,12:9}
	driver.active = true
	driver.ingest(packed_frame(45012,Proto.encode("g2_c_create_bullet",row)))
	var list := PackedByteArray()
	Proto.append_value(list,1,"g2_c_create_bullet",row)
	driver.ingest(packed_frame(45017,list))
	assert(driver.take_flights()==[row,row])
	driver.free()
	for i in 16:
		assert(magic.direction(Vector2.RIGHT.rotated(i*PI/8))==posmod(12-i,16))
	magic.spawn(row,{},21,false)
	var job:Dictionary = magic.take()
	assert(job.direction==12)
	var clip := {"image":null,"frames":[1,2],"action":{"StartHeight":28,"LifeTime":18}}
	magic.complete(job,clip)
	assert(not magic.advance(0.25,{}))
	assert(magic.advance(0.5,{})[0].point==Vector2(10,30))
	assert(magic.advance(0.5,{})[0].point==Vector2(60,30))
	assert(magic.advance(0.1,{})[0].point==Vector2(110,30))
	assert(not magic.advance(0.1,{}))
	row[11] = 0.0
	row[7] = 9
	magic.spawn(row,{},60,false)
	assert(not magic.motion)
	var targets := {9:Vector2(110,30)}
	magic.spawn(row,targets,60,false)
	assert(magic.advance(0.25,targets)[0].point==Vector2(35,30))
	assert(not magic.advance(0.01,{}))
	row[7] = -1
	row[5] = 10
	magic.spawn(row,{},60,false)
	magic.spawn(row,{},60,false)
	assert(magic.motion.size()==1)
	magic.complete(magic.take(),clip)
	assert(magic.advance(0.5,{})[0].point==Vector2(10,48))
	assert(magic.advance(0.5,{})[0].point==Vector2(10,39))
	assert(magic.advance(0.1,{})[0].point==Vector2(10,30))
	magic.advance(0.1,{})
	var fade:Dictionary = magic.take()
	assert(fade.phase=="FadeOut")
	magic.complete(fade,{})
	assert(not magic.advance(0.1,{}) and not magic.motion)

func check_ground_fx():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var magic = preload("res://src/game/magic.gd").new()
	driver.active = true
	var row := {1:71,2:100,3:11,4:28,5:60.0,6:9}
	driver.ingest(packed_frame(50012,Proto.encode("trap_role",row)))
	driver.ingest(packed_frame(50013,"71".to_utf8_buffer()))
	driver.ingest(packed_frame(50013,"71:6".to_utf8_buffer()))
	var data:Array = driver.take_flights()
	driver.free()
	assert(data.size()==2 and data[0].ground and data[1].remove==71)
	magic.spawn(data[0],{},21,false)
	assert(magic.motion.size()==1 and magic.motion[0].point==Vector2(11,28))
	magic.spawn(data[1],{},10,true)
	assert(not magic.motion)
	magic.spawn(data[0],{},21,false)
	data[0][1] = 72
	data[0].ground = false
	magic.spawn(data[0],{},21,false)
	magic.advance(5.0,{})
	assert(magic.motion.size()==1 and magic.motion[0].uid==71)
	magic.advance(24.0,{})
	assert(magic.motion.size()==1)
	magic.advance(1.0,{})
	assert(not magic.motion)

func check_quest_anchors():
	const Sprites = preload("res://src/game/stage/sprites.gd")
	var actors = preload("res://src/game/sprite_index.gd").new()
	var magic = preload("res://src/game/magic.gd").new()
	var rows := {1:{1:1,2:77,5:8620,6:3260}}
	# First poses of main, side and daily markers, including the atlas model offset.
	var poses := {11:[1,1,59,64,-31,-150],12:[1,1,64,64,-33,-150],
		67:[1,1,59,62,-30,-160],68:[1,1,64,64,-32,-160],
		56:[1,1,61,63,-30,-150],57:[1,1,64,64,-33,-155]}
	var task := 0
	for id in poses:
		task += 1
		for mark in actors.sync(rows,[{1:77,2:task}],true):
			magic.aura(mark,0,60)
		var job:Dictionary = magic.take()
		assert(job.id==id)
		magic.complete(job,{"loop":true,"ground":false,"image":null,"frames":[poses[id]]})
		var points := {}
		actors.append_points(points,{},{},{})
		var layers:Array = magic.overlays(points,false,0.01)
		assert(layers.size()==1)
		for origin in [Vector2.ZERO,Vector2(-140,60)]:
			var corner := Sprites.effect_position(layers[0],origin)
			var expected:Vector2 = origin+Vector2(8620,-3260)+Vector2(poses[id][4],poses[id][5]-20)
			assert(corner==expected,"Quest marker %d at %s, expected %s" % [id,corner,expected])
	# Independent projectiles, explosions and the half-size walking target share that offset (#251).
	var free_fx := {"point":Vector2(20,10),"rect":[0,0,64,64,-192,108]}
	assert(Sprites.effect_position(free_fx,Vector2.ZERO)==Vector2(-172,78))
	free_fx.scale = 0.5
	assert(Sprites.effect_position(free_fx,Vector2.ZERO)==Vector2(-76,34))
	# An explosion sits on the monster it hit, not beside it.
	var struck := {7:Vector2(8735,2965)}
	magic.clear()
	magic.burst({2:21,3:8731,4:2970,5:0.0,6:7},struck,60,false)
	magic.complete(magic.take(),{"loop":false,"ground":false,"image":null,"frames":[[0,0,100,60,-50,-10]]})
	var blasts:Array = magic.advance(0.01,struck)
	assert(blasts.size()==1 and Sprites.effect_position(blasts[0],Vector2.ZERO)==Vector2(8685,-2995))

func check_auras():
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var magic = preload("res://src/game/magic.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	driver.peers[7] = {1:7}
	var row := {1:7,2:101,3:140,4:1000,5:5000,6:1,7:1}
	driver.ingest(packed_frame(45015,Proto.encode("g2_c_sprite_buff",row)))
	assert(driver.take_auras().size()==1 and not driver.take_status())
	driver.free()
	var points := {7:Vector2(1,1)}
	magic.aura(row,1000,20)
	assert(not magic.auras)
	magic.aura(row,1000,21)
	var job:Dictionary = magic.take()
	assert(job.phase=="Aura" and job.id==140)
	magic.complete(job,{"loop":true,"ground":false,"image":null,"frames":[0,1]})
	assert(magic.overlays(points,false,0.6)[0].rect==0)
	assert(magic.overlays(points,false,0.1)[0].rect==1)
	magic.aura(row,1600,21)
	assert(magic.overlays(points,false,0.1)[0].rect==0)
	assert(not magic.overlays(points,true,0.95))
	assert(not magic.overlays(points,false,0.1))
	assert(magic.overlays(points,false,0.1)[0].rect==0)
	magic.aura(row,6001,30)
	assert(not magic.overlays(points,false,0.1))
	row[5] = -1
	magic.aura(row,6001,30)
	assert(magic.overlays(points,false,10).size()==1)
	row[7] = 0
	magic.aura(row,20000,10)
	assert(not magic.auras)

func check_cast_fx():
	var magic = preload("res://src/game/magic.gd").new()
	var skill := {"CastEffectID":159,"MaleCastSound":"male","FemaleCastSound":"female"}
	magic.cast(9,skill,0,20,false)
	assert(not magic.pending)
	magic.cast(9,skill,1,21,true)
	var job:Dictionary = magic.take()
	assert(job.name=="female" and not magic.auras)
	magic.complete(job,{"name":job.name,"sound":1})
	magic.advance(0.1,{})
	assert(magic.sounds=={"female":1})
	magic.advance(0.1,{})
	assert(not magic.sounds)
	magic.cast(9,skill,0,21,false)
	magic.cast(7,skill,-1,21,false)
	assert(magic.auras.size()==2 and magic.voices=={"Cast/male":true})
	while true:
		job = magic.take()
		if not job:
			break
		if job.phase=="Aura":
			magic.complete(job,{"ground":false,"loop":false,"frames":[1],"image":null})
		else:
			magic.complete(job,{})
	var points := {9:Vector2.ZERO,7:Vector2.ONE}
	assert(magic.overlays(points,true,0.5,false).size()==2)
	assert(not magic.overlays(points,false,0.5,true))
	assert(not magic.overlays(points,false,0.1,false))
	assert(magic.overlays(points,false,0.1,false).size()==2)
	assert(magic.overlays(points,false,0.9,false).size()==2)
	assert(not magic.overlays(points,false,0.1,false))

func check_level_fx():
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,5:10,9:100}
	for body in ["9:10:110:0","8:11:20:0","9:11:10:0:50","9:11:30:0"]:
		driver.ingest(packed_frame(141,body.to_utf8_buffer()))
	assert(driver.take_levels()==[86] and not driver.take_levels())
	driver.free()

func check_spell_sounds():
	preload("res://tests/spell_pool.gd").run(root,preload("res://src/infra/content/spell_players.gd"))
	var audio = preload("res://src/infra/content/spell_players.gd").new()
	root.add_child(audio)
	var magic = preload("res://src/game/magic.gd").new()
	var job := {}
	var stream := AudioStreamWAV.new()
	stream.data = PackedByteArray([0,1,2,3])
	var clip := {"name":"impact","sound":stream}
	magic.cue(job,clip,0)
	audio.play(magic.sounds,60,20)
	assert(not audio.live)
	audio.play(magic.sounds,60,21)
	assert(audio.live.size()==1)
	var original = audio.live.impact
	audio.play(magic.sounds,10,60)
	assert(audio.live.impact==original and is_equal_approx(original.volume_linear,0.6))
	magic.sounds.clear()
	magic.cue(job,clip,0)
	assert(not magic.sounds)
	magic.cue(job,clip,1)
	magic.cue(job,clip,0)
	assert(magic.sounds.size()==1)
	original.finished.emit()
	assert(not audio.live)
	audio.play(magic.sounds,60,21)
	assert(audio.live.impact!=original)
	audio.clear()
	audio.free()

func check_attention():
	var crowd = preload("res://src/game/stage/crowd.gd").new()
	crowd.reset(true,{})
	var area := Rect2(-300,-300,600,600)
	crowd.replace({"units":[[21,34,"Guide",60,50,1,false],[22,34,"Guide",70,50,2,false]]})
	var vectors := [Vector2.UP,Vector2(-1,-1),Vector2.LEFT,Vector2(-1,1),Vector2.DOWN,Vector2(1,1),Vector2.RIGHT,Vector2(1,-1)]
	for heading in 8:
		crowd.watch(21,Vector2(60,50)+vectors[heading],0)
		assert(crowd.watching[21].direction==heading)
	crowd.watch(21,Vector2(100,50),0)
	var snapshot:Array = crowd.visible(area,Vector2.ZERO)
	assert(snapshot[0].key=="34/6/normalstand1" and snapshot[1].key=="34/2/normalstand1")
	crowd.orient(Vector2(60,70),199)
	assert(crowd.watching[21].direction==6)
	crowd.orient(Vector2(60,70),200)
	assert(crowd.watching[21].direction==4)
	crowd.watch(21,Vector2(10,50),250)
	assert(crowd.watching[21].direction==2)
	for n in range(1,51):
		crowd.orient(Vector2(10,50),250+200*n)
	assert(crowd.watching.has(21))
	crowd.orient(Vector2(10,50),10450)
	assert(not crowd.watching and crowd.visible(area,Vector2.ZERO)[0].key=="34/1/normalstand1")
	crowd.watch(21,Vector2(10,50),11000)
	crowd.replace({"units":[]})
	crowd.orient(Vector2.ZERO,11001)
	assert(not crowd.watching)
	print("PASS NPC facing, independent instances, rescheduling and restoration")

func check_layers():
	preload("res://tests/wardrobe.gd").run(preload("res://src/game/wardrobe.gd"),
		preload("res://src/game/presentation.gd"),preload("res://src/infra/content/updater.gd"))
	var rack = preload("res://src/game/wardrobe.gd").new()
	var skin := {"Head":"helm11","Armor":"armor01","Weapon":"danshoujian01","Mantle":"","Rider":""}
	var data := {"order":{"DEFAULT":{"Dirs":{"6":[5.0,0.0]}},"MeleeWRun":{"Layers":{"96":[0.0,5.0]}}},
		"action":"MeleeWRun","parts":{"Armor":{"image":"a","frames":{96:{5:[]},97:{5:[]}}},
			"Head":{"image":"b","frames":{96:{0:[]},97:{0:[]}}}}}
	assert(rack.select(skin,true,6,"Run")=="")
	var job:Dictionary = rack.take()
	assert(rack.take().is_empty())
	rack.reset()
	rack.complete(job,data)
	assert(not rack.cache)
	rack.select(skin,true,6,"Run")
	rack.complete(rack.take(),data)
	var key:String = rack.select(skin,true,6,"Run")
	assert(rack.cache[key][0][0][1]=="b" and rack.cache[key][1][0][1]=="a")
	assert(rack.select(skin,false,6,"Run")=="")
	rack.complete(rack.take(),{})
	assert(rack.failed.size()==1 and rack.cache.size()==1)
	print("PASS equipment frame-specific order, direction fallback and stale load")

func check_glow():
	preload("res://tests/mobile_post.gd").run(root,preload("res://src/game/camera/mobile.gd").new())
	preload("res://tests/equipment_glow.gd").run(preload("res://src/game/stage/equipment_glow.gd"))
	preload("res://tests/effect_state.gd").run(preload("res://src/game/effect_state.gd"))
	preload("res://tests/effect_state.gd").integration(preload("res://src/game/magic.gd").new())
