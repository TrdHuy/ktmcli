extends SceneTree

const Layout = preload("res://src/ui/layout_refresh.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var box := preload("res://src/game/input/fitted_box.gd").new()
	box.fit(Vector2(100,150))
	assert(box.shape.size==Vector2(100,150) and box.position==Vector2(50,-75))
	box.pivot = Vector2(0,1)
	box.fit(Vector2(20,80))
	assert(box.position==Vector2(0,-80))
	var touch := InputEventScreenTouch.new()
	for down in [true,false]:
		for up in [true,false]:
			touch.pressed = true
			assert(not box.touch(touch,down))
			touch.pressed = false
			assert(box.touch(touch,up)==(down and up))
			assert(not box.touch(touch,true))
	touch.pressed = true
	assert(not box.touch(touch,true))
	box.fit(Vector2(17,20))
	touch.pressed = false
	assert(box.touch(touch,true))
	touch.pressed = true
	box.touch(touch,true)
	touch.pressed = false
	touch.canceled = true
	assert(not box.touch(touch,true))
	assert(not box.touch(touch,true))
	Layout.rebuild(box)
	box.free()
	var stack := VBoxContainer.new()
	root.add_child(stack)
	stack.size = Vector2(350,500)
	stack.add_theme_constant_override("separation",4)
	var child := VBoxContainer.new()
	stack.add_child(child)
	var first := Control.new()
	child.add_child(first)
	var second := Control.new()
	stack.add_child(second)
	first.custom_minimum_size = Vector2(80,32)
	var initial := Layout.new()
	initial.start(stack)
	assert(second.position.y==36)
	first.custom_minimum_size.y = 60
	initial.start(stack)
	assert(second.position.y==36)
	Layout.rebuild(stack)
	assert(second.position.y==64)
	stack.free()
	print("PASS dynamic collider pivot, UI occlusion and immediate layout")
	quit()
