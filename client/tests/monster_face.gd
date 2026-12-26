extends RefCounted

static func tap(picker,game,point:Vector2) -> bool:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = true
	if not picker.press(game,event):
		return false
	event.pressed = false
	return picker.release(game,event)

static func run(root,game,picker,panel):
	root.add_child(game)
	root.add_child(panel)
	game.online = true
	game.alive = true
	game.display[7] = 0
	game.state = {"elapsed":0.0}
	game.bar = [123]
	game.position = Vector2(20,10)
	game.relations.target = 7
	var crowd = game.stage.sprites.crowd
	crowd.reset(true,{})
	var monsters := {12:{1:12,2:"A",4:2,5:99,9:250,10:1000,17:1},
		13:{1:13,2:"B",4:1,5:60,9:110,10:200,17:1},
		14:{1:14,2:"C",4:1,5:1,9:1,10:1,17:10}}
	crowd.clips["idle"] = {"frames":[[0,0,100,130,-50,-110]],"image":null}
	for id in monsters:
		game.stage.sprites.onscreen.append({"actor":[id,21,true],"pos":Vector2(420,310+id),"phase":0.0,"hostile":true,"key":"idle"})
	picker.tick(game,monsters,0.0)
	var drag := InputEventScreenTouch.new()
	drag.position = Vector2(440,290)
	drag.pressed = true
	assert(picker.press(game,drag) and game.casting.selected==-1)
	drag.position = Vector2(370,290)
	drag.pressed = false
	assert(not picker.release(game,drag) and game.casting.selected==-1)
	assert(not tap(picker,game,Vector2(370,290)))
	assert(tap(picker,game,Vector2(440,290)))
	assert(game.casting.selected==13 and not game.relations.target)
	assert(game.casting.pending<0)
	picker.tick(game,monsters,0.49)
	assert(game.casting.pending<0)
	picker.tick(game,monsters,0.02)
	assert(game.casting.pending==123)
	game.casting.pending = -1
	picker.stop()
	picker.tick(game,monsters,0.6)
	assert(game.casting.pending<0)
	var elements := {1:{"name":"Kim","icons":["small","medium","large"]},2:{"name":"Mộc","icons":["s","m","l"]}}
	var textures := {"large":ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))}
	panel.display(13,monsters,elements,textures,10,true,true)
	assert(panel.visible and panel.role==13 and panel.level.text=="60" and panel.title.text=="B")
	assert(panel.icon.texture==textures.large and not panel.element.visible)
	assert(is_equal_approx(panel.bar.value,0.55) and panel.health.text=="110/200")
	monsters[13][9] = 0
	panel.display(13,monsters,elements,textures,14,true,true)
	assert(panel.bar.value==0 and panel.health.text=="0/200")
	assert(tap(picker,game,Vector2(440,290)) and game.casting.selected==12 and game.sprite_index.marked==12)
	panel.display(12,monsters,elements,textures,40,true,true)
	assert(panel.icon.texture==null and panel.element.visible and panel.element.text=="Mộc")
	assert(panel.title.text=="A" and panel.health.text=="250/1000")
	monsters[12][10] = 0
	panel.display(12,monsters,elements,textures,45,true,true)
	assert(panel.bar.value==0 and panel.health.text=="250/0")
	monsters.erase(12)
	panel.display(12,monsters,elements,textures,239,true,true)
	assert(panel.visible)
	panel.display(12,monsters,elements,textures,240,true,true)
	assert(not panel.visible and panel.role==-1)
	picker.tick(game,monsters,0.6)
	assert(game.casting.pending<0 and picker.attacking<0)
	assert(not tap(picker,game,Vector2(440,290)))
	monsters[13][9] = 50
	assert(tap(picker,game,Vector2(440,290)))
	assert(not tap(picker,game,Vector2(10,game.get_viewport_rect().size.y-10)) and picker.attacking==13)
	game.relations.target = 7
	picker.tick(game,monsters,0.6)
	assert(game.casting.pending<0 and picker.attacking<0)
	panel.display(13,monsters,elements,textures,241,false,true)
	assert(not panel.visible)
	game.display[7] = 1
	# The click belongs to Model, even with a hidden Body or no sprite frame.
	crowd.clips.clear()
	assert(picker.hit(game,Vector2(370,198))==13)
	assert(picker.hit(game,Vector2(469,347))==13)
	assert(picker.hit(game,Vector2(369,198))==-1)
	assert(picker.hit(game,Vector2(470,347))==-1)
	assert(picker.hit(game,Vector2(469,348))==-1)
	assert(tap(picker,game,Vector2(440,290)))
	drag.position = Vector2(440,290)
	drag.pressed = true
	assert(picker.press(game,drag))
	monsters[13] = monsters[13].duplicate()
	drag.pressed = false
	assert(not picker.release(game,drag))
	game.display[7] = 0
	crowd.reset(true,{})
	assert(not tap(picker,game,Vector2(440,290)))
	panel.layout(Vector2(1280,720))
	assert(panel.bar.fill_mode==ProgressBar.FILL_END_TO_BEGIN)
	panel.display(99,{99:monsters[13]},elements,textures,500,true,true)
	assert(not panel.visible and panel.role==-1)
	var next := {1:99,2:"New",4:1,5:61,9:-1,10:-1}
	panel.display(99,{99:next},elements,textures,510,true,true)
	assert(panel.role==99 and panel.title.text=="New" and panel.level.text=="61")
	assert(panel.health.text=="-1/-1" and panel.bar.value==0 and panel.icon.texture==textures.large)
	next[4] = 0
	next[2] = "Other"
	panel.display(99,{99:next},elements,textures,540,true,true)
	assert(panel.title.text=="Other" and not panel.icon.texture)
	panel.display(99,{99:monsters[13]},elements,textures,710,true,true)
	assert(not panel.visible and panel.title.text.is_empty() and panel.health.text.is_empty())
	game.free()
	panel.free()
	print("PASS monster picking, target frame, element, HP updates, cast timing, removal and replacement")
