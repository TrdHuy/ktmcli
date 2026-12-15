extends RefCounted

static func run(root,model,panel):
	root.add_child(panel)
	var state := {"title":"Self","focus":Vector2(410,350),"zoom":1.5,
		"trial":{"actors":0},"display":[0,0,0,0,0,0,0],"vitals":{"values":[1,2],"limits":[3,3]},
		"players":[{"id":12,"pos":Vector2(450,390)},{"id":20,"pos":Vector2(100,100)}]}
	var peer := {1:12,2:"Friend",10:3,11:2,16:45,17:90,34:8,35:11,54:true,57:"Title",58:"Guild",64:32}
	var bot := {1:20,2:"Bot",11:3,16:3,17:10,34:5,35:20}
	var session := {"phase":"playing","local_id":11,"role_extra":{34:8,35:11,57:"A",62:2},
		"nearby":{12:peer},"bot_headers":{20:bot},"members":{},"relation":{},"duel_id":-1,"hostile":{},
		"pk_value":12,"wealth":200000,"chosen":-1,"riding":false}
	var titles := {"32":{"Text":"Role Title"}}
	var offices := [{"ID":2,"SpriteNames":["rank1","rank2"],"AnimationSpeed":1.0,"Scale":2}]
	var mantles := [{"RoleValue":21},{"RoleValue":20,"SpriteNames":["cape"],"AnimationSpeed":1.0,"Scale":1},{"RoleValue":5}]
	var textures := {}
	for key in ["rank1","rank2","cape","Icon_Doitruong","PK 4"]:
		textures[key] = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	var entries:Array = model.project(state,session,titles,true,offices,mantles)
	assert(entries.size()==3)
	assert(entries[0].hp==33 and entries[0].mp==66 and entries[0].team=="Icon_Doitruong")
	assert(entries[0].pk=="PK 4" and entries[0].point==Vector2(410,245))
	assert(entries[0].office.ID==2 and entries[0].mantle.RoleValue==20)
	assert(entries[1].hp==50 and entries[1].mp==-1 and entries[1].team=="Icon_Doivien")
	assert(entries[1].color==model.DANGER and entries[1].hp_color==model.DANGER)
	assert(entries[1].point==Vector2(470,275) and entries[1].guild=="Guild" and entries[1].personal=="Role Title")
	assert(entries[2].team=="" and entries[2].pk=="")
	panel.update_rows(entries,textures,1,0)
	assert(panel.rows.is_empty())
	panel.update_rows(entries,textures,1,199)
	assert(panel.rows.is_empty())
	panel.update_rows(entries,textures,1,200)
	assert(panel.rows.size()==2 and panel.rows[0].id==12)
	for i in 60:
		panel.update_rows(entries,textures,1,216+i*16)
	assert(panel.rows.size()==3 and panel.rows[0].office_image==textures.rank1)
	panel.update_rows(entries,textures,1,1660)
	assert(panel.rows[0].office_image==textures.rank2)
	panel.show_chat(12,"First",1660)
	panel.update_rows(entries,textures,1,11660)
	assert(panel.bubbles[12].alpha==1.0)
	# After a ten-second stall, a two-frame loop advances once, not ten cycles.
	assert(panel.rows[0].office_image==textures.rank1)
	assert(panel.rows[0].mantle_image==textures.cape)
	panel.update_rows(entries,textures,1,12159)
	assert(panel.rows[0].office_image==textures.rank1)
	panel.update_rows(entries,textures,1,12160)
	assert(panel.bubbles[12].alpha==0.5)
	assert(panel.rows[0].office_image==textures.rank2)
	entries[0].office = {}
	panel.update_rows(entries,textures,1,12161)
	assert(panel.rows[0].office_image==null and panel.rows[0].mantle_image==textures.cape)
	entries[0].office = offices[0]
	panel.update_rows(entries,textures,1,12162)
	assert(panel.rows[0].office_image==textures.rank1)
	entries[0].office = {"SpriteNames":["rank2","rank1"],"AnimationSpeed":0.4,"Scale":1}
	panel.update_rows(entries,textures,1,12163)
	assert(panel.rows[0].office_image==textures.rank2)
	entries[0].office = {"SpriteNames":[],"AnimationSpeed":0.0,"Scale":1}
	panel.update_rows(entries,textures,1,12164)
	assert(panel.rows[0].office_image==null)
	entries[0].office = offices[0]
	print("PASS title sprites, slow frames, fresh waits, empty, replacement and independent mantle")
	panel.show_chat(12,"Next",12160)
	panel.update_rows(entries,textures,1,12660)
	assert(panel.bubbles[12].text=="Next" and panel.bubbles[12].alpha==1.0)
	panel.update_rows(entries,textures,1,23160)
	assert(panel.bubbles.is_empty())
	state.players[0].prefs = state.display.duplicate()
	state.display[3] = 1
	state.display[4] = 1
	entries = model.project(state,session,titles,true)
	assert(entries[1].hp==50 and not entries[1].name.is_empty())
	assert(entries[2].name.is_empty())
	state.players[0].erase("prefs")
	session.riding = true
	session.duel_id = 12
	entries = model.project(state,session,titles,true)
	assert(entries[0].name=="Self" and entries[0].hp==33 and entries[0].point==Vector2(410,215))
	assert(entries[1].name=="" and entries[1].title=="" and entries[1].guild=="" and entries[1].hp==-1)
	assert(entries[1].color==model.ENEMY and entries[1].personal=="Role Title")
	peer[16] = 18
	panel.update_rows(model.project(state,session,titles,true),textures,1,23300)
	assert(panel.rows[1].hp==-1)
	peer[17] = 0
	state.display[4] = 0
	state.vitals.limits = [0,0]
	panel.update_rows(model.project(state,session,titles,true),textures,1,23301)
	assert(panel.rows[0].hp==33 and panel.rows[0].mp==66)
	assert(panel.rows[1].hp==20 and panel.rows[1].mp==-1)
	panel.show_chat(12,"Leaving",23400)
	state.players = []
	panel.update_rows(model.project(state,session,titles,true),textures,1,23401)
	assert(not panel.active.has(12) and panel.bubbles.is_empty())
	session.phase = "roster"
	panel.update_rows(model.project(state,session,titles,true),textures,2,23402)
	assert(panel.active.is_empty() and panel.rows.is_empty())
	panel.free()
	print("PASS role headers, team, PK, bars, riding, relationships, title animation and bubble lifetime")
