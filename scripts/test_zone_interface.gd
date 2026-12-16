extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game := preload("res://game/field.gd").new()
	root.add_child(game)
	var ui := preload("res://ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	ui.startup.hide()
	ui.ready_to_play = true
	ui.layout(Vector2(1280,720))
	var role := {"phase":"playing","role":9,"local_id":9,"name":"Sample","enabled":true,
		"display":"65|45|222|1|0|0|1|1|1|0|0|0|0|0|1","direction":5,"spawn":Vector2(12,35)}
	ui.board.enter_map(6)
	ui.show_session(role)
	game.session(role)
	assert(game.online and game.local_actor==role.local_id and game.pad.octant==5)
	assert(game.display[0]==65 and game.display[2]==222 and game.display[3]==1)
	ui.draw_state({"margin":0})
	assert(ui.team.me==9 and ui.people.me==9 and ui.chat.me=="Sample")
	assert(ui.bottom.visible and ui.top_functions.visible and not ui.bottom.admin.visible)
	assert(ui.chat.preview.visible and not ui.chat.special.visible and ui.team.mini.visible)
	assert(not ui.people.panel.visible and not ui.people.commands.visible and not ui.nearby.panel.visible)
	assert(not ui.nearby.target.visible and not ui.monster_face.visible)
	assert(not ui.board.panel.visible and not ui.board.streak.visible)
	for button in ui.board.buttons.values():
		assert(not button.visible)
	var initial := ui.layers.main.get_child_count()
	ui.chat.append({1:"World",3:"Alert",4:9},1000)
	ui.chat.follow([6,100,200],1000)
	assert(ui.chat.special.visible and ui.chat.events.pop_front().op=="chat_route")
	ui.board.accept(50062,{1:5})
	assert(ui.board.streak.visible)
	ui.nearby.launch.pressed.emit()
	assert(ui.nearby.panel.visible)
	var mobs := {7:{1:7,2:"Mob",4:0,5:1,9:12,10:13}}
	ui.monster_face.display(7,mobs,{},{},1000,true,true)
	assert(ui.monster_face.visible and ui.monster_face.role==7)

	# A map transfer keeps the zone's shared movement throttle and chat history.
	var transfer := {"phase":"loading_region","role":9,"enabled":true,"local_id":9}
	ui.show_session(transfer)
	game.session(transfer)
	assert(game.frozen and not game.online)
	ui.monster_face.display(7,mobs,{},{},1001,false,false)
	assert(ui.cover.visible and not ui.bottom.visible and not ui.chat.visible)
	assert(not ui.nearby.panel.visible and not ui.monster_face.visible and not ui.board.streak.visible)
	ui.board.enter_map(304)
	ui.show_session(role)
	game.session(role)
	assert(game.online and game.local_actor==role.local_id and game.pad.octant==5)
	assert(game.display[0]==65 and game.display[2]==222 and game.display[3]==1)
	ui.draw_state({"margin":0})
	assert(ui.board.panel.visible and not ui.team.mini.visible)
	assert(ui.layers.main.get_child_count()==initial and ui.chat.history.size()==1)
	ui.chat.follow([304,100,200],1499)
	assert(ui.chat.events.is_empty())
	ui.chat.follow([304,100,200],1500)
	assert(ui.chat.events.pop_front().op=="chat_route")

	# A fresh play zone must not inherit the previous role's click timestamp.
	ui.show_session({"phase":"guest","role":0,"enabled":true})
	assert(ui.chat.history.is_empty() and not ui.chat.special.visible)
	role.role = 10
	role.local_id = 10
	role.name = "New"
	ui.board.enter_map(6)
	ui.show_session(role)
	game.session(role)
	assert(game.online and game.local_actor==role.local_id and game.pad.octant==5)
	assert(game.display[0]==65 and game.display[2]==222 and game.display[3]==1)
	ui.draw_state({"margin":0})
	assert(ui.team.me==10 and ui.chat.me=="New" and ui.team.mini.visible)
	ui.chat.follow([6,100,200],1501)
	assert(ui.chat.events.size()==1 and ui.chat.events[0].op=="chat_route")
	game.free()
	ui.free()
	print("PASS zone interface entry, map transition and fresh role")
	quit()
