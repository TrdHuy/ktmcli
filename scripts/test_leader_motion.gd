extends SceneTree

# Module game không có ui và infra: lệnh đi lại nằm ở hàng đợi của nó.
class Scene extends "res://src/game/game_node.gd":
	const Touch = preload("res://src/game/contract/touch.gd")
	var moves := []

	func send_motion(packet:Dictionary):
		desk.move(packet)
		for order in controls().take_orders():
			assert(order.op=="motion" and not order.data.has("held_for_pose"))
			moves.append(order.data)

	# Một nút của ui đã giữ lần nhấc tay này.
	func lift(event:InputEventScreenTouch):
		var sample := Touch.new()
		sample.event = event
		sample.where = Touch.Where.CONTROL
		controls().touch(sample)

func _initialize():
	verify.call_deferred()

func verify():
	var scene := Scene.new()
	root.add_child(scene)
	var game = scene.field
	game.online = true
	game.alive = true
	game.map_id = 1
	game.hero = Vector2(100,100)
	game.speed = 10
	game.display[5] = 0
	game.suit = {"Armor":"custom","Head":"a","Weapon":"b","Mantle":"","Rider":""}
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.side = 32
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var here:Vector2 = game.hero
	var first:Dictionary = game.walk_to(Vector2(320,100))
	scene.send_motion(first)
	game.step(0.1)
	assert(game.hero==here and not scene.moves and not game.take_movement())
	var run:Dictionary = game.wardrobe.take()
	assert(run.action=="Run" and run.direction==6 and game.action.ends_with("Run"))
	game.motion.tired = true
	var second:Dictionary = game.walk_to(Vector2(100,300))
	scene.send_motion(second)
	game.step(0.1)
	assert(game.hero==here and game.motion.departure.target==second.target)
	# The old request may finish after a newer direction has taken ownership.
	game.wardrobe.cache[run.key] = [[1]]
	game.wardrobe.pending = ""
	game.step(0.1)
	var walk:Dictionary = game.wardrobe.take()
	assert(walk.action=="Walk" and walk.direction==4 and game.hero==here and not scene.moves)
	game.wardrobe.cache[walk.key] = [[2]]
	game.wardrobe.pending = ""
	game.step(0.1)
	assert(game.hero==Vector2(100,107) and game.suit_frame(true,0)==[2])
	scene.send_motion(game.take_movement())
	assert(scene.moves.size()==1 and scene.moves[0].target==second.target)
	game.step(0.1)
	assert(not game.take_movement())
	game.motion.cancel()
	var interrupted:Dictionary = game.walk_to(Vector2(300,115))
	game.motion.cancel()
	scene.send_motion(interrupted)
	game.step(0.1)
	assert(scene.moves.size()==1 and not game.take_movement())
	check_pad(scene)
	check_transition(scene)
	check_follow(game)
	check_run(scene)
	scene.free()
	print("PASS leader movement, first visible run and walk, replacement, touch release, transfer, pursuit")
	quit()

func check_pad(scene):
	var game = scene.field
	game.wardrobe.reset()
	game.motion.tired = false
	var pos:Vector2 = game.hero
	game.pad.owner_finger = 7
	game.pad.intent = Vector2.RIGHT
	game.step(0.1)
	assert(game.motion.departure and not game.take_movement() and game.hero==pos)
	var release := InputEventScreenTouch.new()
	release.index = 3
	scene.lift(release)
	assert(game.pad.owner_finger==7)
	# This release is consumed before the unhandled input phase.
	release.index = 7
	scene.lift(release)
	assert(game.pad.owner_finger==-1 and game.pad.intent.is_zero_approx())
	game.step(0.1)
	assert(not game.motion.departure and not game.motion.path and not game.take_movement())
	assert(game.hero==pos)
	game.lock_move = true
	game.pad.intent = Vector2.LEFT
	game.advance_leader(game.motion.last+200,0.1)
	game.pad.clear_motion()
	game.advance_leader(game.motion.last+200,0.1)
	assert(game.hero==pos and not game.take_movement())
	game.lock_move = false

func check_transition(scene):
	var game = scene.field
	game.wardrobe.reset()
	var old:Dictionary = game.walk_to(Vector2(300,115))
	game.step(0.1)
	var load:Dictionary = game.wardrobe.take()
	assert(load and game.motion.departure)
	game.pad.owner_finger = 8
	game.pad.intent = Vector2.RIGHT
	game.ground.pending.append({"due":0,"screen":Vector2(450,250)})
	game.session({"phase":"loading_region","local_id":7})
	assert(not game.motion.departure and not game.ground.pending and game.pad.owner_finger==-1)
	game.map_id = 2
	game.session({"phase":"playing","local_id":7,"spawn":Vector2(140,200),"name":"Player"})
	game.wardrobe.complete(load, {})
	scene.send_motion(old)
	game.step(0.1)
	assert(game.hero==Vector2(140,200) and not game.motion.path and not game.take_movement())
	assert(not game.wardrobe.failed and scene.moves.size()==1)
	game.display[5] = 1
	game.suit = {"Armor":"custom","Head":"a","Weapon":"b","Mantle":"","Rider":""}
	var hidden:Dictionary = game.walk_to(Vector2(200,200))
	scene.send_motion(hidden)
	assert(scene.moves.size()==2 and not game.motion.departure)
	game.motion.cancel()

func check_follow(game):
	game.casting.chasing = 9
	game.casting.selected = 17
	game.players[17] = {"point":Vector2(400,200)}
	var state := {"monsters":{}}
	var leg:Dictionary = game.follow_step(game.players[17].point,40,false,2000)
	assert(leg.target==Vector2i(170,200))
	game.players[17].point = Vector2(140,440)
	assert(not game.attack_step(state,2199))
	assert(game.attack_step(state,2200).target==Vector2i(140,230))
	assert(game.motion.follow_point(game.hero,game.players[17].point,10,true)==Vector2(140,215))
	game.players.clear()
	assert(not game.attack_step(state,2300) and game.casting.chasing==-1 and not game.motion.path)

func check_run(scene):
	var game = scene.field
	game.display[5] = 0
	game.wardrobe.reset()
	var here:Vector2 = game.hero
	scene.send_motion(game.walk_to(here+Vector2(200,0)))
	game.step(0.1)
	var request:Dictionary = game.wardrobe.take()
	assert(request.direction==6 and request.action=="Run" and game.hero==here)
	game.wardrobe.cache[request.key] = [[3]]
	game.wardrobe.pending = ""
	game.step(0.1)
	assert(game.hero==here+Vector2(15,0) and game.suit_frame(true,0)==[3])
	scene.send_motion(game.take_movement())
	assert(scene.moves.size()==3)
	game.motion.cancel()
	# A server correction supersedes the local request while loading.
	var stopped:Vector2 = game.hero
	scene.send_motion(game.walk_to(stopped+Vector2(0,200)))
	game.step(0.1)
	request = game.wardrobe.take()
	assert(request.direction==4 and game.motion.departure)
	game.motion.redirect(game.terrain,stopped,{"stop":stopped,"direction":2})
	game.wardrobe.cache[request.key] = [[4]]
	game.wardrobe.pending = ""
	game.step(0.1)
	assert(game.hero==stopped and not game.take_movement() and not game.motion.departure)
	assert(scene.moves.size()==3)
