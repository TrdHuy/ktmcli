extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	var gains = preload("res://ui/gains.gd").new()
	root.add_child(gains)
	var notices := preload("res://game/wallet.gd").messages([
		"Kinh nghiệm +42","Hoạt lực +20",{"currency":0,"amount":12},
		{"currency":1,"amount":1},{"currency":2,"amount":2},{"currency":3,"amount":3},
		"Tinh lực +4"])
	for notice in notices:
		gains.enqueue(notice)
	gains._process(0)
	var first:Label = gains.active[0].label
	assert(first.text=="Kinh nghiệm +42")
	assert(first.get_theme_color("font_color")==Color("ff4de4"))
	var view := root.get_visible_rect().size
	var scale := minf(view.x/2230,view.y/1080)
	var start := Vector2(view.x/2,view.y-340*scale)
	assert((first.position+first.size*scale/2).is_equal_approx(start))
	gains._process(0.5)
	assert(gains.active.size()==1)
	gains._process(0.25)
	assert(gains.active.back().label.text=="Hoạt lực +20")
	assert((first.position+first.size*scale/2).is_equal_approx(start-Vector2(0,25*scale)))
	for i in range(2,6):
		gains._process(0.75)
		var label:Label = gains.active.back().label
		assert(label.text==notices[i].text and label.get_theme_color("font_color")==Color("ffff4d"))
		assert(gains.active.size()==mini(i+1,4))
		assert((gains.active[0].label==first)==(i<4))
	assert(gains.active.size()==4 and gains.queue.size()==1)
	gains.clear_pending()
	assert(gains.queue.is_empty() and gains.active.size()==4)
	gains._process(3.0)
	assert(not gains.visible and gains.pool.size()==5)
	gains.enqueue(notices.back())
	gains._process(0.5)
	assert(not gains.visible)
	gains._process(0.25)
	assert(gains.active.back().label.get_theme_color("font_color")==Color("ff4de4"))
	gains.clear()
	assert(not gains.visible and not gains.queue and gains.active.is_empty())
	gains.free()
	print("PASS gain queue cadence, color, motion, overlap, expiry and clear")
	quit()
