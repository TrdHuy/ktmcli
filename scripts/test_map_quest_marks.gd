extends SceneTree

const Driver = preload("res://src/infra/network/driver/session.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")
const Frames = preload("res://tests/social_wire.gd")
const Data = preload("res://libs/gamedata/src/module.gd")
const Desk = preload("res://src/game/desk.gd")
const Radar = preload("res://src/game/radar.gd")
const NPC := 0x7F000000
const GUIDE := 3101
const TRADER := 42
const RETURN_MAIN := 4

# ProcessStartPlayGameCmd sends the NPC list of the current map, then answers 106.
class Server:
	var link := TCPServer.new()
	var peer:StreamPeerTCP
	var bytes := PackedByteArray()
	var map := 6
	var lists := {6:[{1:TRADER,2:0}],55:[{1:GUIDE,2:RETURN_MAIN},{1:TRADER,2:0}],14:[{1:GUIDE,2:0}]}
	var split := false
	var seen := []

	static func states(rows:Array) -> PackedByteArray:
		var body := PackedByteArray()
		for row in rows:
			var item:PackedByteArray = Codec.encode("npctask_state",row)
			body.append(10)
			body.append_array(Codec.varint(item.size()))
			body.append_array(item)
		return body

	func send(command:int,body):
		peer.put_data(Frames.frame(command,body))

	func npc(id:int,resource:int):
		send(408,Codec.encode("npcrole",{1:id,2:resource,5:150,6:120,9:true}))

	func tick():
		if not peer:
			if link.is_connection_available():
				peer = link.take_connection()
				peer.set_no_delay(true)
			return
		peer.poll()
		if peer.get_available_bytes()>0:
			bytes.append_array(peer.get_data(peer.get_available_bytes())[1])
		while bytes.size()>=11:
			var head := bytes.slice(0,6)
			Frames.mask_range(head,0,6,Driver.Wire.MASK)
			var size := head.decode_u32(0)+4
			if bytes.size()<size:
				return
			var packet := bytes.slice(0,size)
			bytes = bytes.slice(size)
			Frames.mask_range(packet,0,size,Driver.Wire.MASK)
			answer(packet.decode_u16(4),packet.slice(11))

	func answer(command:int,body:PackedByteArray):
		seen.append(command)
		match command:
			104: send(104,Codec.encode("role_data",{1:9,2:"An",12:map,13:70,14:30,16:50,17:50,29:lists[map]}))
			105: send(105,"9:0")
			106:
				send(154,states(lists[map]))
				if split:
					await Engine.get_main_loop().create_timer(0.05).timeout
				send(106,"9")
			123:
				map = Codec.decode("scmap_change",body)[3]
				send(123,Codec.encode("scmap_change",{1:9,2:1,3:map,4:900,5:200,7:-1}))

var server := Server.new()
var driver := Driver.new()
var game = preload("res://src/game/field.gd").new()
var desk := Desk.new()
var map_view := preload("res://src/ui/local_map.gd").new()

func _init():
	verify.call_deferred()

func wait(done:Callable):
	var end := Time.get_ticks_msec()+3000
	while not done.call():
		assert(Time.get_ticks_msec()<end,"server reply")
		if Time.get_ticks_msec()>=end:
			quit(1)
			return
		await process_frame

func draw():
	var frame := Data.Frame.new()
	frame.phase = "playing"
	frame.hero.npc_states = driver.character.get(29,[])
	frame.world.residents = driver.population.residents
	frame.world.npc_revision = driver.population.npc_revision
	frame.world.population = driver.population.drain()
	desk.read(frame)
	var session:Dictionary = desk.session
	session.rate = 30.0
	game.creature_step(session,0.1)
	map_view.sync_quests(session.npc_states,{})
	var state := {"trial":{"actors":0},"focus":Vector2.ZERO,"hero":Vector2.ZERO,"players":[]}
	return Radar.project(state,session,[],true,false)

func marked(id:int,effect:int) -> bool:
	return game.magic.auras.has(Vector2i(NPC+id,effect))

func travel(map:int):
	assert(driver.portal({"map":map,"key":1,"x":900,"y":200}))
	await wait(func(): return driver.transfer)
	assert(driver.map_id==map and not driver.active)
	game.sprite_index.clear()
	game.magic.auras.clear()
	driver.transfer = false
	assert(await driver.begin_play())

func meet(id:int,resource:int):
	server.npc(id,resource)
	await wait(func(): return driver.population.residents.has(id))

func verify():
	process_frame.connect(server.tick)
	assert(server.link.listen(0,"127.0.0.1")==OK)
	for node in [driver,game,map_view]:
		root.add_child(node)
	map_view.show()
	assert(driver.socket.open(server.link.get_local_port(),Time.get_ticks_msec()))
	await wait(func(): return driver.socket.poll(Time.get_ticks_msec()) and driver.socket.state==driver.Link.State.OPEN)
	driver.role_id = 9
	assert(await driver.enter() and await driver.begin_play())
	await meet(1,TRADER)
	var radar:Dictionary = draw()
	assert(not game.magic.auras and not map_view.states and radar.tasks.n1==0,"no quest on the first map")

	# The list comes before the 106 reply, in one read and then in two.
	for i in 2:
		server.split = i==1
		if i:
			await travel(6)
			draw()
			assert(not map_view.states,"the old map's marks are gone")
		await travel(55)
		await meet(7,GUIDE)
		radar = draw()
		assert(marked(7,68),"mark above the NPC after a map change")
		assert(map_view.states=={GUIDE:RETURN_MAIN},"mark on the large map after a map change")
		assert(radar.tasks.n7==RETURN_MAIN,"mark on the minimap after a map change")

	# Turning the quest in moves the mark to the next NPC.
	await meet(8,TRADER)
	server.send(153,"%d:0"%GUIDE)
	server.send(153,"%d:1"%TRADER)
	await wait(func(): return driver.population.residents[8].get("scene_task",0)==1)
	draw()
	assert(not marked(7,68) and marked(8,11) and map_view.states=={TRADER:1})

	# Nothing from the previous map survives a map without quests.
	await travel(14)
	await meet(7,GUIDE)
	radar = draw()
	assert(not game.magic.auras and not map_view.states and radar.tasks.n7==0)

	# Only the wait for 106 takes the list early.
	driver.active = false
	assert(driver.ingest(Frames.frame(154,Server.states([{1:GUIDE,2:1}])),105)==null)
	assert(driver.character[29][0][2]==0)
	process_frame.disconnect(server.tick)
	driver.drop()
	for node in [driver,game,map_view]:
		node.free()
	print("PASS quest marks after login, map changes and a finished quest")
	quit()
