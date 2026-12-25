extends RefCounted

# Tiêu chí xong của camera. Màu và phép lọc do client/tests/mobile_post.gd kiểm.
const Camera = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func run(root:Node):
	var camera:Camera.Camera = door.call("make")
	var world := camera.world()
	check(world!=null,"gắn được cảnh trước khi camera vào cây")
	if not world:
		camera.free()
		return problems
	var scene := Node2D.new()
	world.add_child(scene)
	root.add_child(camera)
	check(scene.is_inside_tree(),"camera vào cây thì cảnh vào theo")
	var plain := scene.get_viewport_transform()
	for quality in [1,2,3,1,0]:
		camera.configure(quality)
		check(camera.world()==world and world.is_ancestor_of(scene),"mức %d: cảnh giữ nguyên chỗ"%quality)
		check(scene.get_viewport_transform().is_equal_approx(plain),"mức %d: tọa độ chạm không đổi"%quality)
		var drawn:Viewport = world.custom_viewport if world.custom_viewport else root.get_viewport()
		check((drawn==root.get_viewport())==(quality==0),"mức %d: %s"%[quality,"cảnh qua hậu kỳ" if quality else "tắt thì vẽ thẳng ra màn hình"])
	camera.free()
	return problems
