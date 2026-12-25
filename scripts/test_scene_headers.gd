extends SceneTree

const Item = preload("res://src/ui/hud/item_headers.gd")
const Monster = preload("res://src/ui/monster_headers.gd")
const Role = preload("res://src/ui/role_headers.gd")

func _initialize():
	verify.call_deferred()

func verify():
	root.size = Vector2i(1280,720)
	var item := Item.new()
	var mob := Monster.new()
	var role := Role.new()
	for node in [item,mob,role]:
		root.add_child(node)
	# Draw the empty overlay once before the first drop sets the font size.
	await process_frame
	await process_frame
	var drops := [{"header":Vector2(200,140),"title":"Stone","color":Color.YELLOW}]
	assert(item.refresh(drops) and item.points==14)
	assert(not item.refresh(drops))
	drops[0].header += Vector2(0.4,0)
	assert(not item.refresh(drops))
	drops[0].color = Color.WHITE
	assert(item.refresh(drops) and item.rows[0].color==Color.WHITE)
	drops[0].title = ""
	assert(item.refresh(drops) and not item.rows)
	assert(not item.refresh([]))
	drops[0].title = "Tea"
	assert(item.refresh(drops) and item.rows[0].name=="Tea")
	var art := ImageTexture.create_from_image(Image.create(13,13,false,Image.FORMAT_RGBA8))
	var images := {"Background_TheLuc":art,"Scene_HPThumb":art,"Scene_MPThumb":art,
		"Background_Chat":art,"Icon_Doitruong":art,"PK 1":art}
	var state := {"trial":{"actors":0},"focus":Vector2(200,200),"zoom":1.0,"display":[0,0,0,0,0,0,0,1]}
	var entry := {"actor":[7,1,true],"pos":Vector2(200,300),"phase":0.0,"key":"idle","portal":false,"hostile":true,"title":"Monster"}
	var monsters := {7:{3:"Class",4:2,9:37,10:100,17:0}}
	mob.update_rows(state,[entry],{},monsters,{},{},images,1,0)
	assert(mob.update_rows(state,[entry],{},monsters,{},{},images,1,100))
	assert(mob.track==art and mob.hp==art and mob.rows[0].percent==37)
	var row := {"id":2,"leader":false,"mounted":false,"point":Vector2(400,330),"bubble":Vector2(400,280),
		"name":"Friend","color":Color.WHITE,"hp":75,"hp_color":Color.GREEN,"mp":35,"team":"Icon_Doitruong",
		"pk":"PK 1","title":"Title","guild":"Guild","personal":"Rank","mantle":{},"office":{}}
	role.update_rows([row],images,1,0)
	assert(role.update_rows([row],images,1,200))
	for i in 200:
		assert(not role.update_rows([row],images,1,201+i))
		assert(not mob.update_rows(state,[entry],{},monsters,{},{},images,1,201+i))
		assert(not item.refresh(drops))
	row.hp = 70
	assert(role.update_rows([row],images,1,500))
	assert(not role.update_rows([row],images,1,501))
	monsters[7][9] = 30
	assert(mob.update_rows(state,[entry],{},monsters,{},{},images,1,501))
	assert(mob.update_rows(state,[],{},monsters,{},{},images,1,501))
	assert(not mob.active and not mob.rows)
	role.show_chat(2,"Message ".repeat(15),600)
	role.update_rows([row],images,1,1099)
	assert(not role.bubbles[2].ready)
	assert(role.update_rows([row],images,1,1100))
	var bubble:Dictionary = role.bubbles[2]
	var frame := role.chat_layout(bubble,1.0)
	assert(frame.size.x==350 and frame.end.y==row.bubble.y and bubble.paragraph.get_line_count()>1)
	var paragraph = bubble.paragraph
	assert(role.chat_layout(bubble,1.0)==frame and is_same(paragraph,bubble.paragraph))
	await process_frame
	row.bubble += Vector2(20,0)
	role.update_rows([row],images,1,1199)
	assert(bubble.point.x==400)
	role.update_rows([row],images,1,1200)
	assert(bubble.point.x==420)
	role.show_chat(2,"Short",2000,0)
	role.update_rows([row],images,1,2500)
	assert(role.bubbles[2].alpha==0.5)
	role.update_rows([row],images,1,3000)
	assert(not role.bubbles)
	role.show_chat(2,"Old",3100)
	row.leader = true
	role.update_rows([row],images,1,3100)
	assert(not role.bubbles and not role.rows)
	role.show_chat(2,"Lead",3100)
	for i in 6:
		role.update_rows([row],images,1,4100+i*16)
		assert(role.bubbles[2].ready==(i==5))
	assert(not role.rows)
	await process_frame
	role.update_rows([],images,2,4300)
	assert(not role.bubbles and not role.active)
	assert(not role.update_rows([],images,2,4301))
	assert(mob.mouse_filter==Control.MOUSE_FILTER_IGNORE and role.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	check_limits(item,mob,role,row,state)
	for node in [item,mob,role]:
		node.free()
	print("PASS scene headers, same-tick removal, 200 idle updates, chat timing and reuse")
	quit()

func check_limits(item,mob,role,sample:Dictionary,state:Dictionary):
	var actors := []
	var people := []
	var monsters := {}
	var drops := []
	var map := {"focus":Vector2.ZERO,"allowed":true,"tasks":{},"sources":{},"rows":[]}
	for i in range(1,502):
		var row := sample.duplicate()
		row.merge({"id":i,"leader":false,"serial":i},true)
		people.append(row)
		var gate := i==1
		actors.append({"actor":[i,0,not gate],"pos":Vector2.ZERO,"portal":gate,"hostile":not gate,"title":str(i)})
		monsters[i] = {4:1,9:42,10:80,17:0}
		drops.append({"id":i,"header":Vector2.ZERO,"title":str(i),"color":Color.WHITE})
		var key := "m%d"%i
		map.tasks[key] = 0
		map.sources[key] = monsters[i]
		if i==501:
			map.rows.append({"key":key})
	item.refresh(drops)
	assert(item.rows.size()==500 and item.rows.back().name=="500")
	role.update_rows(people,{},3,0)
	people.reverse()
	role.update_rows(people,{},3,200)
	assert(role.rows.size()==500 and not role.active.has(501))
	var signs := preload("res://src/ui/stall_labels.gd").new()
	# Exercise full turnover with a single sign, including preallocation.
	signs.pool.capacity = 1
	root.add_child(signs)
	assert(signs.pool.size()==1)
	signs.update_rows(role.admitted,{501:"Hidden",500:"Tea"},"",1,3,0)
	assert(signs.active.keys()==[500])
	signs.update_rows(role.admitted,{500:"Tea"},"",1,3,100)
	signs.active[500].sign.pressed.emit()
	people[1].serial += 1000
	role.update_rows(people,{},3,201)
	signs.update_rows(role.admitted,{500:"Other"},"",1,3,201)
	assert(signs.take()==0 and not signs.active[500].sign.visible and signs.get_child_count()==1)
	signs.update_rows(role.admitted,{499:"Next"},"",1,3,202)
	assert(signs.active.keys()==[499] and signs.active[499].due==302)
	signs.free()
	people.pop_back()
	role.update_rows(people,{},3,300)
	assert(role.active.size()==499 and not role.active.has(501))
	people[0].serial += 1000
	role.update_rows(people,{},3,301)
	assert(role.active.size()==500 and role.active[501].start==301)
	mob.update_rows(state,actors,{},monsters,{},{},{},3,0)
	actors.reverse()
	mob.update_rows(state,actors,{},monsters,{},{},{},3,100)
	assert(mob.rows.size()==500 and mob.rows.back().name=="1" and not mob.active.has(actors[0].actor))
	monsters[500][9] = 0
	mob.update_rows(state,actors,{},monsters,{},{},{},3,110)
	assert(mob.active.size()==499)
	monsters[501] = monsters[501].duplicate()
	mob.update_rows(state,actors,{},monsters,{},{},{},3,120)
	assert(mob.active.size()==500 and mob.active[actors[0].actor].ready==220)
	var radar := preload("res://src/ui/radar.gd").new()
	root.add_child(radar)
	radar.refresh(map,{},{},{},3,0)
	radar.refresh(map,{},{},{},3,100)
	assert(radar.active.size()==500 and not radar.rows)
	map.tasks.erase("m1")
	radar.refresh(map,{},{},{},3,150)
	assert(radar.active.size()==499)
	radar.refresh(map,{},{},{},4,200)
	radar.refresh(map,{},{},{},4,300)
	assert(radar.rows.size()==1 and radar.active.size()==500)
	radar.free()
