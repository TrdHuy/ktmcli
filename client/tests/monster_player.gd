extends RefCounted

static func run(Crowd,Player):
	check_groups(Crowd.new())
	var player = Player.new()
	player.bind("1/0/normalstand1",0,{},0.0)
	assert(player.sample(0.0,2,false)==0)
	assert(player.sample(0.2,2,true)==0 and player.sample(2.5,2,true)==0)
	assert(player.sample(3.0,2,false)==1)
	assert(player.sample(3.5,2,false,0.8)==1 and player.cursor==-1)
	assert(player.sample(4.0,2,false)==1)
	assert(player.sample(4.3,2,false)==0)
	player.bind("1/0/wound",0,{"period":0.6},5.0)
	assert(player.sample(5.0,3,false)==0)
	assert(player.sample(5.8,3,false)==1)
	assert(player.sample(6.0,3,false)==2)
	assert(player.sample(6.2,3,false)==2 and player.ended)
	# The original attack coroutine continues from CurrentFrameID and
	# increments before drawing. A shorter clip can immediately complete.
	player.bind("1/0/attack2",1,{"period":0.2},6.3)
	assert(player.sample(6.3,3,false)==-1 and player.ended and not player.voiced)
	# The end of a longer normal attack dispatches only one completion
	# per update. A new action cancels outstanding visual callbacks.
	player = Player.new()
	player.bind("1/0/attack1",2,{"period":0.3,"attack_count":3},0.0)
	assert(player.sample(0.0,3,false)==1 and player.remaining==3)
	assert(player.sample(0.1,3,false)==2 and player.remaining==3)
	assert(player.sample(0.2,3,false)==2 and player.remaining==2)
	assert(player.sample(0.3,3,false)==2 and player.remaining==1)
	player.bind("1/0/normalrun",3,{"period":0.6},0.31)
	assert(player.sample(0.31,4,false)==0 and player.voiced and not player.ended)
	var crowd = Crowd.new()
	var area := Rect2(0,0,300,300)
	var origin := Vector2(0,300)
	var display := [0,0,0,0,0,0,0,0]
	var unit := {"facing":-1,"depth":0.0,"action":"normalrun","point":Vector2(50,50),"period":0.8,"phase":0.9}
	crowd.reset(true,{})
	crowd.replace({"units":[[11,1,"One",50,50,-1,true]]})
	crowd.moving[11] = unit
	var rows:Array = crowd.visible(area,origin)
	var request:Dictionary = crowd.next(rows)
	assert(request.direction==0)
	crowd.animate(rows,0.0,display)
	assert(not crowd.frame(rows[0],0.0))
	var clip := {"frames":[[1],[2],[3],[4]],"image":1,"sound":1}
	crowd.complete(request,clip)
	crowd.next(rows)
	crowd.animate(rows,2.0,display)
	assert(crowd.frame(rows[0],2.0).rect==[1])
	assert(crowd.sounds(rows,2.0).values()[0].first)
	crowd.animate(rows,2.2,display)
	assert(crowd.frame(rows[0],2.2).rect==[2])
	unit.action = "attack1"
	rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),clip)
	crowd.animate(rows,2.4,display)
	assert(crowd.frame(rows[0],2.4).rect==[3] and not crowd.sounds(rows,2.4))
	unit.action = "attack2"
	rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),{"image":2,"frames":[[9],[10]]})
	crowd.animate(rows,2.6,display)
	assert(crowd.frame(rows[0],2.6).rect==[3] and not crowd.sounds(rows,2.6))
	unit.action = "die"
	rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),clip)
	crowd.animate(rows,3.0,display)
	assert(crowd.frame(rows[0],3.0).rect==[1])
	for step in range(1,6):
		crowd.animate(rows,3.0+step*0.125,display)
		assert(crowd.frame(rows[0],3.0).rect==[mini(4,step+1)])
	display[7] = 1
	crowd.animate(rows,4.0,display)
	assert(not crowd.sounds(rows,4.0))
	display[7] = 0
	crowd.animate(rows,5.0,display)
	assert(crowd.frame(rows[0],5.0).rect==[1])
	unit.action = "normalstand1"
	rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),{"image":1,"frames":[[1]],"sound":1})
	crowd.animate(rows,6.0,display)
	assert(crowd.sounds(rows,6.0).values()[0].first)
	crowd.animate(rows,7.0,display)
	assert(not crowd.sounds(rows,7.0).values()[0].first)
	crowd.animate(rows,7.1,display)
	assert(crowd.sounds(rows,7.1).values()[0].first)
	crowd.animate([],7.2,display)
	assert(not crowd.players)
	crowd.reset(false,{})
	assert(not crowd.clips)
	print("PASS monster playback after load, carried attack frame, repeat delay, pause, death and reset")

static func headers(root,Crowd,Headers):
	var crowd = Crowd.new()
	var panel = Headers.new()
	root.add_child(panel)
	var actor := [11,1,true]
	var unit := {"facing":0,"depth":0.0,"action":"attack2","point":Vector2(40,40),"period":0.35,"attack_count":2,"left":0.7}
	crowd.reset(true,{})
	crowd.replace({"units":[[11,1,"One",40,40,0,true]]})
	crowd.moving[11] = unit
	var state := {"display":[0,0,0,0,0,0,0,0],"focus":Vector2.ZERO,"zoom":1.0,"trial":{"actors":0},"elapsed":0.0}
	var area := Rect2(0,0,300,300)
	var origin := Vector2(0,300)
	var monsters := {11:{4:1,9:20,10:30,17:1}}
	var rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),{"image":1,"frames":[[0,0,40,200,0,0]]})
	for time in [0.0,0.01]:
		crowd.animate(rows,time,state.display)
		var track = crowd.players[actor]
		# With one frame, the first carried cursor already exhausts the
		# clip. The completion starts the second attack and never draws.
		assert(track.remaining==(1 if time==0 else 0) and track.ended==(time>0))
		assert(unit.left==0.7 and rows[0].slot==-1)
		panel.update_rows(state,rows,crowd.clips,monsters,{},{},{},1,100)
		assert(not panel.active)
	unit.action = "normalstand1"
	rows = crowd.visible(area,origin)
	crowd.complete(crowd.next(rows),{"image":2,"frames":[[0,0,40,60,0,0],[0,0,40,120,0,0]]})
	for time in [200,700]:
		crowd.animate(rows,time/1000.0,state.display)
		panel.update_rows(state,rows,crowd.clips,monsters,{},{},{},1,time)
		assert(not panel.rows and panel.active[actor].ready==800)
	# While the next clip is loading, the visible sprite and header must
	# still use the same frame from the old action.
	unit.action = "normalrun"
	rows = crowd.visible(area,origin)
	var job = crowd.next(rows)
	crowd.animate(rows,0.8,state.display)
	panel.update_rows(state,rows,crowd.clips,monsters,{},{},{},1,800)
	assert(panel.rows[0].height==100 and crowd.frame(rows[0],0.8).rect[3]==120)
	crowd.complete(job,{})
	assert(crowd.visible(area,origin)[0].key=="1/0/normalstand1")
	panel.free()
	print("PASS carried multi-hit callbacks, delayed header from first drawn sprite and pending pose")

static func check_groups(crowd):
	var display := [0,0,0,0,0,0,0,0]
	for group in [["monster",20,1000],["npc",20,100],["gather",10,100],["zone",5,100]]:
		var rows := []
		var hostile:bool = group[0]=="monster"
		for i in group[2]+1:
			var actor := [i,1,hostile]
			if group[0] in ["gather","zone"]:
				actor.append_array([group[0],i])
			rows.append({"actor":actor,"key":"1/0/attack1","portal":false,"hostile":hostile})
		var first = null
		for i in group[1]+1:
			crowd.animate([rows[i]],i,display)
			var track = crowd.players[rows[i].actor]
			if i==0:
				first = track
				first.cursor = 7
				first.image = 1
				first.disabled = true
				first.resume_stand = true
			else:
				assert(is_same(first,track)==(i==group[1]))
				assert(track.image==null and not track.disabled and not track.resume_stand and track.cursor==0)
			crowd.animate([],i,display)
		crowd.animate(rows,100,display)
		assert(crowd.players.size()==group[2] and not crowd.players.has(rows.back().actor))
		var replacement:Dictionary = rows.back().duplicate(true)
		replacement.erase("slot")
		replacement.erase("silent")
		crowd.animate([replacement],101,display)
		assert(crowd.players.size()==1 and crowd.players.has(replacement.actor))
		crowd.reset(false,{})
		assert(not crowd.players)
	print("PASS independent monster, NPC, gathering and region clocks, FIFO reuse and cleanup")
