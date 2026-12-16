extends RefCounted

static func run(root,panel):
	root.add_child(panel)
	var state := {"trial":{"actors":0},"focus":Vector2(200,200),"zoom":1.5,"display":[0,0,0,0,0,0,0,0],"elapsed":0.1}
	var entries := []
	var clips := {"a":{"frames":[[0,0,60,120,0,0]]}}
	var monsters := {}
	var npc := {20:{4:"Guide"}}
	var elements := {2:{"icons":["small","medium","large"]}}
	var textures := {"small":ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))}
	for kind in 11:
		monsters[1+kind] = {3:"Class",4:2,9:2,10:3,17:kind}
	for id in monsters.keys()+[20,21,22,23]:
		entries.append({"actor":[id,10,id<20],"pos":Vector2(300,300),"phase":0.0,"key":"a",
			"portal":id==22,"hostile":id<20,"title":"Unit %d"%id})
	var zones := {23:{}}
	monsters[11].erase(10)
	for t in [0,99,100,500,599,600]:
		panel.update_rows(state,entries,clips,monsters,npc,elements,textures,1,t,zones)
		assert(panel.rows.size()==(0 if t<100 else (1 if t<600 else 15)))
		if t==0:
			monsters[2][10] = 0
		if t==100:
			assert(panel.rows[0].color==panel.PORTAL and panel.rows[0].height==50)
	for i in 10:
		var row:Dictionary = panel.rows[i]
		assert(row.bar and row.percent==66 and row.height==100)
		assert(row.boss==(i in [1,2,3,4,7]))
		assert(row.color==(panel.ELITE if row.boss else Color.WHITE))
		assert(row.icon==textures.small and row.title=="Class")
		assert(row.point==Vector2(350,200))
	assert(not panel.rows[10].bar and panel.rows[10].color==panel.NPC and panel.rows[10].icon==null)
	assert(panel.rows[11].title=="Guide" and panel.rows[11].height==90 and panel.rows[11].color==panel.NPC)
	assert(panel.rows[12].color==panel.GATHER and panel.rows[14].color==panel.ZONE)
	monsters[1][9] = 1
	state.display[4] = 1
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,1,601,zones)
	assert(panel.rows[0].bar and panel.rows[0].percent==33 and panel.rows[1].percent==66)
	state.display[3] = 1
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,1,602,zones)
	assert(panel.rows.size()==11 and panel.rows[0].name=="" and panel.rows[0].title=="" and panel.rows[0].icon==null)
	assert(panel.rows[10].name=="Unit 22")
	state.display[7] = 1
	state.display[3] = 0
	monsters[1][9] = 0
	panel.update_rows(state,entries,{},monsters,npc,elements,textures,1,603,zones)
	panel.update_rows(state,entries,{},monsters,npc,elements,textures,1,703,zones)
	assert(panel.rows.size()==14 and panel.rows[10].height==100)
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,2,704,zones)
	assert(panel.rows.is_empty())
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,2,804,zones)
	assert(panel.rows[0].percent==0)
	monsters[2][10] = 8
	monsters[2][3] = "Other"
	entries[1].title = "Updated"
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,2,805,zones)
	assert(panel.rows[0].percent==25 and panel.rows[0].title=="Other" and panel.rows[0].name=="Updated")
	monsters[2] = monsters[2].duplicate()
	monsters[2][10] = 0
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,2,806,zones)
	assert(panel.rows.size()==13)
	panel.update_rows(state,entries,clips,monsters,npc,elements,textures,2,906,zones)
	assert(panel.rows.size()==14 and panel.rows[0].percent==0)
	panel.update_rows(state,[],clips,monsters,npc,elements,textures,2,907,zones)
	assert(panel.active.is_empty())
	panel.free()
	print("PASS monster headers, normal and boss HP, NPC, portal, name settings, zoom and map reset")
