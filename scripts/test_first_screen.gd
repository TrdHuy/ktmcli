extends SceneTree

const First = preload("res://src/ui/first_screen.gd")
const Art = preload("res://src/infra/content/first_screen.gd")
const Prompt = preload("res://src/ui/client_dialog.gd")
const Dialog = preload("res://src/flow/client_dialog.gd")

func fixture(path:String,with_logo:bool) -> Dictionary:
	var archive := ZIPPacker.new()
	assert(archive.open(path)==OK)
	for key in [Art.BACK,Art.LOGO]+Art.SLIDER if with_logo else [Art.BACK]:
		var image := Image.create(16,8,false,Image.FORMAT_RGB8)
		image.fill(Color.GOLD if key==Art.LOGO else Color.BLACK)
		assert(archive.start_file(key)==OK)
		assert(archive.write_file(image.save_png_to_buffer())==OK)
		assert(archive.close_file()==OK)
	assert(archive.close()==OK)
	return {"size":FileAccess.open(path,FileAccess.READ).get_length(),"sha256":FileAccess.get_sha256(path)}

func _initialize():
	verify.call_deferred()

func click_family(button:Button):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	var path := "user://first-test-"+str(Time.get_ticks_usec())+".zip"
	var screen := First.new()
	root.add_child(screen)
	screen.present(Art.read_pack(path,fixture(path,false)))
	assert(not screen.visible)
	var item := fixture(path,true)
	assert(Art.read_pack(path,{"size":item.size,"sha256":"0".repeat(64)}).is_empty())
	var images := Art.read_pack(path,item)
	assert(DirAccess.remove_absolute(path)==OK)
	screen.present(images)
	assert(screen.visible and screen.backdrop.modulate==Color("ffffe1"))
	screen.present({})
	assert(screen.visible and screen.logo.texture==images[Art.LOGO])
	for view in [Vector2(1920,1080),Vector2(2400,1080),Vector2(1280,720)]:
		screen.layout(view)
		assert(screen.backdrop.size==view)
		var ratio := minf(view.x/2230.0,view.y/1080.0)
		assert(screen.logo.size.is_equal_approx(Vector2(331,278)*ratio))
		assert(screen.logo.get_rect().get_center().is_equal_approx(view/2-Vector2(0,180)*ratio))
	assert(images.has_all(Art.SLIDER))
	var prompt := Prompt.new()
	root.add_child(prompt)
	prompt.layout(Vector2(1280,720))
	prompt.present(Dialog.update_resources())
	assert(screen.visible and prompt.visible and prompt.get_index()>screen.get_index())
	assert(prompt.events.is_empty())
	screen.dismiss()
	assert(not screen.visible and not screen.backdrop.texture and not screen.logo.texture)
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.first_screen.present({})
	ui.show_update_status({"phase":"checking","version":"","reason":""})
	ui.layout(Vector2(1280,720))
	await process_frame
	click_family(ui.family.launch)
	assert(ui.family.events.is_empty() and not ui.family.launch.is_visible_in_tree())
	ui.first_screen.present(images)
	ui.layout(Vector2(1280,720))
	var meter := {"files":3,"complete":0,"file":"","total":9216,"done":1024,"percent":11,"speed":512}
	var state := {"phase":"loading world","progress":meter,"version":"2","app":1,"reason":""}
	ui.show_update_status(state)
	var active = ui.startup
	assert(not ui.first_screen.visible and ui.first_screen.art.is_empty())
	assert(active.download_art.back==images[Art.BACK] and active.download_art.logo==images[Art.LOGO])
	assert(active.download_art.map_fill==images[Art.SLIDER[1]])
	var key := "role_intro_loading_title.png"
	assert(active.caption.texture==images[key])
	for offset in [Vector2(-588,129),Vector2(255.5,129),Vector2(-588,226)]:
		var rect:Rect2 = active.caption_rect(offset)
		assert(rect.position.is_equal_approx(active.size/2+offset*1280/2230))
		assert(rect.size.is_equal_approx(Vector2(353,36)*1280/2230))
	var previous := images.duplicate()
	previous.erase(key)
	active.prepare_download(previous)
	assert(not active.caption.texture and active.download_art.map_fill==images[Art.SLIDER[1]])
	active.prepare_download(images)
	var track := preload("res://src/ui/loading_bar.gd").download_track(Vector2(1280,720),192)
	assert(track.size.is_equal_approx(Vector2(1157,30)*1280/2230))
	assert(track.get_center().is_equal_approx(Vector2(640,360+192*1280.0/2230)))
	active.display(state.merged({"phase":"ready"},true))
	assert(not active.download_art and not active.downloading and not active.caption.texture)
	active.release()
	ui.show_session({"phase":"playing","role":1,"name":"An","enabled":true})
	await process_frame
	assert(ui.family.launch.is_visible_in_tree())
	click_family(ui.family.launch)
	assert(ui.family.events==[{"op":"family","action":"open"}])
	ui.free()
	screen.free()
	prompt.free()
	print("PASS first screen verified local intro, logo layout, prompt and cache miss")
	quit()
