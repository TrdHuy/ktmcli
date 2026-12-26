extends SceneTree

const Field = preload("res://src/game/field.gd")
const Session = preload("res://src/infra/network/session.gd")
const Wire = preload("res://tests/social_wire.gd")
const ITEM = {"106":{"Name":"Tea","IconBundleDir":"bag","Icon":"tea"}}
const ROW = {2:31,3:230,4:100,5:106}

class Sink extends "res://src/infra/network/driver.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

var game := Field.new()
var session := Session.new()
var sink := Sink.new()

func _initialize():
	verify.call_deferred()

func place(zoom:float):
	game.drops = sink.population.drops
	game.loot.project(game.drops,ITEM,{},Vector2(0,300),Rect2(0,0,400,400),Vector2(100,100),zoom)
	return game.loot.labels[0].point

func emit_drop(frame:int):
	sink.ingest(Wire.frame(147,sink.Proto.encode("new_goods_pack_data",ROW)))
	sink.population.packs.advance(frame,100,0)

func read_packet(code:int,name:String) -> Dictionary:
	var packet:PackedByteArray = sink.frames.pop_front()
	preload("res://tests/social_wire.gd").mask_range(packet,0,packet.size(),sink.Wire.MASK)
	assert(packet.decode_u16(4)==code)
	return sink.Proto.decode(name,packet.slice(11))

func verify():
	root.add_child(game)
	session.driver.free()
	session.driver = sink
	root.add_child(session)
	sink.role_id = 9
	sink.character = {1:9}
	sink.active = true
	sink.map_id = 55
	session.phase = "playing"
	session.bind_dialog_items(ITEM)
	emit_drop(5)
	game.hero = Vector2(100,100)
	game.terrain.grid.side = 32
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	game.online = true
	game.alive = true
	# The visible pack is elevated after two long frames. Click its sprite,
	# but walk to the server position and submit the same pack ID.
	var visual := ITEM.duplicate(true)
	visual["106"].View = "tea"
	for ms in [100,700,1300,1900,2500,3100]:
		game.loot.project(sink.population.drops,visual,{},Vector2(0,200),Rect2(0,0,400,400),Vector2(100,100),1.0,null,ms)
	assert(game.loot.labels[0].world==Vector2(230,0) and not game.loot.headers[31].toss)
	var point:Vector2 = place(0.5)
	assert(game.loot.hit(point+Vector2(13,0))<0)
	point = place(2.0)
	assert(game.loot.hit(point+Vector2(49,0))==31)
	var finger := InputEventScreenTouch.new()
	finger.position = point
	finger.pressed = true
	assert(game.loot.press(finger))
	finger.pressed = false
	assert(game.loot.release(finger))
	game.motion.path = [Vector2(280,100)]
	assert(game.touch_drop(point))
	var stop := game.take_movement()
	assert(stop=={"stop":Vector2i(100,100),"direction":0})
	session.perform("motion",stop)
	var stopped := read_packet(413,"sprite_stop_move")
	assert(stopped[1]==9 and stopped[2]==100 and stopped[3]==100)
	var data := {"drops":sink.population.drops}
	var walk := game.quest_action(data,1000)
	assert(walk.target==Vector2i(185,100))
	session.perform("motion",walk)
	var route := read_packet(107,"sprite_move_data")
	assert(route[1]==9 and route[4]==185 and route[5]==100)
	game.hero = game.motion.integrate(game.hero,10,1.0)
	var take := game.quest_action(data,2000)
	assert(take=={"take":31,"goods":106})
	session.perform("take",take)
	assert(Wire.sent(sink)==[150,"9:31:106"])
	var error := "Vật phẩm này thuộc về người khác"
	sink.ingest(Wire.frame(50002,error))
	assert(sink.tips.pop_front()==error)
	assert(not game.quest_action(data,2100).has("take") and sink.population.drops.has(31))
	game.hero = Vector2(100,100)
	assert(game.touch_drop(point) and game.quest_action(data,3000).has("path"))
	sink.ingest(Wire.frame(148,"31:9"))
	emit_drop(10)
	game.hero = game.motion.integrate(game.hero,10,1.0)
	assert(not game.quest_action(data,4000).has("take") and game.loot.approach<0)
	assert(game.touch_drop(point) and game.loot.approach<0)
	point = place(1.0)
	assert(game.touch_drop(point))
	game.loot.selling = true
	assert(not game.quest_action(data,5000).has("take"))
	game.loot.selling = false
	assert(not game.quest_action(data,5100).has("take"))
	game.motion.path = [Vector2(280,100)]
	game.motion.departure = {"origin":game.hero}
	assert(game.touch_drop(point) and not game.take_movement())
	game.posture.flying = true
	assert(not game.quest_action(data,5300).has("take") and game.loot.approach<0)
	assert(game.touch_drop(point) and game.loot.approach<0)
	game.posture.flying = false
	game.conditions.active[Field.Conditions.STUN] = 1.0
	assert(game.touch_drop(point) and game.loot.approach<0)
	game.conditions.active.clear()
	game.casting.waiting = true
	assert(game.touch_drop(point) and game.loot.approach<0)
	game.casting.waiting = false
	game.skill_timing.action_end = Time.get_ticks_msec()+10000
	assert(game.touch_drop(point) and game.loot.approach<0)
	game.skill_timing.action_end = -1
	game.alive = false
	assert(game.touch_drop(point) and game.loot.approach<0)
	assert(not sink.frames)
	session.free()
	game.free()
	print("PASS drop click")
	quit()
