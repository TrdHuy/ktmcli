extends SceneTree

const Proto = preload("res://src/infra/network/proto.gd")
const Connection = preload("res://src/infra/network/session.gd")
const Marks = preload("res://src/game/scene_marks.gd")
const Obstacles = preload("res://tests/obstacle_marks.gd")

func packet(body:PackedByteArray) -> PackedByteArray:
	var frame := PackedByteArray()
	frame.resize(6)
	frame.encode_u32(0,body.size()+2)
	frame.encode_u16(4,50009)
	frame.append_array(body)
	return frame

func _initialize():
	launch.call_deferred()

func launch():
	check_scene_instances()
	probe()
	verify()
	grid()
	lifecycle()
	print("PASS world markers and disabled grid")
	quit()

func verify():
	var link := Connection.new()
	root.add_child(link)
	var payload := PackedByteArray()
	for row in [{1:100,2:80,3:20,4:0.5},{1:75,2:95,3:10,4:0.0}]:
		Proto.append_value(payload,1,"g2_c_show_debug_object",row)
	link.driver.ingest(packet(payload))
	assert(link.driver.marks.pending.is_empty())
	link.driver.active = true
	link.phase = "playing"
	link.driver.ingest(packet(PackedByteArray([10,5,255])))
	assert(link.driver.marks.pending.is_empty())
	link.driver.ingest(packet(payload.compress(FileAccess.COMPRESSION_DEFLATE)))
	var data := link.snapshot()
	assert(data.scene_marks.size()==2 and link.snapshot().scene_marks.is_empty())
	var field := preload("res://src/game/field.gd").new()
	root.add_child(field)
	data.rate = 60
	field.receive_casts(data)
	var marks = field.scene_marks
	var units := []
	var origin := Vector2(30,150)
	preload("res://src/game/stage/overlays.gd").marks(units,marks.advance(0.1),origin)
	assert(units.size()==2)
	preload("res://src/game/stage/sprites.gd").order(units,origin,{})
	assert(units[0][0]==Vector2(105,55) and units[1][0]==Vector2(130,70))
	assert(preload("res://src/game/stage/overlays.gd").bounds(units[1][0],units[1][1])==Rect2(120,60,20,20))
	assert(marks.advance(0.25).size()==1)
	assert(marks.advance(0.25).is_empty())
	link.driver.ingest(packet(payload))
	assert(link.driver.marks.pending.size()==2)
	field.receive_casts(link.snapshot())
	assert(marks.incoming.size()==2)
	field.session({"phase":"guest"})
	assert(marks.incoming.is_empty() and marks.live.is_empty())
	field.free()
	link.driver.ingest(packet(payload))
	link.driver.drop()
	assert(link.driver.marks.pending.is_empty())
	link.free()

func grid():
	var view := Obstacles.new()
	var extent := Vector2i(36,36)
	var cell := Vector2i(16,32)
	var bytes := PackedByteArray()
	bytes.resize(extent.x*extent.y)
	bytes.fill(1)
	bytes[16*extent.x+15] = 0
	bytes[35*extent.x+35] = 0
	var point := Vector2(240,256)
	view.update(0,point,Vector2i.ZERO,extent,cell,bytes)
	assert(view.slots.is_empty())
	view.enable(true)
	view.update(0,point,Vector2i.ZERO,extent,cell,[])
	view.update(0.75,point,Vector2i.ZERO,extent,cell,bytes)
	assert(view.slots.is_empty())
	view.update(0.25,point,Vector2i.ZERO,extent,cell,bytes)
	assert(view.slots.has(Vector2i.ZERO) and view.slots.size()==1)
	assert(view.rectangles(point,Vector2.ZERO)==[Rect2(232,-528,16,32)])
	view.local = false
	view.update(0,point,Vector2i(240,512),extent,cell,bytes)
	assert(view.slots.has(Vector2i.ZERO))
	bytes.fill(0)
	view.update(0,point,Vector2i(256,512),extent,cell,bytes)
	assert(view.slots.size()==31*31)
	bytes.fill(1)
	view.update(0,point,Vector2i(256,512),extent,cell,bytes)
	assert(view.slots.is_empty())
	bytes[35*extent.x+35] = 0
	view.update(0,point,Vector2i(480,960),extent,cell,bytes)
	assert(view.slots.is_empty())

func lifecycle():
	const Diagnostics = preload("res://src/infra/network/diagnostics.gd")
	for level in Diagnostics.LEVELS:
		assert(Diagnostics.describe(false,level,Diagnostics.Event.PING_TIMEOUT).is_empty())
		var entry := Diagnostics.describe(true,level,Diagnostics.Event.PING_TIMEOUT)
		assert(entry=={"kind":level,"text":"Ping timeout"})
	assert(Diagnostics.describe(true,"unknown",0).is_empty())
	assert(Diagnostics.describe(true,"exception",-1).is_empty())
	assert(Diagnostics.describe(true,"log",999).is_empty())
	var host := preload("parts/retained_nodes.gd").new()
	var scene := Node.new()
	var item := Node2D.new()
	var active := Node2D.new()
	root.add_child(host)
	root.add_child(scene)
	scene.add_child(item)
	host.keep(item,true)
	host.keep(active)
	var detached := Node.new()
	var nested := Node.new()
	detached.add_child(nested)
	host.keep(nested)
	detached.free()
	assert(nested.is_inside_tree())
	scene.free()
	assert(is_instance_valid(item) and item.is_inside_tree())
	assert(not item.visible and not item.can_process())
	assert(active.visible and active.can_process())
	host.keep(active,true)
	assert(active.visible and active.can_process())
	host.free()

class Probe extends "res://src/infra/network/driver.gd":
	var sent := PackedByteArray()
	func write_frame(bytes:PackedByteArray) -> Error:
		sent = bytes
		return OK

func probe():
	const DebugEvents = preload("res://src/infra/network/diagnostics.gd")
	assert(not DebugEvents.describe(false,"error",DebugEvents.Event.SERVER_TEST))
	assert(DebugEvents.describe(true,"error",DebugEvents.Event.SERVER_TEST)=={"kind":"error","text":"Receive from GS:"})
	# A release stays silent even if a preset kept the debug feature.
	for editor in [true,false]:
		for flag in [true,false]:
			assert(not DebugEvents.allowed(false,editor,flag))
			assert(DebugEvents.allowed(true,editor,flag)==(editor or flag))
	assert(DebugEvents.field_count(PackedByteArray())==1)
	assert(DebugEvents.field_count(":mẫu::cuối:".to_utf8_buffer())==5)
	assert(DebugEvents.field_count(PackedByteArray([0,58,255,58]))==3)
	for level in ["log","warning","error"]:
		var field := DebugEvents.Event.SERVER_FIELD
		assert(DebugEvents.describe(true,level,field,2)=={"kind":level,"text":"Field 2: [redacted]"})
		assert(not DebugEvents.describe(false,level,field,2))
		assert(not DebugEvents.describe(true,level,field,-1))
	assert(not DebugEvents.exception(false,"PRIVATE_PROBE"))
	assert(not DebugEvents.exception(true,null))
	assert(DebugEvents.exception(true,"PRIVATE_PROBE")=={"kind":"exception","text":"Operation failed"})
	DebugEvents.report_exception(null)
	DebugEvents.report_exception("PRIVATE_PROBE")
	var driver := Probe.new()
	driver.active = true
	var inbound := packet(":mẫu::cuối:".to_utf8_buffer())
	inbound.encode_u16(4,32123)
	var body := PackedByteArray()
	Proto.append_value(body,1,"g2_c_show_debug_object",{1:5,2:4,3:1,4:0.1})
	driver.ingest(inbound+packet(body))
	assert(driver.marks.take().size()==1 and not driver.sent)
	assert(driver.send_test("abc:ở😀\r\n:"))
	preload("res://tests/social_wire.gd").mask_range(driver.sent,0,driver.sent.size(),driver.Wire.MASK)
	assert(driver.sent.decode_u16(4)==32123 and driver.sent.slice(11).hex_encode()=="6162633a3f3f3f0d0a3a")
	driver.free()
	print("PASS test packet ASCII, no auto send and following marker dispatch")

func check_scene_instances():
	var game := preload("res://src/game/field.gd").new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.frozen = true
	game.hero = Vector2(100,80)
	game.tables = {"maps":{str(game.map_id):{"Name":"Map"}}}
	game.clips = {"MeleeWNormalStand":{"period":100,"count":8}}
	game.terrain.grid.mask.resize(1024*1024)
	game.advance(0,{"actors":0},0)
	assert(not game.state.has("selection") and not game.state.auras)
	var first := game.magic.take()
	assert(first.id==75 and first.phase=="Aura")
	var image := {"frames":[[1],[2]],"image":null}
	game.magic.complete(first,image)
	game.sprite_index.select_npc(3)
	var id:int = game.sprite_index.marked
	game.sprite_index.residents[id] = {5:101,6:123}
	game.scene_marks.receive([{"point":game.hero,"size":12,"seconds":1.0}])
	game.motion.marker = Vector2(150,200)
	game.motion.path = [game.motion.marker]
	game.advance(0.1,{"actors":0},0)
	assert(game.state.selection==game.state.origin+Vector2(101,-123))
	assert(game.state.auras.size()==1 and game.state.auras[0].scale==0.5)
	assert(game.state.scene_marks.size()==1)
	game.sprite_index.residents[id][5] = 125
	game.motion.cancel()
	game.advance(0.1,{"actors":0},0)
	assert(game.state.selection==game.state.origin+Vector2(125,-123))
	assert(not game.state.auras and game.state.scene_marks.size()==1 and not game.magic.pending)
	game.session({"phase":"loading_region"})
	assert(not game.scene_marks.live and not game.sprite_index.marked and not game.ground.playback.has("key"))
	game.online = true
	game.advance(0,{"actors":0},0)
	assert(not game.state.has("selection") and not game.state.auras and not game.state.has("scene_marks"))
	var second := game.magic.take()
	assert(second.id==75 and second.epoch!=first.epoch)
	game.magic.complete(first,image)
	assert(game.magic.pending.has(second.key) and not game.magic.clips.has(second.key))
	game.free()
	print("PASS scene selection, independent click effect, scene marks and late map callbacks")
