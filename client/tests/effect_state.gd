extends RefCounted

static func run(fx):
	var zones := PackedByteArray()
	zones.resize(16)
	zones[6] = 3
	zones[9] = 2
	var shot := {"point":Vector2(39,40)}
	var clip := {"frames":[1,2],"image":null}
	fx.terrain(shot,0.199,zones,4)
	assert(fx.frame(shot,shot.point,clip,0).tint==Color.WHITE)
	fx.terrain(shot,0.001,zones,4)
	assert(fx.frame(shot,shot.point,clip,1).tint.a==0.5)
	shot.point = Vector2(40,39)
	fx.terrain(shot,0.1,zones,4)
	assert(shot.alpha==0.5)
	fx.terrain(shot,0.1,zones,4)
	assert(shot.alpha==1.0)
	shot.point = Vector2(80,0)
	fx.terrain(shot,0.2,zones,4)
	fx.terrain(shot,0.2,PackedByteArray(),4)
	assert(shot.alpha==1.0)
	var buff := {"age":0.7}
	assert(fx.attached(buff,0.2,false,0.25))
	assert(fx.attached(buff,0.1,true,1.0) and buff.alpha==0.25)
	assert(not fx.attached(buff,0.1,true,1.0))
	assert(not fx.attached(buff,0.1,false,0.5))
	assert(fx.attached(buff,0.1,false,0.5) and buff.age==0 and buff.alpha==0.5)
	var units := [[Vector2(1,100),"actor"]]
	var point := Vector2(1,100)
	var effects := [fx.frame(shot,point,clip,0),fx.frame(buff,point,clip,1,true),
		fx.frame(shot,Vector2(1,110),clip,1)]
	fx.enqueue(units,effects,Vector2(0,200))
	units.sort_custom(func(a,b): return a[0].y<b[0].y)
	assert(units[0][1].point.y==110 and units[1][1].ground and units[2][1]=="actor")
	assert(units[3][1].point==point and not units[3][1].ground)
	print("PASS effect sampling, projectile terrain, inherited alpha, pause, replay and depth")

static func integration(magic):
	var zones := PackedByteArray()
	zones.resize(16)
	zones[6] = 3
	var points := {9:Vector2(39,40)}
	var flight := {1:8,2:100,3:39,4:40,5:39,6:40,7:-1,8:100,9:2.0,10:true,11:0.0}
	var blast := {2:42,3:40,4:39,5:0.0,6:9}
	magic.spawn(flight,points,60,false)
	magic.burst(blast,points,60,false)
	magic.aura({1:9,3:70,4:0,5:-1,7:1},0,60)
	var clip := {"image":null,"frames":[1,2],"action":{"StartHeight":0,"LifeTime":18},"loop":true,"ground":true}
	while magic.pending:
		magic.complete(magic.take(),clip)
	var first:Array = magic.advance(0.2,points,zones,4)
	assert(first.size()==2 and first[0].tint.a==0.5 and first[1].tint.a==0.5)
	points[9] = Vector2(40,39)
	var second:Array = magic.advance(0.2,points,zones,4)
	assert(second[0].tint.a==1.0 and second[1].tint.a==0.5)
	var effects:Array = magic.overlays(points,false,0.2,false,{9:0.25})
	assert(effects.size()==1 and effects[0].tint.a==0.25 and effects[0].ground)
	assert(magic.overlays(points,true,0.2).is_empty())
	assert(magic.overlays(points,false,0.2)[0].rect==1)
	magic.clear()
	assert(magic.advance(0.2,points,zones,4).is_empty() and magic.overlays(points,false,0.2).is_empty())
	print("PASS explosion tracks target, stationary flight, owner concealment and reset")
	magic.aura({1:9,3:70,5:-1,7:1},0,60)
	magic.complete(magic.take(),clip)
	assert(magic.overlays(points,false,1.55)[0].rect==1)
	assert(magic.overlays(points,false,0.5)[0].rect==2)
	assert(magic.overlays(points,false,0.05)[0].rect==2)
	assert(magic.overlays(points,false,0.5)[0].rect==1)
	assert(magic.overlays(points,false,0.2)[0].rect==2)
	assert(not magic.overlays(points,true,0.2))
	assert(magic.overlays(points,false,0.2)[0].rect==1)
	magic.aura({1:9,3:70,4:100,5:500,7:1},350,60)
	assert(magic.overlays(points,false,0.125).size()==1)
	assert(not magic.overlays(points,false,0.125) and not magic.auras)
	magic.aura({1:9,3:71,4:0,5:125,7:1},0,60)
	assert(not magic.overlays(points,false,0.125) and not magic.auras)
	magic.complete(magic.take(),clip)
	assert(not magic.overlays(points,false,0.2))
	magic.aura({1:9,3:72,5:-1,7:1},0,60)
	assert(not magic.overlays({},false,0.2))
	magic.complete(magic.take(),clip)
	assert(not magic.overlays(points,false,0.2))
	magic.aura({1:9,3:73,5:-1,7:1},0,60)
	magic.complete(magic.take(),{"frames":[]})
	assert(not magic.overlays(points,false,0.2) and not magic.auras)
	print("PASS attached sprites wait per frame, repeat yield, re-enable, expiry and late loads")
	magic.clear()
	explosions(magic)

static func explosions(magic):
	var points := {9:Vector2(39,40)}
	var row := {2:17,3:10,4:30,5:0.2,6:9}
	var clip := {"frames":[0,1,2,3,4],"image":null,"sound":1,"name":"impact"}
	var zones := PackedByteArray()
	zones.resize(16)
	zones[6] = 1
	magic.burst(row,points,60,false)
	var job:Dictionary = magic.take()
	assert(not magic.advance(0.2,points,zones,4) and not magic.sounds)
	assert(not magic.advance(0.05,points,zones,4) and not magic.sounds)
	magic.complete(job,clip)
	var frame:Dictionary = magic.advance(0.05,points,zones,4)[0]
	assert(frame.rect==0 and frame.tint.a==0.5 and not frame.ground and magic.sounds=={"impact":1})
	points[9] = Vector2(40,39)
	frame = magic.advance(0.25,points,zones,4)[0]
	assert(frame.rect==0 and frame.point==points[9] and frame.tint.a==1 and not magic.sounds)
	# WaitForSeconds advances one sprite after a stall. The 0.5s destroy timer is separate.
	assert(magic.advance(0.2,points)[0].rect==1 and not magic.sounds)
	assert(not magic.advance(0.1,points) and not magic.running)

	# Retiring an old job cannot unlink the newer effect sharing its resource and owner.
	row[5] = 0.0
	magic.burst(row,points,60,false)
	assert(magic.advance(0.1,points)[0].rect==0)
	for repeat in 2:
		row[5] = 0.1
		magic.burst(row,points,60,false)
		assert(magic.advance(0.1,points)[0].rect==1 and not magic.sounds)
		var replacement:Array = magic.advance(0.1,points)
		assert(replacement.size()==1 and replacement[0].rect==0 and magic.sounds=={"impact":1})
		assert(magic.running.size()==1)
	magic.clear()
	# Without a target the same packet can produce two independent ground impacts.
	row[5] = 0.0
	for repeat in 2:
		magic.burst(row,{},60,false)
	magic.complete(magic.take(),clip)
	var pair:Array = magic.advance(0.1,points)
	assert(pair.size()==2 and pair[0].point==Vector2(10,30) and pair[1].point==pair[0].point)
	magic.clear()
	magic.burst(row,points,60,false)
	magic.complete(magic.take(),{"frames":[]})
	assert(not magic.advance(0.1,points) and not magic.sounds and not magic.running)
	magic.clear()
	magic.burst(row,points,60,false)
	job = magic.take()
	assert(not magic.advance(3.0,points) and not magic.running)
	magic.complete(job,clip)
	assert(not magic.advance(0.1,points) and not magic.sounds)
	print("PASS explosion delay, terrain, target, frame zero sound, lifetime, triple replacement and timeout")
