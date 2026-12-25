extends SceneTree

# Exercise the real input dispatch without contacting a server.
class Scene extends "parts/client_scene.gd":
	var orders := []

	func _ready():
		super()
		view.in_scene = true
		field.online = true
		field.alive = true
		field.display[6] = 0
		ui.state.size = get_viewport().get_visible_rect().size

	# Radar, nút, biểu tượng trạng thái và cần điều khiển.
	func covered(point:Vector2) -> bool:
		return ui.actions().hit(point).where!=Ui.Hit.Where.WORLD \
			or field.pad.over_controls(point,ui.state.size,field.pad_margin)

	func tap(index:int,pressed:bool,point:Vector2,cancel:=false,handled:=false):
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = point
		event.pressed = pressed
		event.canceled = cancel
		# handled: một bảng của ui nằm trên điểm chạm và nuốt sự kiện.
		var cover := Control.new()
		cover.size = get_viewport().get_visible_rect().size
		if handled:
			view.layers.add_ui(cover)
		ui._input(event)
		_input(event)
		if handled:
			release_press()
		else:
			_unhandled_input(event)
		cover.free()
		for order in game.controls().take_orders():
			if order.op=="stall":
				orders.append({"seller":order.data.id})

func _initialize():
	call_deferred("verify")

func check_folded_radar():
	var scene := Scene.new()
	root.add_child(scene)
	var game = scene.field
	var view := root.get_visible_rect().size
	var point := Vector2(view.x/2+40,48)
	var radar = scene.view.radar
	radar.show()
	radar.place(view/2)
	assert(scene.covered(point))
	radar.toggle()
	radar.clock_ms += radar.DURATION_MS
	radar.place(view/2)
	assert(not scene.covered(point))
	game.stage.sprites.crowd.reset(true,{})
	game.stage.sprites.onscreen.append({"actor":[21,42,true],"pos":game.to_local(point)+Vector2(0,50),"hostile":true})
	scene.game.world.targets.pick.tick(game,{21:{9:100,17:1}},0.0)
	scene.tap(0,true,point)
	assert(scene.game.world.targets.pick.touches.has(0))
	radar.toggle()
	radar.clock_ms += radar.DURATION_MS
	radar.place(view/2)
	scene.tap(0,false,point)
	assert(not scene.game.world.targets.pick.touches and scene.game.world.targets.pick.attacking==-1)
	radar.toggle()
	radar.clock_ms += radar.DURATION_MS
	radar.place(view/2)
	scene.tap(0,true,point)
	scene.tap(0,false,point)
	assert(scene.game.world.targets.pick.attacking==21)
	scene.free()
	print("PASS monster press after folding the minimap and release over restored UI")

func verify():
	check_folded_radar()
	const Click = preload("res://src/game/world_click.gd")
	var scene := Scene.new()
	root.add_child(scene)
	scene.view.local_map.show()
	assert(not scene.view.mount.visible and not scene.view.auto_panel.launch.visible)
	scene.view.local_map.dismiss()
	assert(scene.view.mount.visible and scene.view.auto_panel.launch.visible)
	var game = scene.field
	check_ground(scene)
	check_lock(game)
	game.local_actor = 12
	game.position = Vector2(17,19)
	game.scale = Vector2(1.2,1.2)
	var a := Vector2(420,320)
	var b := Vector2(615,330)
	var first:Vector2 = game.to_global(a-Vector2(10,50))
	var second:Vector2 = game.to_global(b-Vector2(10,50))
	game.state = {"players":[{"id":10,"pos":a},{"id":11,"pos":b},{"id":12,"pos":a}]}
	for id in [10,11,12]:
		game.players[id] = {"point":game.hero,"hp":1}
	assert(Click.role_at(a+Vector2(-60,-125),game.state.players,game.players,12)==10)
	assert(Click.role_at(a+Vector2(40,0),game.state.players,game.players,12)==-1)
	assert(game.role_at(first)==10 and game.role_at(second)==11)
	game.state.players.append({"id":11,"pos":a+Vector2(0,4)})
	assert(game.role_at(first)==11)
	game.state.players.pop_back()
	game.vendors[11] = "Shop"
	game.casting.selected = 21
	scene.game.world.targets.pick.attacking = 21
	# A tap on the ground queues a delayed move. Selecting a role before
	# that callback runs must keep the new target, even on a slow frame.
	game.state.origin = Vector2.ZERO
	var floor_at:Vector2 = game.to_global(Vector2(268,310))
	scene.tap(0,true,floor_at)
	scene.tap(0,false,floor_at)
	assert(game.ground.pending.size()==1)
	var due:int = game.ground.pending[0].due
	scene.tap(0,true,first)
	assert(game.role_touches.has(0) and game.casting.selected==21 and game.relations.target==0)
	scene.tap(1,true,second)
	assert(scene.orders.is_empty())
	scene.tap(0,false,first)
	assert(game.relations.target==10 and game.casting.selected==10 and game.auto_target.last==10 and scene.game.world.targets.pick.attacking==-1)
	assert(scene.game.world.targets.age==0.2 and scene.orders.is_empty())
	assert(game.check_ground(due+150,false).is_empty())
	assert(game.sprite_index.marked==10 and game.relations.target==10 and not game.ground.pending)
	scene.tap(1,false,second)
	assert(game.relations.target==11 and game.casting.selected==-1 and game.auto_target.last==-1 and scene.orders==[{"seller":11}])
	scene.tap(1,false,second)
	assert(scene.orders.size()==1)
	scene.tap(0,true,first)
	scene.tap(0,false,second)
	scene.tap(0,true,first)
	scene.tap(0,false,first,true)
	scene.tap(0,true,first)
	game.players[10] = game.players[10].duplicate()
	scene.tap(0,false,first)
	scene.tap(0,true,first)
	game.display[6] = 1
	scene.tap(0,false,first)
	assert(game.relations.target==10 and game.casting.selected==10)
	game.state.players[1].prefs = game.display.duplicate()
	scene.tap(0,true,second)
	scene.tap(0,false,second)
	assert(game.relations.target==11 and scene.orders.size()==2)
	game.state.players[1].erase("prefs")
	game.display[6] = 0
	scene.tap(0,true,first)
	scene.view.hud.skill_bar.cells = [[first,3]]
	scene.tap(0,false,first)
	scene.view.hud.skill_bar.cells = []
	scene.tap(0,true,first)
	scene.tap(0,false,first,false,true)
	scene.tap(0,true,first,false,true)
	scene.tap(0,false,first)
	assert(scene.orders.size()==2 and game.relations.target==11)
	var pad_point := Vector2(50,root.get_visible_rect().size.y-60)
	game.state.players[0].pos = game.to_local(pad_point)+Vector2(0,50)
	assert(game.role_at(pad_point)==10)
	var view := root.get_visible_rect().size
	assert(game.pad.presentation(view).get("alpha")==0.3)
	scene.tap(2,true,pad_point)
	assert(game.pad.presentation(view).alpha==1.0)
	scene.tap(3,false,pad_point)
	assert(game.pad.presentation(view).alpha==1.0)
	assert(game.pad.owner_finger==2 and not game.role_touches.has(2))
	scene.tap(2,false,pad_point)
	assert(game.pad.presentation(view).alpha==0.3)
	assert(game.pad.owner_finger==-1 and game.relations.target==11)
	game.state.players[0].pos = a
	scene.tap(0,true,first)
	game.state.players[0].pos += Vector2(130,0)
	scene.tap(0,false,first)
	assert(game.relations.target==11)
	game.state.players[0].pos = a
	scene.tap(0,true,first)
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	scene.tap(0,false,first)
	assert(game.relations.target==11)
	game.players[10].hp = 0
	assert(game.role_at(first)==-1)
	game.players[10].hp = 1
	scene.tap(0,true,first)
	game.session({"phase":"loading_region"})
	assert(game.role_touches.is_empty())
	check_target_identity(scene)
	scene.free()
	preload("res://tests/drop_labels.gd").run(preload("res://src/game/loot.gd").new(),preload("res://src/game/rating.gd").new())
	preload("res://tests/monster_face.gd").run(root,preload("res://src/game/field.gd").new(),preload("res://src/game/monster_pick.gd").new(),preload("res://src/ui/monster_face.gd").new())
	print("PASS peer hitbox, selection, vendor release, UI intercept, cancellation, multi-touch, reuse and map transition")
	quit()

func check_ground(scene):
	var game = scene.field
	game.position = Vector2(10,15)
	game.scale = Vector2(1.25,1.25)
	game.hero = Vector2(100,100)
	game.state = {"origin":Vector2(320,500)}
	game.terrain.grid.side = 32
	game.terrain.grid.extent = Vector2i(32,32)
	game.terrain.grid.mask.resize(1024)
	game.terrain.grid.mask.fill(1)
	game.terrain.grid.zones.resize(1024)
	var point:Vector2 = game.to_global(Vector2(520,300))
	scene.tap(0,true,point,false,true)
	scene.tap(1,true,point)
	scene.tap(1,false,point)
	scene.tap(0,false,point,false,true)
	assert(not game.ground.pending)
	scene.tap(0,true,point)
	scene.tap(0,false,point,true)
	assert(not game.ground.pending)
	scene.tap(0,true,point)
	scene.tap(0,false,point)
	scene._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not game.ground.pending)
	scene.tap(0,true,point)
	scene.tap(0,false,point)
	assert(game.ground.pending.size()==1)
	var due:int = game.ground.pending[0].due
	game.sprite_index.marked = 13
	assert(game.check_ground(due-1,false).is_empty() and game.sprite_index.marked==13)
	var move:Dictionary = game.check_ground(due,false)
	assert(game.sprite_index.marked==0)
	assert(move.origin==Vector2i(100,100) and move.target==Vector2i(200,200))
	assert(game.motion.path.back()==Vector2(200,200))
	game.terrain.grid.zones[330] = 1
	var clip := {"frames":[[1],[2]],"image":null}
	assert(not game.ground.marker(Vector2.INF,clip,0.75,game.terrain.grid.zones,32))
	var ring:Dictionary = game.ground.marker(game.motion.marker,clip,0.1,game.terrain.grid.zones,32)
	assert(ring.rect==[2] and ring.scale==0.5 and ring.tint.a==0.5)
	game.motion.cancel()
	assert(not game.motion.marker.is_finite())
	for reason in ["rate","stall","attack","animation","transition"]:
		scene.tap(0,true,point)
		scene.tap(0,false,point)
		var next:int = game.ground.pending.front().due
		if reason=="rate":
			game.ground.last = next-99
		else:
			game.ground.last = next-100
		game.casting.waiting = reason=="attack"
		game.frozen = reason=="transition"
		if reason=="animation":
			game.skill_timing.confirm({"CastActionID":11,"IsSkillNoAddAttackSpeedCooldown":true},next-100)
			assert(game.skill_finished(next))
			assert(not game.ready_to_move(next+99) and game.ready_to_move(next+100))
		var result:Dictionary = game.check_ground(next,reason=="stall")
		assert(result.has("warning") if reason=="stall" else not result)
		assert(not game.motion.path)
	game.frozen = false
	game.casting.waiting = false
	game.ground.reset()

	# Repeated target hits do not extend the first timer. A later ground
	# press executes after the original flag clears, exactly at its due time.
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = true
	game.ground.observe(touch)
	game.ground.mark_target(100)
	assert(game.ground.schedule(touch,120))
	game.ground.mark_target(150)
	assert(not game.ground.take(219).is_finite())
	assert(game.ground.take(220)==point)
	assert(game.ground.schedule(touch,221))
	game.ground.mark_target(222)
	assert(not game.ground.take(321).is_finite())
	game.ground.reset()
	assert(game.ground.target_until<0)

	var timer = game.skill_timing
	timer.update({"attack_speed":100,"cast_speed":25},{})
	timer.confirm({"CastActionID":11,"IsPhysical":false},10000)
	timer.update({"attack_speed":100,"cast_speed":100},{})
	assert(game.skill_finished(10200) and not game.ready_to_move(10549) and game.ready_to_move(10550))
	timer.confirm({"CastActionID":9,"FixedAttackActionCount":3},11000)
	assert(not game.ready_to_move(11699) and game.ready_to_move(11700))
	game.skill_timing = timer.get_script().new()

func check_lock(game):
	var motion = game.motion
	var here:Vector2 = game.hero
	assert(motion.advance(game.terrain,here,Vector2.RIGHT,10,1000,0.1,true)==here)
	assert(not motion.packet and motion.facing==6)
	assert(motion.sample(Vector2.DOWN,1199,true)==-1 and motion.facing==6)
	assert(motion.sample(Vector2.DOWN,1200,true)==-1 and motion.facing==4)
	assert(motion.sample(Vector2.LEFT,1400,true)==-1 and motion.facing==2)
	assert(motion.sample(Vector2.UP,1600,true)==-1 and motion.facing==0)
	assert(motion.sample(Vector2.UP,1799)==-1)
	assert(motion.sample(Vector2.UP,1800)==12)
	assert(motion.sample(Vector2.ZERO,1850)==-2)
	assert(motion.advance(game.terrain,here,Vector2.RIGHT,10,2300,0.1,false,false)==here)
	assert(not motion.held and not motion.packet)
	game.pad.intent = Vector2.RIGHT
	game.skill_timing.action_end = Time.get_ticks_msec()+200
	game.step(0.01)
	assert(game.hero==here and not motion.held and not motion.packet)
	game.skill_timing.action_end = -1
	game.speed = 10
	motion.last = -1000
	game.step(0.01)
	assert(motion.held and motion.packet.has("path"))
	game.pad.clear_motion()
	game.step(0.01)
	assert(motion.packet.has("stop"))
	game.pad.intent = Vector2.RIGHT
	game.loot.selling = true
	assert(game.joystick_notice().contains("bán hàng") and game.joystick_notice()=="")
	game.loot.selling = false
	game.conditions.active[9] = 1
	assert(game.joystick_notice().contains("khống chế"))
	game.conditions.active.clear()
	game.pad.clear_motion()
	assert(game.joystick_notice()=="")

# Một nhịp quét của game rồi khung mục tiêu của ui.
func refresh(scene,data:Dictionary,delta:float):
	scene.frame.world.nearby = data.nearby
	scene.frame.world.bot_headers = data.bot_headers
	scene.frame.hero.auto_config = data.auto_config
	scene.game.desk.read(scene.frame)
	scene.view.nearby.age += delta
	scene.game.world.targets.scan(delta)
	var picture := preload("res://src/ui/contract/scene.gd").new()
	picture.target_role = scene.field.relations.target
	scene.ui.state.target_role = picture.target_role
	scene.ui.window.show_target(picture)

func check_target_identity(scene):
	var game = scene.field
	var panel = scene.view.nearby
	panel.show()
	panel.launch.show()
	scene.view.people.show()
	scene.enter_phase("playing")
	game.visuals = {"factions":{}}
	var peer := {1:41,2:"Guest",4:1,5:10,16:2,17:9}
	var bot := {1:47,2:"Helper",4:2,5:15,16:4,17:5}
	var data := {"nearby":{41:peer},"bot_headers":{47:bot},"auto_config":{}}
	game.nearby_ids = data.nearby
	scene.game.world.targets.focus(41)
	assert(game.sprite_index.marked==41)
	refresh(scene,data,0.01)
	var avatar = panel.target.avatar
	avatar.button_down.emit()
	avatar.pressed.emit()
	var intent = panel.events.pop_front()
	assert(scene.flow.decide(intent.op,intent).op=="people")
	scene.act(intent)
	assert(scene.view.people.panel.visible and scene.view.people.selected_id==41)
	scene.view.people.choose("close",{})
	data.nearby[41] = peer.duplicate()
	scene.act(intent)
	assert(not scene.view.people.panel.visible)
	scene.game.world.targets.focus(47)
	refresh(scene,data,0.01)
	assert(panel.target.bot and panel.target.role==47 and avatar.disabled)
	scene.act(intent)
	assert(not scene.view.people.panel.visible)
	data.bot_headers.clear()
	refresh(scene,data,0.19)
	assert(panel.target.visible and game.relations.target==47)
	refresh(scene,data,0.02)
	assert(not panel.target.visible and game.relations.target==0)
	print("PASS typed target, browse routing, stale role handoff and 200ms bot expiry")
