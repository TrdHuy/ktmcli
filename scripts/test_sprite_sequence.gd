extends SceneTree

const Fade = preload("res://src/ui/sprite_fade.gd")

func _initialize():
	verify.call_deferred()

func verify():
	replacing_frames()
	fading()
	var panel := preload("res://src/ui/sprite_sequence.gd").new()
	for side in [16,24,32]:
		panel.frames.append(ImageTexture.create_from_image(Image.create_empty(side,side,false,Image.FORMAT_RGBA8)))
	panel.duration = 3.0
	panel.pixel_perfect = true
	root.add_child(panel)
	assert(panel.index==0 and panel.texture==panel.frames[0] and panel.size==Vector2(16,16))
	panel._process(0.5)
	assert(panel.index==0)
	panel._process(2.75)
	assert(panel.index==1 and panel.size==Vector2(24,24))
	panel.paused = true
	panel._process(1.25)
	assert(panel.index==1)
	panel.paused = false
	panel._process(0.01)
	assert(panel.index==2)
	panel.hide()
	assert(not panel.is_processing())
	panel.show()
	assert(panel.index==0)
	panel.play_now = true
	panel._process(0.01)
	assert(not panel.play_now and panel.index==1)
	panel.frames.clear()
	panel._process(0.01)
	assert(panel.index==-1 and panel.paused)
	panel.free()
	var fade := Fade.new()
	fade.duration = 0.5
	fade.enable()
	assert(fade.alpha==0 and fade.advance(0.125)==0.25)
	assert(fade.advance(2.0)==1 and fade.running)
	assert(fade.advance(0.1)==1 and not fade.running)
	fade.mode = Fade.Mode.OUT
	fade.enable()
	assert(fade.alpha==1 and fade.advance(0.125)==0.75)
	fade.disable()
	assert(fade.advance(1)==0.75)
	fade.mode = Fade.Mode.IN_OUT
	fade.repeating = true
	fade.enable()
	for expected in [0.5,1.0,1.0,0.5,0.0,0.0,0.5]:
		assert(fade.advance(0.25)==expected)
	fade.duration = 0
	fade.mode = Fade.Mode.OUT
	fade.enable()
	assert(fade.advance(0)==0 and fade.advance(0)==1)
	print("PASS sprite sequence timing, pause, resume and fade endpoints")
	quit()

func replacing_frames():
	var group := Node2D.new()
	root.add_child(group)
	group.hide()
	var panel := preload("res://src/ui/sprite_sequence.gd").new()
	for side in [10,12,14,16]:
		panel.frames.append(ImageTexture.create_from_image(Image.create_empty(side,side,false,Image.FORMAT_RGBA8)))
	panel.duration = 4
	panel.size = Vector2(30,40)
	group.add_child(panel)
	assert(not panel.is_processing() and panel.index==-1)
	group.show()
	panel._process(1)
	panel._process(1)
	assert(panel.index==2 and panel.size==Vector2(30,40))
	panel.frames.resize(2)
	panel.duration = 6
	panel._process(1)
	assert(panel.index==0 and panel.interval==1)
	panel.pause()
	panel.play_now = true
	panel._process(0.1)
	assert(not panel.play_now and panel.interval==3 and panel.index==0)
	group.hide()
	group.show()
	assert(panel.index==0 and panel.paused)
	panel.resume()
	panel._process(0)
	assert(panel.index==1)
	panel.frames.clear()
	panel._process(0.1)
	panel.frames.append(panel.texture)
	panel._process(4)
	assert(panel.index==-1 and panel.paused)
	panel.resume()
	panel._process(0)
	assert(panel.index==0)
	group.free()

func fading():
	var fade := Fade.new()
	fade.duration = 2
	fade.repeating = true
	fade.mode = Fade.Mode.IN_OUT
	fade.enable()
	fade.repeating = false
	fade.mode = Fade.Mode.IN
	assert(fade.advance(1)==0.5)
	var color := Color(0.1,0.3,0.6,0.7)
	assert(fade.tint(color)==Color(0.1,0.3,0.6,0.5) and is_equal_approx(color.a,0.7))
	for expected in [1.0,1.0,0.5,0.0,0.0,0.5]:
		assert(fade.advance(1)==expected)
	fade.play(Fade.Mode.OUT)
	assert(fade.alpha==1 and fade.advance(1)==0.5)
	fade.disable()
	assert(fade.advance(2)==0.5)
	fade.enable()
	assert(fade.alpha==0 and fade.advance(2)==1)
	assert(fade.advance(0)==1 and not fade.running)
