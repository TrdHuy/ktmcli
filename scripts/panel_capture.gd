extends SceneTree
# Vẽ một bảng dựng từ prefab ra ảnh PNG. scripts/panel_compare.py gọi file này, cần màn hình (không dùng --headless).
# Tham số: <gói zip> <việc.json>, trong đó việc.json là
#   {"panel":…, "shots":[{"size":[w,h],"font":bool,"file":…}], "write":{đường dẫn:chữ}, "hide":[mẫu], "rects":<file ra>}

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	var zip := ZIPReader.new()
	assert(zip.open(args[0])==OK)
	var job:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var panels := preload("res://src/infra/content/panel_layouts.gd").read(zip)
	assert(panels.has(job.panel),"PANEL missing "+str(job.panel))
	var rects := {}
	for shot in job.shots:
		var panel:Dictionary = panels[job.panel].duplicate()
		if not shot.font:
			panel.font = null
		var port := SubViewport.new()
		port.size = Vector2i(shot.size[0],shot.size[1])
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(port)
		var back := ColorRect.new()
		back.color = Color("5a5048")
		back.size = port.size
		port.add_child(back)
		var view := preload("res://src/ui/prefab_view.gd").new()
		assert(view.build(panel))
		port.add_child(view)
		view.layout(Vector2(port.size))
		for path in job.write:
			assert(view.at(path),"PANEL node "+path)
			view.write(path,job.write[path])
		for path in view.nodes:
			if job.hide.any(func(mask): return path.match(mask)):
				view.at(path).hide()
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		assert(port.get_texture().get_image().save_png(shot.file)==OK)
		var found := {}
		for path in view.nodes:
			var node:Control = view.at(path)
			if path and node.is_visible_in_tree():
				var box := node.get_global_rect()
				found[path] = [box.position.x,box.position.y,box.size.x,box.size.y]
		rects[shot.file] = found
		port.queue_free()
	var out := FileAccess.open(job.rects,FileAccess.WRITE)
	out.store_string(JSON.stringify(rects))
	out.close()
	print("PASS captured ",job.shots.size())
	quit()
