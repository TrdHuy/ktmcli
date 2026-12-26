extends SceneTree

const Art = preload("res://src/infra/content/first_screen.gd")
const Model = preload("res://src/flow/client_dialog.gd")
const Prompt = preload("res://src/ui/client_dialog.gd")

func _initialize():
	call_deferred("verify")

class IntroStore extends "res://src/infra/content/cache_store.gd":
	var archive := ""
	var prior := {}
	var reads := 0

	func previous():
		return prior

	func path(_item:Dictionary) -> String:
		reads += 1
		return archive

func fixture(path:String,tint:=Color.GOLD) -> Dictionary:
	var archive := ZIPPacker.new()
	assert(archive.open(path)==OK)
	for key in [Art.BACK,Art.LOGO,Art.DIALOG]:
		var image := Image.create(700,457,false,Image.FORMAT_RGBA8)
		image.fill(tint)
		assert(archive.start_file(key)==OK)
		assert(archive.write_file(image.save_png_to_buffer())==OK)
		assert(archive.close_file()==OK)
	assert(archive.close()==OK)
	return {"size":FileAccess.open(path,FileAccess.READ).get_length(),"sha256":FileAccess.get_sha256(path)}

func tap(point:Vector2):
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)

func check_activation(path:String,item:Dictionary):
	var store := IntroStore.new()
	store.archive = path
	var packs := {}
	for name in ["intro","world","actors"]:
		packs[name] = item.merged({"group":"required","url":name+".zip"})
	store.prior = {"schema":1,"version":"v1","min_app":1,"max_app":1,"packs":packs}
	var infra := preload("res://src/infra/services.gd").new()
	infra.library.packs.store = store
	root.add_child(infra)
	var previous := infra.library.first_screen(1)
	infra.library.packs.active = store.prior.duplicate(true)
	infra.library.packs.active.packs.intro.sha256 = item.sha256.to_upper()
	var same := infra.library.login_art()
	assert(store.reads==1 and same[Art.DIALOG]==previous[Art.DIALOG] and same[Art.LOGO]==previous[Art.LOGO])
	assert(not same.has(Art.BACK))
	previous = infra.library.first_screen(1)
	var next := fixture(path,Color.PURPLE)
	infra.library.packs.active = {"packs":{"intro":next}}
	var changed := infra.library.login_art()
	assert(store.reads==3 and changed[Art.DIALOG]!=previous[Art.DIALOG] and changed[Art.LOGO]!=previous[Art.LOGO])
	assert(changed[Art.LOGO].get_image().get_pixel(0,0).to_html()==Color.PURPLE.to_html())
	infra.library.packs.active = store.prior
	assert(not infra.library.login_art())
	infra.library.packs.active = {"packs":{}}
	assert(not infra.library.login_art())
	infra.free()
	print("PASS intro controls reused on matching pack, switched on activation and cleared on invalid pack")

func verify():
	root.size = Vector2i(1280,720)
	var path := "user://dialog-%d.zip"%Time.get_ticks_usec()
	var item := fixture(path)
	var images := Art.read_pack(path,item)
	var controls := Art.read_pack(path,item,true)
	assert(controls.has_all([Art.DIALOG,Art.LOGO]) and not controls.has(Art.BACK))
	assert(Art.read_pack(path,{"size":item.size,"sha256":"0".repeat(64)},true).is_empty())
	check_activation(path,item)
	assert(DirAccess.remove_absolute(path)==OK)
	var prompt := Prompt.new()
	root.add_child(prompt)
	var frame = prompt.frame
	prompt.layout(Vector2(1280,720))
	var update := Model.update_resources()
	var point := Vector2(790,665)/1.5
	prompt.present(update)
	assert(prompt.accept.get_global_rect().has_point(point))
	tap(point)
	assert(prompt.events.pop_front()==update.ok and not prompt.visible)
	frame.decorate(images[Art.DIALOG])
	prompt.present(update)
	assert(frame.is_visible_in_tree() and not prompt.panel.visible)
	assert(frame.accept.get_global_rect().has_point(point))
	assert(not frame.cancel.get_global_rect().has_point(point))
	tap(point)
	assert(prompt.events.pop_front()==update.ok and not prompt.visible)
	prompt.present(update)
	tap(frame.cancel.get_global_rect().get_center())
	assert(prompt.events.pop_front()==update.cancel and not prompt.visible)
	prompt.present(Model.waiting("login"))
	assert(not frame.accept.visible and not frame.cancel.visible)
	tap(point)
	assert(prompt.visible and not prompt.events)
	prompt.layout(Vector2(2400,1080))
	prompt.present(Model.message("Test","Title",{}))
	assert(frame.title.text=="Title" and frame.body.text=="Test")
	assert(frame.accept.visible and not frame.cancel.visible)
	assert(frame.accept.get_global_rect().get_center().is_equal_approx(Vector2(1205.5831,675)))
	frame.accept.pressed.emit()
	assert(not prompt.visible and not prompt.events)
	prompt.present(Model.message("Cancel","Title",null,{}))
	assert(not frame.accept.visible and frame.cancel.visible)
	prompt.dismiss()
	assert(not frame.visible and frame.body.text.is_empty())
	var used:Texture2D = frame.texture
	frame.decorate(images[Art.DIALOG])
	assert(frame.texture==used)
	frame.decorate(null)
	assert(not frame.texture and not frame.accept.texture_normal and not frame.cancel.texture_normal)
	prompt.present(update)
	assert(prompt.panel.visible and not frame.visible)
	prompt.free()
	print("PASS dialog frame from verified intro, cold and warm taps, waiting and one-button states")
	quit()
