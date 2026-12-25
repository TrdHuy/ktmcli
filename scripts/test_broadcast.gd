extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	var panel = preload("res://src/ui/notifications.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(2230,1080))
	panel.push("<color=#ffcc00>Mở</color> [b]")
	panel.push("Thử nghiệm ".repeat(11))
	await process_frame
	panel._process(0)
	var first:RichTextLabel = panel.messages[0].node
	var last:RichTextLabel = panel.messages[1].node
	assert(first.get_parsed_text()=="Mở [b]" and first.text.contains("[color=#ffcc00]"))
	assert(first.size.x==800 and first.get_theme_font_size("normal_font_size")==30)
	assert(last.size.y==last.get_content_height() and first.size.y==first.get_content_height())
	assert(last.size.y>first.size.y and first.get_rect().end.y==last.position.y)
	assert(last.get_rect().end.y==238 and last.get_rect().get_center().x==1115)
	panel.layout(Vector2(1115,540))
	await process_frame
	panel._process(0)
	assert(last.get_rect().end.y==119 and last.size.x==400)
	panel.reset()
	panel.layout(Vector2(2230,1080))
	assert(panel.marquee.position.is_equal_approx(Vector2(527.5,222.566895)))
	panel.broadcast("<color=red>Test</color> [b]")
	panel.broadcast("Next")
	panel._process(0.5)
	assert(panel.marquee.visible and panel.caption.get_parsed_text()=="Test [b]")
	assert(panel.caption.text.contains("[color=red]") and panel.distance==1037)
	assert(panel.caption.get_content_width()>0)
	panel.layout(Vector2(1115,540))
	assert(panel.marquee.scale==Vector2(0.5,0.5))
	panel._process(10)
	assert(panel.gap==2 and panel.distance==1137)
	panel._process(1.99)
	assert(panel.waiting.size()==1)
	panel._process(0.02)
	assert(panel.caption.get_parsed_text()=="Next")
	panel._process(10)
	panel._process(2)
	assert(not panel.marquee.visible and not panel.is_processing())
	panel.free()
	print("PASS scrolling broadcast")
	quit()
