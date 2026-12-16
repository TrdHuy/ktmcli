extends RefCounted

static func run(magic):
	var points := {9:Vector2(10,20)}
	for i in range(1,202):
		magic.spawn({1:i,2:i,3:10,4:20,5:10,6:20,7:-1,8:0,9:10.0,10:true,11:0.0},points,60,false)
		magic.burst({2:i,3:20,4:40,5:0.0,6:9},points,60,false)
		magic.aura({1:i,3:i,5:-1,7:1},0,60)
	magic.decorate(202,202,60)
	assert(magic.motion.size()==200 and magic.running.size()==200 and magic.auras.size()==200)
	assert(magic.pending.size()==600 and not magic.pending.has("202/Aura/0"))
	# Replacing the same object returns a slot before claiming another.
	magic.spawn({1:2,2:202,3:10,4:20,5:10,6:20,7:-1,8:0,9:10.0,10:true,11:0.0},points,60,false)
	assert(magic.motion.size()==200 and magic.motion.back().id==202)
	magic.burst({2:1,3:70,4:80,5:0.0,6:9},points,60,false)
	assert(magic.running.size()==200 and magic.running.back().point==Vector2(70,80))
	magic.aura({1:1,3:1,7:0},0,60)
	magic.decorate(202,202,60)
	assert(magic.auras.size()==200 and magic.auras[Vector2i(202,202)].cast)
	magic.spawn({"remove":1},points,60,false)
	magic.spawn({1:-1,2:201,3:10,4:20,5:10,6:20,7:-1,8:0,9:10.0,10:true,11:0.0},points,60,false)
	assert(magic.motion.size()==200 and magic.motion.back().uid==-1)
	magic.advance(3.0,points)
	magic.burst({2:201,3:20,4:40,5:0.0,6:9},points,60,false)
	assert(magic.running.size()==1 and magic.running[0].id==201)
	magic.clear()
	assert(not magic.running and not magic.auras and not magic.motion and not magic.pending)
	print("PASS independent effect limits, reuse after replacement, expiry and scene reset")
