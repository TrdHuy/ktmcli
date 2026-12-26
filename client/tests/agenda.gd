extends RefCounted

static func run(root, menu, world, calendar):
	var game = world.new()
	var view = menu.new()
	root.add_child(game)
	root.add_child(view)
	view.show()
	view.layout(Vector2(1280,720))
	game.items = {"37":{"Name":"Food","IconBundleDir":"bag","Icon":"fruit","Series":-1},
		"42":{"Name":"Hat","IsEquip":true,"Series":3,"ListReqProp":[{"ReqPropType":5,"ReqPropValue":55}]}}
	game.icons = {"bag/fruit":[0,0,0,16,16]}
	var textures := {"items0":ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))}
	var entry := {"ID":1,"ActivityName":"First","DayOfWeek":[2],"Time":[{"Hour":10,"Minute":15}],
		"ItemReward":[37,999,42,37],"State":0,"MsgTips":"","MapCode":12,"NPCID":7,"LevelJoin":50}
	var base := (10*60+15)*60000
	for offset in [-1,0,1,4,5,9,10,11]:
		var timing = calendar.listing(entry,base+offset*60000)
		assert(timing.state==(1 if offset in [5,9] else 2 if offset==11 else 0))
		assert(timing.next==("10:15" if offset<=0 else ""))
	var sample := entry.duplicate(true)
	sample.Time.append_array([{"Hour":9,"Minute":30},{"Hour":13,"Minute":15}])
	assert(calendar.listing(sample,0).next=="09:30, 10:15")
	assert(calendar.listing(sample,base+1).next=="13:15")
	game.journal = {"schedule":{"1":entry}}
	for i in range(1,4):
		var extra := entry.duplicate(true)
		extra.ID = i+1
		extra.State = i
		extra.DayOfWeek = [2,8]
		extra.ItemReward = [37]
		game.journal.schedule[str(i+1)] = extra
	game.journal = JSON.parse_string(JSON.stringify(game.journal))
	game.role_level = 20
	game.alive = true
	game.online = true
	var data:Dictionary = game.agenda(0,base+60000,{"level":20})
	view.show_day(data,textures)
	assert(data.day==2 and view.rows.size()==4)
	var first = view.rows[0]
	assert(first.button.visible and not first.state.visible and first.items.size()==3)
	assert(first.level.has_theme_color_override("font_color"))
	assert(first.items[0].icon is AtlasTexture and first.items[0].entry.unbound)
	assert(first.items[1].entry.blocked and first.items[1].entry.strong==100)
	first.items[1].pressed.emit()
	var intent = view.events.pop_front()
	assert(intent.op=="inspect_item" and intent.row[2]==42 and intent.row[9]==1 and intent.row[12]==100 and intent.row[13]==3)
	for i in range(1,4):
		var row = view.rows[i]
		assert(not row.button.visible and row.state.visible and row.state.text==["","Đang mở","Đã kết thúc","Chưa mở"][i])
		row.button.pressed.emit()
	assert(view.events.is_empty())
	first.button.pressed.emit()
	var order = view.events.pop_front()
	assert(view.panel.visible and order.destination==12 and order.npc==7)
	assert(game.activity_warning(order.activity)=="")
	game.conditions.active[6] = true
	assert("khống chế" in game.activity_warning(order.activity))
	game.conditions.active.clear()
	game.map_id = 12
	game.markers = {"npc":[[7,0,game.hero.x,game.hero.y]]}
	game.navigate_contact(order.destination,order.npc)
	assert(game.seeking==7 and game.objective.id==7)
	assert(game.arrival().warning=="Không tìm thấy NPC tương ứng!")
	game.stage.sprites.crowd.units = [[501,7,"A",game.hero.x+20,game.hero.y,0,false],[502,7,"B",game.hero.x,game.hero.y,0,false]]
	game.navigate_contact(order.destination,order.npc)
	assert(game.arrival()=={"npc":502} and game.arrival().is_empty())
	view.days.get_child(6).pressed.emit()
	assert(view.events.pop_front()=={"op":"agenda","day":8})
	game.role_level = 60
	view.show_day(game.agenda(8,0),textures)
	assert(view.rows[0].line==first.line and view.rows[0].data.id==2)
	assert(not first.level.has_theme_color_override("font_color") and first.items[1].entry.is_empty())
	assert(not view.rows[3].line.visible and not view.rows[3].data)
	first.items[1].pressed.emit()
	assert(view.events.is_empty())
	view.panel.hide()
	assert(not first.items[0].entry)
	view.free()
	game.free()
	print("PASS activity state boundaries, pooled rows, preview, join guards and NPC handoff")
