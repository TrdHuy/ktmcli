extends SceneTree
const Observer = preload("res://src/infra/browser_observation.gd")

class Capture extends Observer:
	var ids := []
	func publish(_scene:String,active:Array,_online:bool,_point:Vector2,_phase:String,_role:Dictionary):
		ids = active

class Boot extends "legacy_main.gd":
	func _ready():
		# Exercise the real frame loop without booting the network or updater.
		add_child(infra)
		add_child(post)
		post.world.add_child(game)
		add_child(ui)
		waiting = true
		set_process(false)

func brief_login() -> bool:
	var scene := Boot.new()
	root.add_child(scene)
	var probe := Capture.new()
	scene.web_probe = probe
	probe.next_ms = Time.get_ticks_msec()+10000
	scene.ui.startup.release()
	scene.ui.show_session({"phase":"guest","role":0,"enabled":true})
	assert(scene.ui.form.login.is_visible_in_tree())
	scene._process(0)
	assert(probe.ids.is_empty())
	scene.ui.form.hide()
	probe.next_ms = 0
	scene._process(0)
	assert("login" not in probe.ids)
	assert(probe.sample("home",3,probe.ids,false,{},Vector2.ZERO).loading=="none")
	scene.free()
	return true

func _initialize():
	verify.call_deferred()

func role_screens() -> bool:
	var scene := Boot.new()
	root.add_child(scene)
	var capture := Capture.new()
	scene.web_probe = capture
	var form = scene.ui.form
	form.show()
	var image := ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))
	assert(form.await_roster({"scene":image}))
	assert(not form.picker.visible)
	scene.ui.client_dialog.present(preload("res://src/flow/client_dialog.gd").waiting("roster"))
	scene.observe_browser()
	assert(capture.ids.count("role-select")==1 and "dialog" in capture.ids)
	scene.ui.client_dialog.dismiss()
	form.display("roster",[])
	scene.observe_browser()
	assert(capture.ids.count("role-select")==1 and "dialog" not in capture.ids)
	form.display("loading_villages",[])
	scene.observe_browser()
	assert("role-select" not in capture.ids and "role-create" not in capture.ids)
	form.display("creation",[])
	scene.observe_browser()
	assert(capture.ids.count("role-create")==1 and "role-select" not in capture.ids)
	form.hide()
	scene.observe_browser()
	assert("role-select" not in capture.ids and "role-create" not in capture.ids)
	scene.free()
	return true

func check_dialog() -> bool:
	var scene := preload("test_advertise_item.gd").Scene.new()
	root.add_child(scene)
	var capture := Capture.new()
	scene.web_probe = capture
	var ui = scene.ui
	var model := preload("res://src/flow/client_dialog.gd")
	ui.client_dialog.present(model.waiting("directory"))
	scene.observe_browser()
	assert(capture.ids.count("dialog")==1)
	ui.message_box.present({1:1,2:0,3:"",4:"",5:["0"]})
	scene.observe_browser()
	assert(capture.ids.count("dialog")==1)
	ui.client_dialog.dismiss()
	scene.observe_browser()
	assert(capture.ids.count("dialog")==1)
	ui.message_box.dismiss()
	ui.client_dialog.present(model.welcome())
	scene.observe_browser()
	assert(not "dialog" in capture.ids)
	ui.client_dialog.present(model.message("Retry","",{}))
	ui.client_dialog.reply(true)
	scene.observe_browser()
	assert(not "dialog" in capture.ids)
	scene.free()
	return true

func verify():
	assert(check_dialog())
	assert(role_screens())
	assert(brief_login())
	var probe := Observer.new()
	assert(not Observer.available()) # Linux headless cannot publish.
	assert(probe.due(0) and not probe.due(249) and probe.due(250))
	assert(probe.due(900) and not probe.due(901))
	var screens := ["resource-update","game-loading","map-loading","dialog","role-create","role-select","server-select","login"]
	var startup := false
	for mask in 256:
		var active := []
		for i in screens.size():
			if mask&(1<<i):
				active.append(screens[i])
		var state := probe.sample("test",mask,active,false,{},Vector2.ZERO)
		startup = startup or mask>=128
		var expected := ["resources","game","game","map","map","map","map"]
		assert(state.loading==(expected[(mask&7)-1] if mask&7 else ("none" if startup else "bootstrap")))
		active.sort()
		assert(state.uiIds==active)
	var role := {1:14,2:"Test",5:12,7:30,41:22,9:4455667788,12:28,16:80,18:9,43:"private",
		27:[{2:123,3:-1,9:22,1:164},{2:234,3:4,9:1}]}
	var state := probe.sample("play",300,[],true,role,Vector2(1.7,-2.8))
	assert(state.playing and state.loading=="none" and state.x==1 and state.y==-2)
	assert(state.role=="Test" and state.rid==14 and state.map==28 and state.level==12)
	assert(state.hp==80 and state.mp==9 and state.experience==4455667788)
	assert(state.money==30 and state.boundMoney==22)
	assert(state.items==[{"id":123,"usingSlot":-1,"count":22},{"id":234,"usingSlot":4,"count":1}])
	assert(not JSON.stringify(state).contains("private"))
	var after := probe.sample("home",400,["login"],false,{},Vector2.ZERO)
	assert(after.items==null and not after.playing and after.role=="" and after.rid==0)
	# Positions expected by the original browser loop on its disposable world.
	role[12] = 6
	var born := probe.sample("play",500,[],true,role,Vector2(7800,3400))
	var moved := probe.sample("play",501,[],true,role,Vector2(7950,3400))
	var restored := Observer.new()
	restored.sample("home",1,["login"],false,{},Vector2.ZERO)
	var resumed := restored.sample("play",40,[],true,role,Vector2(7950,3400))
	if "--fixture" in OS.get_cmdline_user_args():
		print("QA_FIXTURE ",JSON.stringify([born,moved,after,resumed]))
	print("PASS browser observation: 256 screen combinations, cadence, role, goods and logout")
	quit()
