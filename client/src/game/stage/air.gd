# Khói, quầng đèn, cánh hoa rơi. Mỗi hình tính thẳng từ thời gian, không giữ hạt nào giữa hai khung, nên dừng hay đổi máy đều như nhau.
# Quỹ đạo theo bản web đã duyệt ở KiemTheMobile#368.
extends "contract/air.gd"

const Sheet = preload("air_sheet.gd")
# Khói: số cụm mỗi chỗ và số giây một cụm bay. Hoa: số cánh mỗi chỗ.
const PUFFS := 22
const PUFF_SECONDS := 6.5
const LEAVES := 5
const HALO := 62.0

var places := {}
var sheet:Sheet = null
# Các hình của khung này: [vùng trong ảnh, Transform2D, độ rõ, nửa cạnh].
var items := []

func open(data:Dictionary) -> void:
	close()
	if KEYS.any(func(key): return not data.get(key,[]).is_empty()):
		places = data
		sheet = Sheet.new()
		sheet.start()

func close() -> void:
	places = {}
	sheet = null
	if items:
		items = []
		queue_redraw()

func render(origin:Vector2,area:Rect2,seconds:float) -> void:
	if places.is_empty() or not sheet.ready():
		return
	var old := items
	items = halos(origin,area,seconds)
	# Hết chỗ thì bớt hoa trước, rồi tới khói.
	items.append_array(puffs(origin,area,seconds).slice(0,maxi(0,MAX_DRAWN-items.size())))
	items.append_array(leaves(origin,area,seconds).slice(0,maxi(0,MAX_DRAWN-items.size())))
	if items or old:
		queue_redraw()

func _draw():
	for item in items:
		var half:float = item[3]
		draw_set_transform_matrix(item[1])
		draw_texture_rect_region(sheet.texture,Rect2(-half,-half,half*2,half*2),item[0],Color(1,1,1,item[2]))

static func near(area:Rect2,point:Vector2,reach:float) -> bool:
	return area.grow(reach).has_point(point)

# Số giả ngẫu nhiên 0..1 cố định theo n.
static func dice(n:float) -> float:
	return fposmod(sin(n*127.1)*43758.5453,1.0)

func halos(origin:Vector2,area:Rect2,t:float) -> Array:
	var result := []
	for i:int in places.lamps.size():
		var point:Vector2 = origin+places.lamps[i]*Vector2(1,-1)
		if near(area,point,HALO):
			var glow := (0.62+0.2*sin(t*1.7+i*2.1)+0.1*sin(t*5.3+i))*0.6
			result.append([Sheet.LAMP,Transform2D(0.0,point),glow,HALO])
	return result.slice(0,MAX_DRAWN)

func puffs(origin:Vector2,area:Rect2,t:float) -> Array:
	var result := []
	for place:Vector2 in places.smoke:
		var base := origin+place*Vector2(1,-1)
		# Khói bay lên phải tới khoảng (260, -240), cụm cuối rộng 77.
		if not near(area,base+Vector2(130,-120),320):
			continue
		for i:int in PUFFS:
			var turn := t/PUFF_SECONDS+float(i)/PUFFS
			var k := fposmod(turn,1.0)
			var seed_ := floorf(turn)*31.0+i
			var lean := dice(seed_)-0.5
			var point := base+Vector2(k*k*150+k*75+lean*34*k+sin(t*0.8+k*5)*9*k,-pow(k,0.8)*215+(dice(seed_+9)-0.5)*20*k)
			result.append([Sheet.SMOKE[posmod(int(seed_),3)],Transform2D(lean*3+k*lean*2,point),minf(1.0,k*9)*pow(1.0-k,1.35),15+k*62])
	return result

func leaves(origin:Vector2,area:Rect2,t:float) -> Array:
	var result := []
	for i:int in places.petals.size():
		var place:Vector3 = places.petals[i]
		var base := origin+Vector2(place.x,-place.y)
		if not near(area,base+Vector2(60,80),260):
			continue
		for j:int in LEAVES:
			var turn := t/(7.0+dice(i*9+j)*4.0)+dice(i*17+j*3)
			var k := fposmod(turn,1.0)
			var seed_ := floorf(turn)*13.0+i*7+j
			var point := base+Vector2((dice(seed_)-0.5)*place.z*2+k*90+sin(t*1.6+seed_)*16,(dice(seed_+4)-0.5)*50+k*190)
			var spin := t*1.4+seed_
			# Cánh hoa lật: chiều cao co giãn theo góc nhìn.
			var flip := cos(spin*1.3)
			var pose := Transform2D(Vector2(cos(spin),sin(spin)),Vector2(-sin(spin),cos(spin))*flip,point)
			result.append([Sheet.LEAF,pose,minf(1.0,minf(k*8,(1.0-k)*6))*0.95,6.0])
	return result
