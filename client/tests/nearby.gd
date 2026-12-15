extends RefCounted

static func run(root,menu,relations):
	var model = relations.new()
	var view = menu.new()
	root.add_child(view)
	view.show()
	view.layout(Vector2(2230,1080))
	var data := {"nearby":{},"members":{},"relation":{10:3},"duel_id":-1,"hostile":{}}
	var actors := {}
	for i in range(1,13):
		data.nearby[i] = {1:i,2:"Guest %d"%i,4:7,5:i+15,10:3 if i==1 else 0,13:i,14:0,24:i}
		actors[i] = {"point":Vector2(20-i,0)}
	var schools := {"7":{"Name":"Water","Elemental":3}}
	var faces := {"1":{"SpriteName":"A"},"2":{"SpriteName":"B"}}
	var textures := {"A":GradientTexture1D.new(),"B":GradientTexture1D.new()}
	view.launch.pressed.emit()
	assert(view.panel.visible and view.panel.position.distance_to(Vector2(0,243.5))<0.05)
	data.nearby[1][13] = 2
	var result = model.refresh(data,Vector2.ZERO,actors,true,schools,true)
	assert(result.near.size()==10 and result.enemies.size()==4)
	assert(result.enemies[0].id==1 and result.enemies[1].id==2)
	view.display(result,faces,textures)
	assert(view.cells[0].title.get_theme_color("font_color")==Color("ff52df"))
	assert(view.cells[1].title.get_theme_color("font_color")==Color("ff5200"))
	assert(view.cells[1].school.get_theme_color("font_color")==Color("8abdff"))
	assert(view.cells[1].level.text=="17")
	view.cells[1].row.pressed.emit()
	assert(view.panel.visible and view.events.pop_front()=={"op":"select_peer","role":2,"enemy":false})
	var first = view.enemies.get_child(0)
	assert(first.icon==textures.A)
	first.pressed.emit()
	assert(view.events.pop_front().role==1)
	# A moves to the second slot between finger down and release.
	first.button_down.emit()
	data.nearby[1][13] = 2.5
	var swapped = model.refresh(data,Vector2.ZERO,actors,true,schools,true,false,true)
	assert(swapped.enemies[0].id==2 and swapped.enemies[1].id==1)
	view.display(swapped,faces,textures)
	first.pressed.emit()
	assert(view.events==[{"op":"select_peer","role":1,"enemy":true}])
	view.events.clear()
	view.display(result,faces,textures)
	first.button_down.emit()
	data.nearby[1][13] = 1450
	var enemy_only = model.refresh(data,Vector2.ZERO,actors,true,schools,true,false,true)
	assert(not enemy_only.has("near"))
	view.display(enemy_only,faces,textures)
	assert(first.icon==textures.B and first.get_child(0).text=="Guest 2")
	# A scan between press and release must never select a different role.
	first.pressed.emit()
	assert(view.events.is_empty())
	first.button_down.emit()
	first.pressed.emit()
	assert(view.events.pop_front()=={"op":"select_peer","role":2,"enemy":true})
	view.portrait(2,faces["1"],textures)
	assert(first.icon==textures.A)
	data.nearby.erase(2)
	data.nearby[3][13] = 1500
	data.nearby[3][5] = 67
	data.nearby[4][13] = 1501
	data.nearby[4][5] = 68
	var fill = model.refresh(data,Vector2.ZERO,actors,true,schools,false)
	assert(fill.near[1].id==4 and fill.near[2].id==3 and fill.near[3].id==11)
	assert(fill.near[2].level==18 and fill.near[1].level==68)
	view.display(fill,faces,textures)
	assert(not first.visible and first.icon==null)
	first.pressed.emit()
	assert(view.events.is_empty())
	view.cells[1].row.pressed.emit()
	assert(view.events.pop_front().role==4)
	view.launch.pressed.emit()
	assert(not view.panel.visible)
	view.free()
	print("PASS nearby ten persistent slots, threshold, role order, colors, four enemy portraits and swapped targets")
