extends RefCounted

# Tiêu chí xong của game ở đợt 3, phần không cần gói nội dung. Phần cần gói nội dung (đi, đánh, vẽ, mở bảng) do
# app/check.gd và scripts/test_*.gd hiện có kiểm.
const Game = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func run(root:Node):
	for watching in [false,true]:
		var game:Game.Game = door.call("make")
		if watching:
			game.watch()
		root.add_child(game)
		var controls := game.controls()
		check(controls==game.controls() and game.simulation()==game.simulation(),"mỗi phần là một đối tượng suốt đời game")
		check(controls.take_orders().is_empty() and controls.take_views().is_empty(),"mới tạo thì chưa có lệnh hay bảng")
		check(game.loads().take().is_empty(),"mới tạo thì chưa cần tải gì")
		var snapshot := game.simulation().snapshot()
		check(not snapshot.online and snapshot.map_id==0 and snapshot.owner==-1,"chưa vào game")
		# Chưa vào game: không thao tác nào thành lệnh.
		for op in ["mount","jump","sit","open_bag"]:
			controls.handle(op,{})
		check(controls.take_orders().is_empty(),"chưa vào game thì không có lệnh")
		var touch := Game.Touch.new()
		touch.event = InputEventScreenTouch.new()
		touch.event.pressed = true
		touch.where = Game.Touch.Where.CONTROL
		check(not controls.touch(touch),"chạm vào nút của ui không phải việc của game")
		controls.release_all()
		check(game.simulation().snapshot().intent==Vector2.ZERO,"nhả tay thì đứng lại")
		game.queue_free()
	return problems
