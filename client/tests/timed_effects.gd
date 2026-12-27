extends RefCounted

static func check(magic,duel,welfare):
	for code in [541,543]:
		welfare.request({"action":"open","kind":code},9)
		welfare.page = {2:true,3:[{1:1,2:1}],4:0,5:0} if code==541 else {1:[{2:1,3:1}],3:true,4:0,5:0}
		welfare.rows = [{"id":1,"threshold":1,"goods":"37,1","state":1}]
		welfare.receive(code+1,"9:1:1:700:37,3".to_utf8_buffer(),3,[],100)
		assert(welfare.snapshot(100,0.5).rolling)
		# Time spent paused does not advance the seven-second roll.
		assert(welfare.snapshot(99999,0).is_empty())
		for frame in 419:
			assert(welfare.snapshot(99999,1.0/60).is_empty())
		var final:Dictionary = welfare.snapshot(99999,1.0/60)
		assert(not final.rolling and final.rows[0].goods=="37,3" and final.record==(700 if code==541 else 0))   # nhận quà không đổi số ngày
		assert(welfare.snapshot(99999,1.0).is_empty())
		welfare.clear()

	var points := {9:Vector2(3,5),75:Vector2(10,11)}
	var row := {2:17,3:0,4:0,5:0.0,6:9}
	magic.burst(row,points,60,false)
	magic.complete(magic.take(),{"frames":[0,1,2,3,4],"image":null})
	assert(magic.advance(0.1,points)[0].rect==0)
	row[5] = 0.2
	magic.burst(row,points,60,false)
	for slot in [1,2,0]:
		var output:Array = magic.advance(0.1,points)
		assert(output.size()==1 and output[0].rect==slot)
	assert(magic.running.size()==1)
	magic.clear()
	duel.receive(50037,"9:75:Peer",[],[])
	magic.duel(duel.take_result(),9,{75:{}},60)
	assert(duel.take_result().is_empty())
	assert(magic.auras.has(Vector2i(9,62)) and magic.auras.has(Vector2i(75,63)))
	for i in 2:
		magic.complete(magic.take(),{"frames":[0,1],"image":null,"loop":true,"ground":false})
	for frame in 300:
		assert(magic.overlays(points,false,1.0/60).size()==2)
	assert(magic.overlays(points,false,1.0/60).is_empty() and not magic.auras)
	duel.receive(50037,"-1:75:Peer",[],[])
	magic.duel(duel.take_result(),9,{75:{}},60)
	assert(not magic.auras)
	duel.receive(50037,"75:75:Peer",[],[])
	magic.duel(duel.take_result(),9,{},60)
	assert(magic.auras.size()==1 and magic.auras.has(Vector2i(9,63)))
	magic.clear()
