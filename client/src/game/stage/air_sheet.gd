# Hình khói, quầng đèn, cánh hoa, tô một lần ở luồng nền khi mở map có dùng. Không có file ảnh.
# Mọi tham số và biến đều khai kiểu: Godot 4.7 có thể sập khi luồng nền làm phép toán trên giá trị không khai kiểu.
extends RefCounted

const CELL := 128
const SMOKE := [Rect2(0,0,CELL,CELL),Rect2(CELL,0,CELL,CELL),Rect2(CELL*2,0,CELL,CELL)]
const LAMP := Rect2(CELL*3,0,CELL,CELL)
# Cánh hoa nằm giữa ô cuối, chung quanh trống để khỏi lem khi thu nhỏ.
const LEAF := Rect2(CELL*4+56,56,16,16)

var texture:ImageTexture = null
var image:Image = null
var task := -1

func start():
	task = WorkerThreadPool.add_task(paint)

func ready() -> bool:
	if texture:
		return true
	if task<0 or not WorkerThreadPool.is_task_completed(task):
		return false
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	texture = ImageTexture.create_from_image(image)
	image = null
	return true

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE and task>=0:
		WorkerThreadPool.wait_for_task_completion(task)

func paint():
	var picture := Image.create_empty(CELL*5,CELL,false,Image.FORMAT_RGBA8)
	for i:int in 3:
		smoke(picture,i)
	lamp(picture)
	leaf(picture)
	picture.fix_alpha_edges()
	picture.generate_mipmaps()
	image = picture

# 26 đốm tròn mờ chồng lên nhau, chỗ của từng đốm lấy từ dãy số cố định.
static func smoke(picture:Image,index:int):
	var red := PackedFloat32Array()      # đã nhân với alpha
	var alpha := PackedFloat32Array()
	red.resize(CELL*CELL)
	alpha.resize(CELL*CELL)
	var dice:Array[int] = [index*7+3]
	for i:int in 5:
		roll(dice)
	for i:int in 26:
		var angle := roll(dice)*6.28
		var reach := roll(dice)*30.0
		var radius := 14.0+roll(dice)*16.0
		var x := 64.0+cos(angle)*reach
		var y := 64.0+sin(angle)*reach
		var shade := 1.0 if y<62.0 else 222.0/255.0
		for row:int in range(maxi(0,floori(y-radius)),mini(CELL,ceili(y+radius))):
			for column:int in range(maxi(0,floori(x-radius)),mini(CELL,ceili(x+radius))):
				var a := fade(Vector2(column+0.5-x,row+0.5-y).length()/radius,0.30,0.6,0.16)
				var at := row*CELL+column
				red[at] = shade*a+red[at]*(1.0-a)
				alpha[at] = a+alpha[at]*(1.0-a)
	for at:int in CELL*CELL:
		if alpha[at]>0.0:
			var shade := red[at]/alpha[at]
			picture.set_pixel(index*CELL+at%CELL,at/CELL,Color(shade,shade,shade,alpha[at]))

static func roll(dice:Array[int]) -> float:
	dice[0] = dice[0]*16807%2147483647
	return float(dice[0])/2147483647.0

# Độ đậm từ tâm (start) qua mốc middle (value) tới 0 ở vành.
static func fade(far:float,start:float,middle:float,value:float) -> float:
	if far>=1.0:
		return 0.0
	return lerpf(start,value,far/middle) if far<middle else lerpf(value,0.0,(far-middle)/(1.0-middle))

static func lamp(picture:Image):
	var stops:Array[Color] = [Color8(255,196,90,191),Color8(255,160,50,71),Color8(255,130,30,0)]
	for row:int in CELL:
		for column:int in CELL:
			var far := Vector2(column+0.5-64.0,row+0.5-64.0).length()/64.0
			if far<1.0:
				var color := stops[0].lerp(stops[1],far/0.35) if far<0.35 else stops[1].lerp(stops[2],(far-0.35)/0.65)
				picture.set_pixel(int(LAMP.position.x)+column,row,color)

# Bốn đường cong khép kín, viền đậm rộng 1,2 px. Mỗi điểm ảnh lấy 16 mẫu cho mịn mép.
static func leaf(picture:Image):
	var outline := PackedVector2Array()
	for part:PackedVector2Array in [PackedVector2Array([Vector2(8,1),Vector2(15,5),Vector2(13,13),Vector2(8,15)]),
			PackedVector2Array([Vector2(8,15),Vector2(3,13),Vector2(1,5),Vector2(8,1)])]:
		for i:int in 16:
			outline.append(part[0].bezier_interpolate(part[1],part[2],part[3],float(i)/16.0))
	var fill := Color8(255,195,210)
	var edge := Color8(217,128,154)
	for row:int in 16:
		for column:int in 16:
			var sum := Vector3.ZERO
			var hits := 0
			for i:int in 16:
				var point := Vector2(column+(i%4+0.5)/4.0,row+(i/4+0.5)/4.0)
				var rim := false
				for k:int in outline.size():
					var other := outline[(k+1)%outline.size()]
					rim = rim or Geometry2D.get_closest_point_to_segment(point,outline[k],other).distance_to(point)<=0.6
				if rim or Geometry2D.is_point_in_polygon(point,outline):
					var color := edge if rim else fill
					sum += Vector3(color.r,color.g,color.b)
					hits += 1
			if hits:
				sum /= float(hits)
				picture.set_pixel(int(LEAF.position.x)+column,int(LEAF.position.y)+row,Color(sum.x,sum.y,sum.z,hits/16.0))
