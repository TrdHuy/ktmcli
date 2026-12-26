extends SceneTree

const Scroll = preload("res://src/ui/local_scroll.gd")
const START := Vector2(2881,2288)
const WORLD := Vector2(8300,6800)
const PREVIEW := Vector2(1800,1475)
const PHONE := Vector2(1920,1080)

func _initialize():
	call_deferred("run")

func motion():
	var scroll := Scroll.new()
	for view in [PHONE,Vector2(2230,1080),Vector2(1280,720),Vector2(2600,1080)]:
		scroll.layout(view)
		assert(scroll.frame.size.is_equal_approx(Vector2(938.5,687.576)*minf(view.x/2230.0,view.y/1080.0)))
		for center in [Vector2.ZERO,WORLD,WORLD/2,START]:
			scroll.center_on(PREVIEW,center,WORLD)
			var relative:Vector2 = center/WORLD
			relative.y = 1-relative.y
			assert((scroll.content.position+relative*scroll.content.size).distance_to(scroll.frame.position+relative*scroll.frame.size)<0.001)
		scroll.move_to(Vector2.ONE*1e5)
		assert(scroll.content.position.is_equal_approx(scroll.frame.position))
		scroll.move_to(-Vector2.ONE*1e5)
		assert(scroll.content.end.is_equal_approx(scroll.frame.end))
		scroll.center_on(Vector2(320,200),START,WORLD)
		assert(is_equal_approx(scroll.content.position.x,scroll.frame.position.x))
		assert(is_equal_approx(scroll.content.end.y,scroll.frame.end.y))
		assert(not scroll.begin(1,scroll.frame.get_center()))
	scroll.layout(Vector2(2230,1080))
	scroll.center_on(PREVIEW,WORLD/2,WORLD)
	var point := scroll.frame.get_center()
	assert(scroll.begin(1,point))
	assert(not scroll.begin(2,point))
	scroll.drag(1,point+Vector2(4,0),Vector2(2,2))
	assert(not scroll.dragging)
	scroll.drag(1,point+Vector2(5,0),Vector2(2,2))
	assert(scroll.dragging)
	scroll.advance(0.1)
	assert(not scroll.release(1,point,false))
	var start := scroll.content.position
	assert(scroll.advance(1.0))
	assert(is_equal_approx(scroll.content.position.x-start.x,50.0*0.135))
	assert(scroll.begin(1,point))
	assert(scroll.velocity.is_zero_approx())
	assert(not scroll.release(1,point,true))

func touch(point:Vector2,pressed:bool):
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	root.push_input(event,true)

func run():
	root.size = Vector2i(1920,1080)
	motion()
	var panel := preload("res://src/ui/local_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	var token := panel.present({"id":55,"world":WORLD,"hero":START,"name":"Field","points":{"npc":[[5,"Guide",3000,2290]]}})
	var texture := ImageTexture.create_from_image(Image.create(1800,1475,false,Image.FORMAT_RGBA8))
	panel.receive(token,texture)
	var icon := ImageTexture.create_from_image(Image.create(20,20,false,Image.FORMAT_RGBA8))
	panel.sync_quests([{1:5,2:1}],{"1001-1":icon})
	assert(panel.states=={5:1} and panel.quest_icons["1001-1"]==icon)
	await process_frame
	await process_frame
	panel.events.clear()
	assert(panel.clipper.clip_contents and panel.surface.size.is_equal_approx(PREVIEW*panel.scroll.factor))
	var guide := Vector2(3000,2290)
	var point := panel.project(guide)
	assert(point.distance_to(Vector2(615,659)/1.5)<1.0)
	touch(point,true)
	assert(panel.events.is_empty() and panel.scroll.pointer==0)
	var event := InputEventScreenDrag.new()
	event.position = point+Vector2(80,-60)
	event.relative = Vector2(80,-60)
	root.push_input(event,true)
	touch(event.position,false)
	assert(panel.events.is_empty())
	assert(panel.project(guide).distance_to(event.position)<0.001)
	assert(panel.unproject(event.position).distance_to(guide)<0.001)
	var on_sheet:Vector2 = panel.bounds.size*Vector2(guide.x/WORLD.x,1-guide.y/WORLD.y)
	assert((panel.surface.global_position+on_sheet).distance_to(event.position)<0.001)
	touch(event.position,true)
	touch(event.position,false)
	assert(panel.events.size()==1 and panel.events[0].position.distance_to(guide)<0.001)
	panel.events.clear()
	touch(Vector2(80,300),true)
	touch(Vector2(80,300),false)
	assert(panel.events.is_empty())
	var header := Vector2(1386,205)/1.5
	touch(header,true)
	touch(header,false)
	assert(panel.quick.section.npc.visible)
	touch(header,true)
	touch(header,false)
	assert(not panel.quick.section.npc.visible)
	panel.world_map.show()
	panel.change_tab()
	assert(panel.project(guide).distance_to(point)<0.001)
	# Mirror the Android fixture after a round trip through the world tab.
	var tap := Vector2(615,659)/1.5
	touch(tap,true)
	touch(tap,false)
	assert(panel.events.size()==1 and panel.events[0].op=="navigate_here")
	var destination:Vector2 = panel.events[0].position
	assert(absf(destination.x-3000)<=20 and absf(destination.y-2290)<=20)
	panel.events.clear()
	touch(point,true)
	panel.dismiss()
	assert(panel.scroll.pointer==-1 and panel.events.is_empty())
	panel.free()
	print("PASS local scroll, map clipping, inertia, touch projection and quick locations")
	quit()
