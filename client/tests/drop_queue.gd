extends RefCounted

static func run(session_type,wire,loot_type):
	var session = session_type.new()
	var driver = session.driver
	driver.role_id = 9
	driver.character = driver.Proto.initial("role_data")
	driver.character[1] = 9
	driver.active = true
	driver.map_id = 55
	session.phase = "playing"
	var catalog := {"106":{"Name":"Tea","IconBundleDir":"bag","Icon":"tea"}}
	session.bind_dialog_items(catalog)
	var queue = driver.population.packs
	var loot = loot_type.new()
	var row := {1:9,2:31,3:42,4:20,5:106,6:123,7:8,8:"#ff0080",9:3,10:5,11:6}
	var packet = wire.frame(147,driver.Proto.encode("new_goods_pack_data",row))
	var next = wire.frame(147,driver.Proto.encode("new_goods_pack_data",{2:32,3:40,4:20,5:106}))
	driver.ingest(wire.frame(147,driver.Proto.encode("new_goods_pack_data",{2:33,5:999})))
	driver.ingest(packet+packet+next)
	assert(not queue.live and queue.pending.size()==3)
	for frame in range(1,5):
		queue.advance(frame,100*frame,0)
	assert(not queue.live)
	queue.advance(5,500,0)
	queue.advance(5,501,0)
	assert(queue.live.keys()==[31] and queue.pending.size()==2 and queue.live[31]==row)
	queue.advance(10,1000,0)
	assert(queue.live.keys()==[31] and queue.pending.size()==1 and queue.expires[31]==60500)
	queue.advance(15,1500,0)
	assert(queue.live.keys()==[31,32] and not queue.pending)
	var options = driver.preferences.defaults()[2]
	options[1] = true
	options[2] = 50
	options[10] = true
	assert(loot.nearest(1500,Vector2.ZERO,queue.live,catalog,[],options)==32)
	loot.project(queue.live,catalog,{},Vector2(0,100),Rect2(0,0,200,200),Vector2.ZERO,1.0,null,1500)
	assert(loot.labels.size()==2 and loot.labels[0].color==Color("ff0080"))
	queue.advance(16,60399,100)
	assert(queue.live.size()==2)
	queue.advance(17,60400,100)
	assert(not queue.live.has(31) and queue.live.has(32))
	queue.advance(18,61500,-1)
	assert(queue.live.has(32))
	queue.advance(19,61501,-1)
	assert(not queue.live and not queue.expires)
	print("PASS queued drops, duplicate frame and id, nearest selection and synced expiry")

	batched_expiry(session_type)
	driver.ingest(packet+next+packet)
	driver.ingest(wire.frame(148,"31:9"))
	assert(queue.pending.size()==1 and not queue.live)
	queue.advance(20,62000,0)
	assert(queue.live.keys()==[32])
	driver.ingest(next+wire.frame(148,"32:19"))
	assert(not queue.live and not queue.pending and not queue.expires)
	loot.project(queue.live,catalog,{},Vector2.ZERO,Rect2(),Vector2.ZERO,1.0)
	assert(not loot.headers and not loot.labels)
	driver.ingest(packet+next)
	queue.advance(25,63000,0)
	driver.population.clear()
	assert(not queue.live and not queue.pending and not queue.expires)
	driver.ingest(packet)
	queue.advance(30,Time.get_ticks_msec(),0)
	var state:Dictionary = session.snapshot()
	assert(state.drops.keys()==[31] and queue.last_frame==Engine.get_process_frames())
	driver.ingest(wire.frame(148,"31:9"))
	assert(session.snapshot().drops.is_empty())
	driver.free()
	session.free()
	print("PASS removal before and after spawn, map reset and id reuse")

# Compare against the scene manager with a budget of one. A frame yields
# before the third entry, even if the previous pass ended on another frame.
static func batched_expiry(session_type):
	var session = session_type.new()
	var queue = session.driver.population.packs
	queue.catalog = {"106":{}}
	for row in [[5,500,31],[10,1000,31],[15,1500,32]]:
		queue.enqueue({2:row[2],5:106})
		queue.advance(row[0],row[1],0)
	queue.advance(16,60499,0)
	queue.advance(17,60500,0)
	queue.advance(18,61499,0)
	queue.advance(19,61500,0)
	assert(queue.live.is_empty())
	# Drop 20 arrives one millisecond later, so it expires one millisecond later.
	for frame in range(20,56,5):
		queue.enqueue({2:frame,5:106})
		queue.advance(frame,62001 if frame==20 else 62000,0)
	for row in [
		[56,[20,30,35,40,45,50,55]],[57,[20,40,45,50,55]],[58,[20,50,55]],
		[59,[20,55]],[60,[55]],[61,[]],[62,[]]
	]:
		queue.advance(row[0],122000 if row[0]==56 else 122001,0)
		assert(queue.live.keys()==row[1] and queue.expires.keys()==row[1])
	session.driver.free()
	session.free()
	print("PASS drop render budget, duplicate slots, removal order and delayed insertion")
