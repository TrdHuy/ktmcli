extends SceneTree

func _initialize():
	call_deferred("verify")

func verify_budget(gains):
	assert(gains.pool.capacity==500)
	for index in 501:
		gains.enqueue({"text":str(index),"money":false})
	assert(gains.queue.size()==500 and gains.queue.back().text=="499")
	gains._process(0)
	assert(gains.active.size()==1 and gains.active[0].label.text=="0")
	gains.enqueue({"text":"busy","money":true})
	assert(gains.queue.size()==499 and gains.queue.back().text=="499")
	# One expired label opens one slot. The next pending label still plays first.
	gains._process(3.0)
	gains.enqueue({"text":"new","money":true})
	assert(gains.active.size()==1 and gains.active[0].label.text=="1")
	assert(gains.queue.size()==499 and gains.queue.back().text=="new")
	gains.clear_pending()
	for i in 500:
		gains.enqueue({"text":str(i),"money":false})
	assert(gains.queue.size()==499 and gains.active[0].label.text=="1")
	gains.clear()
	assert(gains.pool.size()==gains.get_child_count() and not gains.queue and not gains.active)
	print("PASS shared allowance for 500 playing and pending notices, expiry and scene clear")

func verify():
	var gains = preload("res://src/ui/gains.gd").new()
	root.add_child(gains)
	var notices := preload("res://src/game/wallet.gd").messages([
		"Kinh nghiệm +42","Hoạt lực +20",{"currency":0,"amount":12},
		{"currency":1,"amount":1},{"currency":2,"amount":2},{"currency":3,"amount":3},
		"Tinh lực +4"])
	for notice in notices:
		gains.enqueue(notice)
	gains._process(0)
	var first:Label = gains.active[0].label
	assert(first==gains.get_child(0))
	var original:int = gains.active[0].token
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
	assert((first.position+first.size*scale/2).is_equal_approx(start-Vector2(0,gains.LINE*scale)))
	for i in range(2,6):
		gains._process(0.75)
		var label:Label = gains.active.back().label
		assert(label.text==notices[i].text and label.get_theme_color("font_color")==Color("ffff4d"))
		assert(gains.active.size()==mini(i+1,4))
		assert((gains.active[0].label==first)==(i<4))
	assert(gains.active.size()==4 and gains.queue.size()==1)
	assert(gains.active.back().label==first)
	assert(not gains.pool.release(first,original) and first.visible)
	assert(gains.pool.size()==1 and gains.pool.busy.size()==4)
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
	for i in 7:
		gains.play({"money":false,"text":str(i)})
	assert(gains.get_child_count()==7 and gains.pool.size()==0)
	var current:Dictionary = gains.active.back()
	gains.clear()
	gains.clear()
	assert(not gains.pool.release(current.label,current.token))
	assert(gains.pool.size()==7 and not gains.pool.busy)
	for label in gains.get_children():
		assert(label.position==Vector2.ZERO and not label.visible)
	var limited := preload("res://src/ui/element_pool.gd").new(1)
	var slot := Label.new()
	var spare := Label.new()
	assert(limited.register(slot))
	assert(not limited.register(slot) and not limited.register(spare))
	assert(limited.take()==slot and not limited.take())
	assert(limited.release(slot,limited.busy[slot]))
	slot.free()
	spare.free()
	verify_budget(gains)
	gains.free()
	print("PASS FIFO control reuse, repeated release, growth limit and stale expiry")
	print("PASS gain queue cadence, color, motion, overlap, expiry and clear")
	quit()
