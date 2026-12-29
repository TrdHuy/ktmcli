extends SceneTree

# Đường đi không cắt qua tường, và đứng trong tường thì vẫn ra được (KiemTheMobile#401).

const Terrain = preload("res://src/game/world/terrain.gd")
const Motion = preload("res://src/game/motion.gd")
const SIDE := 64
const SPEED := 20
# Hai hình cây cầu trong ticket, trước và sau khi sửa lưới map. Cột 0 là x=10, hàng cuối là y=10.
const BRIDGES := [[
	"....#######...............######....",
	"....####.....................###....",
	"...##...............................",
	"...#...........#######..............",
	"............##############..........",
	".........#####################......",
], [
	".......#####.............#######....",
	"....#####...................#####...",
	"....###........................##...",
	"............#############...........",
	".........###################........",
	".......########################.....",
]]
var random := RandomNumberGenerator.new()

func _initialize():
	random.seed = 401
	check_bridge()
	check_random_grids()
	for shape in BRIDGES:
		check_ticket(bridge(shape))
		check_joystick(bridge(shape))
		check_way_out(bridge(shape))
	check_thin_wall()
	print("PASS routes stay on free cells, joystick stops and the way out of a wall")
	quit()

func field(free:=true):
	var terrain := Terrain.new()
	terrain.side = SIDE
	terrain.extent = Vector2i(SIDE,SIDE)
	terrain.mask.resize(SIDE*SIDE)
	terrain.mask.fill(int(free))
	paint(terrain)
	return terrain

# Tường mang mã vùng 0, mỗi mảng ô đi được liền nhau mang một mã riêng, như Blur.txt.
func paint(terrain):
	terrain.zones.resize(SIDE*SIDE)
	terrain.zones.fill(0)
	var region := 0
	for index in SIDE*SIDE:
		if terrain.mask[index]==0 or terrain.zones[index]!=0:
			continue
		region += 1
		var open := [Vector2i(index/SIDE,index%SIDE)]
		terrain.zones[index] = region*2
		while open:
			var cell:Vector2i = open.pop_back()
			for x in range(maxi(cell.x-1,0),mini(cell.x+2,SIDE)):
				for y in range(maxi(cell.y-1,0),mini(cell.y+2,SIDE)):
					if terrain.mask[x*SIDE+y] and not terrain.zones[x*SIDE+y]:
						terrain.zones[x*SIDE+y] = region*2
						open.append(Vector2i(x,y))

func bridge(shape:Array):
	var terrain = field(false)
	for row in shape.size():
		for column in shape[row].length():
			terrain.mask[(10+column)*SIDE+10+shape.size()-1-row] = int(shape[row][column]==".")
	paint(terrain)
	return terrain

# Mọi chỗ có thể dừng trên đường: client và server đều cắt bỏ phần lẻ của tọa độ.
func blocked_at(terrain,from:Vector2,points:Array) -> Vector2:
	for point:Vector2 in points:
		var steps := ceili(from.distance_to(point))*2
		for i in steps+1:
			var pos := Vector2(Vector2i(from.lerp(point,float(i)/maxi(steps,1))))
			if not terrain.walkable(pos):
				return pos
		from = point
	return Vector2.INF

func check_bridge():
	var terrain = bridge(BRIDGES[0])
	# Góc phải của lan can tới góc trái, từng đi bên trong hàng lan can.
	var origin := Vector2(32*20,12*20)
	var target := Vector2(25*20,13*20)
	var found:Dictionary = terrain.journey(origin,target,origin)
	assert(found.path.front()==origin and found.path.back()==target)
	assert(blocked_at(terrain,origin,found.path)==Vector2.INF,str(found.path))
	# Không có gì chắn thì đi thẳng.
	var open:Dictionary = terrain.journey(Vector2(505,285),Vector2(705,265),Vector2(505,285))
	assert(open.path==[Vector2(505,285),Vector2(705,265)])
	terrain.free()

func check_random_grids():
	var routes := 0
	for trial in 40:
		var terrain = field()
		# Hàng và cột cuối của lưới không đi được.
		for i in SIDE:
			terrain.mask[(SIDE-1)*SIDE+i] = 0
			terrain.mask[i*SIDE+SIDE-1] = 0
		for i in 260:
			terrain.mask[random.randi_range(0,SIDE*SIDE-1)] = 0
		for i in 14:
			var corner := Vector2i(random.randi_range(0,50),random.randi_range(0,50))
			for x in random.randi_range(1,12):
				for y in random.randi_range(1,4):
					terrain.mask[(corner.x+x)*SIDE+corner.y+y] = 0
		# Hai ô tường chạm góc nhau thì chừa một ô, để lối chéo chỉ rộng bằng một điểm không lẫn vào đây.
		for x in SIDE-1:
			for y in SIDE-1:
				var at := x*SIDE+y
				if terrain.mask[at]==terrain.mask[at+SIDE+1] and terrain.mask[at+1]==terrain.mask[at+SIDE] and terrain.mask[at]!=terrain.mask[at+1]:
					for index in [at,at+1,at+SIDE,at+SIDE+1]:
						terrain.mask[index] = 0
		paint(terrain)
		for i in 60:
			var origin := Vector2(random.randi_range(0,1239),random.randi_range(0,1239))
			var target := Vector2(random.randi_range(0,1239),random.randi_range(0,1239))
			if not terrain.walkable(origin) or not terrain.walkable(target) or not terrain.has_path(origin,target):
				continue
			var found:Dictionary = terrain.journey(origin,target,origin)
			assert(found.path.front()==origin and found.path.back()==target)
			var wall := blocked_at(terrain,origin,found.path)
			assert(wall==Vector2.INF or squeezed(terrain,wall),"%s %s %s %s"%[origin,target,found.path,wall])
			routes += 1
		terrain.free()
	assert(routes>500,str(routes))

# Đúng giao điểm của hai ô tường chạm góc: chỉ có lối chéo này, không vòng được.
func squeezed(terrain,pos:Vector2) -> bool:
	return int(pos.x)%20==0 and int(pos.y)%20==0 and terrain.walkable(pos-Vector2(1,0)) and terrain.walkable(pos-Vector2(0,1)) \
		and not terrain.walkable(pos-Vector2.ONE)

# Chuỗi thao tác của tester: đi bộ ở đầu cầu phía đông, kéo trái nửa giây, kéo phải chếch xuống rồi thả.
func check_ticket(terrain):
	for x in range(33*20,34*20,3):
		for y in range(12*20,13*20,3):
			for direction in [13,14,15]:
				var motion := Motion.new()
				motion.stamina(4,100)
				var pos := Vector2(x,y)
				var now := 5000
				for frame in 60:
					now += 16
					pos = motion.advance(terrain,pos,Motion.DIRECTIONS[8 if frame<30 else direction],SPEED,now,0.016)
					assert(terrain.walkable(pos),"từ (%d,%d) hướng %d dừng ở %s"%[x,y,direction,pos])
	terrain.free()

# Kéo cần loạn xạ quanh cầu, thả ra bất chợt: không khung hình nào đứng trong tường.
func check_joystick(terrain):
	var motion := Motion.new()
	var pos := Vector2(505,285)
	var now := 0
	var moved := 0.0
	for turn in 900:
		var intent:Vector2 = Motion.DIRECTIONS[random.randi_range(0,15)] if turn%5 else Vector2.ZERO
		for frame in random.randi_range(1,60):
			now += 16
			var next := motion.advance(terrain,pos,intent,SPEED,now,0.016)
			assert(terrain.walkable(next),"lượt %d: %s -> %s, còn %s"%[turn,pos,next,motion.path])
			moved += pos.distance_to(next)
			pos = next
	assert(moved>20000.0,str(moved))
	terrain.free()

func check_way_out(terrain):
	# Ô của video, ô của tester và vài ô khác quanh cầu. Lưới mới có ô đã đi được thì bỏ qua.
	var tried := 0
	for cell in [Vector2i(26,12),Vector2i(34,11),Vector2i(28,12),Vector2i(31,12),Vector2i(27,11),Vector2i(37,15)]:
		var start := Vector2(cell*20)+Vector2(9,13)
		if terrain.walkable(start):
			continue
		tried += 1
		var nearest := INF
		for x in SIDE:
			for y in SIDE:
				if terrain.can_move(Vector2i(x,y)):
					nearest = minf(nearest,start.distance_to(start.clamp(Vector2(x,y)*20,Vector2(x,y)*20+Vector2.ONE*19)))
		for direction in Motion.DIRECTIONS:
			var motion := Motion.new()
			var pos := motion.drive(terrain,start,direction,SPEED,5000,false,true)
			assert(terrain.walkable(pos),"kẹt ở %s khi kéo %s"%[cell,direction])
			assert(is_equal_approx(pos.distance_to(start),nearest))
			# Server chỉ nhận lệnh có điểm đầu nằm ngoài tường.
			assert(motion.packet.origin==Vector2i(pos),"%s %s"%[motion.packet,pos])
			for frame in 40:
				pos = motion.integrate(pos,SPEED,0.016)
				assert(terrain.walkable(pos))
		# Bấm đất và tự tìm đường: bước ra trước, rồi đi như thường.
		var goal := Vector2(705,265)
		var found:Dictionary = terrain.journey(start,goal,start)
		assert(found.path[0]==found.origin and found.path[1]==found.origin and found.path.back()==goal)
		assert(terrain.walkable(found.origin) and blocked_at(terrain,found.origin,found.path)==Vector2.INF)
	assert(tried>=3)
	# Quá xa thì server cũng không nhận, nên đứng yên.
	terrain.mask.fill(0)
	terrain.mask[40*SIDE+40] = 1
	paint(terrain)
	assert(terrain.joystick_route(Vector2(505,285),Vector2(705,285)).path==null)
	terrain.free()

# Hai vùng cách nhau một vách: ra ở phía mình đang sát, không bị kéo sang vùng bên kia.
func check_thin_wall():
	var terrain = field()
	for y in SIDE:
		for x in [30,31]:
			terrain.mask[x*SIDE+y] = 0
	paint(terrain)
	var start := Vector2(30*20+3,405)
	for target in [Vector2(900,405),Vector2(300,405),Vector2(625,405)]:
		var found:Dictionary = terrain.joystick_route(start,target)
		assert(found.path and found.origin.x==30*20-1 and found.path.back().x<30*20,str(found))
	assert(terrain.journey(start,Vector2(900,405),start).path==null)
	# Vùng không có mã, như vài map đấu trường: vẫn phải ra được khi kéo thẳng vào vách.
	terrain.zones.fill(0)
	assert(terrain.joystick_route(start,Vector2(625,405)).path)
	terrain.free()
