extends SceneTree

const Model = preload("res://src/flow/client_dialog.gd")

func _initialize():
	start.call_deferred()

func start():
	await verify()
	quit()

func verify():
	var box = preload("res://src/ui/client_dialog.gd").new()
	root.add_child(box)
	preload("res://tests/client_dialog.gd").check(box,Model)
	var path := OS.get_environment("WELCOME_PACK")
	var images := {}
	if path:
		images = preload("res://src/infra/content/asset_loader.gd").new().welcome_art(path)
	else:
		for role in ["frame","ok"]:
			images[role] = ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	assert(images.get("frame") and images.get("ok") and not box.visible)
	var dialog = Model.welcome("Dòng thử\n".repeat(60),"<color=red>Xin chào</color>")
	box.present(dialog,images)
	var page = box.welcome
	await process_frame
	await process_frame
	assert(page.is_visible_in_tree() and not box.panel.visible)
	assert(page.heading.get_parsed_text()=="Xin chào" and page.body.get_content_height()>page.body.size.y)
	for view in [Vector2(1280,720),Vector2(1560,720)]:
		box.layout(view)
		assert(Rect2(Vector2.ZERO,view).encloses(page.get_global_rect()))
		assert(page.get_global_rect().encloses(page.accept.get_global_rect()))
	page.accept.pressed.emit()
	assert(not box.visible and not page.texture and box.events.is_empty())
	box.present(Model.welcome(),images)
	box.present(Model.message("Retry","Notice",{"op":"retry"}))
	assert(not page.visible and box.panel.visible and box.content.text=="Retry")
	box.accept.pressed.emit()
	assert(box.events==[{"op":"retry"}])
	box.free()
	print("PASS explicit welcome, scroll, OK, release and replacement")
