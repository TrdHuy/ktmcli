extends RefCounted

# Tiêu chí xong của world, trên map nhỏ dựng tại chỗ. Tìm đường so với bản Unity do scripts/test_core_navigation.gd kiểm.
const World = preload("../module.gd")
const SIDE := 32
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func run(root:Node):
	var ground:World.Ground = door.call("make")
	root.add_child(ground)
	var mask := PackedByteArray()
	mask.resize(SIDE*SIDE)
	mask.fill(1)
	# Tường dọc giữa map, chừa một khe.
	for y in range(4,SIDE):
		mask[16*SIDE+y] = 0
	var zones := PackedByteArray()
	zones.resize(SIDE*SIDE)
	zones.fill(2)
	ground.configure({"side":SIDE,"bounds":[SIDE*20,SIDE*20,SIDE,SIDE],"mask":mask,"zones":zones},
		{"HorizontalCount":2,"VerticalCount":2,"PartWidth":320,"PartHeight":320})
	var from := Vector2(100,400)
	var to := Vector2(540,400)
	check(ground.walkable(from) and not ground.walkable(Vector2(330,400)),"biết ô nào đi được")
	var route := ground.journey(from,to,from)
	check(route.path is Array and route.path.size()>2,"đi vòng qua khe tường")
	check(ground.journey(from,Vector2(-50,0),from).path==null,"đích ngoài map thì không có đường")
	check(ground.side()==SIDE and ground.zones()==zones and ground.cells()[1]==SIDE,"đưa đúng bảng ô cho ktmcore")
	check(ground.approach(from,to).distance_to(to)<from.distance_to(to),"đứng cạnh đích, phía nhân vật")
	var ids := ground.plan(Vector2.ZERO,Rect2(-2000,-2000,4000,4000),from,0.0)
	ids.sort()
	check(ids==[1,2,3,4],"map bốn ảnh nền thì cần bốn ô")
	check(ground.slots().has(1) and is_same(ground.slots(),ground.slots()),"cửa sổ ô giữ nguyên mảng khi chưa đổi")
	check(ground.positions().size()==4 and ground.tiles().is_empty(),"biết chỗ vẽ từng ô")
	ground.queue_free()

	var trip:World.Trip = door.call("make_trip")
	check(not trip.ready() and trip.group("-1").is_empty(),"chưa có bảng nối map thì chưa đi được")
	check(not trip.active() and not trip.transferring() and trip.tick([],1,from,false,0.0).is_empty(),"chưa có chuyến thì không trả bước nào")
	trip.stop()
	return problems
