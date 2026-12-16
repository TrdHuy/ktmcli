extends SceneTree
const Observer = preload("res://infra/browser_observation.gd")

func _initialize():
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
