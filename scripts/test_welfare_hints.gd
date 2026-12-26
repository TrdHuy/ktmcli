extends SceneTree

func _initialize():
	start.call_deferred()

func start():
	steps()
	check_tabs()
	quit()

func steps():
	var fade = preload("res://src/ui/flicker.gd").new()
	fade.play()
	assert(fade.advance(0.25)==0.25)
	fade.duration = 4.0
	# DoAnimationStep receives half the current duration when each half starts.
	assert(fade.advance(0.25)==0.5)
	assert(fade.advance(0.5)==1.0)
	assert(fade.advance(0.1)==1.0 and fade.advance(0.1)==1.0)
	assert(fade.advance(1.0)==0.5)
	fade.stop()
	assert(fade.advance(5.0)==0.5)
	fade.play()
	assert(fade.alpha==0 and fade.advance(0.5)==0.25)
	print("PASS half cycle timing and restart")

func check_tabs():
	var panel = preload("res://src/ui/welfare.gd").new()
	root.add_child(panel)
	panel.show()
	panel.open_window()
	assert(panel.hints.size()==6)
	for code in [637,541,543,553,634,850]:
		var hint = panel.hints[code]
		assert(not hint.visible and not hint.is_processing())
		hint.show()
		assert(hint.is_processing() and hint.self_modulate.a==0.0)
		hint._process(0.5)
		assert(hint.self_modulate.a==0.5)
	for code in panel.hints:
		panel.hints[code].hide()
		for other in panel.hints:
			assert(panel.hints[other].visible==(other!=code))
		panel.hints[code].show()
	panel.events.clear()
	panel.choose(0)
	panel.choose(0)
	assert(panel.events==[{"op":"welfare","action":"close","kind":0}])
	panel.open_window()
	for hint in panel.hints.values():
		assert(not hint.visible and not hint.is_processing())
	panel.free()
	print("PASS welfare six independent hints and closure")
