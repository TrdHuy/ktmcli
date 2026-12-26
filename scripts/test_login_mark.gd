extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.startup.hide()
	var art := ImageTexture.create_from_image(Image.create(331,278,false,Image.FORMAT_RGBA8))
	var logo = ui.form.form.login_logo
	assert(not logo.texture)
	logo.texture = art
	ui.show_session({"phase":"guest","role":0,"enabled":true})
	for area in [Vector2(1280,720),Vector2(1280,800),Vector2(2400,1080)]:
		ui.layout(area)
		await process_frame
		var ratio := minf(area.x/2230,area.y/1080)
		for layer in [ui.form.form.login,ui.access.links,ui.access.panel,ui.servers.plane]:
			assert(layer.scale.is_equal_approx(Vector2.ONE*ratio))
		assert(ui.servers.background.size==Vector2(1720,893))
		assert(ui.servers.background.get_global_rect().get_center().is_equal_approx(area/2))
		var bounds:Rect2 = logo.get_global_rect()
		assert(logo.is_visible_in_tree() and logo.mouse_filter==Control.MOUSE_FILTER_IGNORE)
		assert(bounds.size.is_equal_approx(Vector2(331,278)*ratio))
		assert(bounds.get_center().is_equal_approx(area/2-Vector2(0,312)*ratio))
		assert(not bounds.intersects(ui.form.form.user.get_global_rect()))
	ui.show_session({"phase":"disconnected","role":0,"enabled":true})
	assert(not logo.is_visible_in_tree())
	ui.show_session({"phase":"guest","role":0,"enabled":true})
	assert(logo.is_visible_in_tree() and logo.texture==art)
	ui.free()
	print("PASS login mark on verified art, no input overlap, hidden form and return")
	quit()
