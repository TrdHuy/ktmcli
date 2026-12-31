extends RefCounted
# Hồi máu (KiemTheMobile#430): hai vòng ngọc bẹt nở dưới chân, sau lưng nhân vật, và hai luồng đốm sáng dâng từ chân lên đầu, đè lên người.
# Mọi số đo lấy từ video mẫu của Owner, tính theo điểm ảnh của cảnh ở mức thu phóng 1. Uống bình thì mỗi giây hồi một lần mà hiệu ứng dài
# hơn một giây, nên có tối đa hai lượt chồng nhau. Node chỉ tạo khi cần và ẩn khi hết.
const LIFE := 1600.0
const WAVES := 2
const PLATE := Rect2(-113,-67,226,110)                     # hình chứa vòng, tính từ chân
const CLOUD := Rect2(-73,-127,146,143)                     # chỗ đốm sáng bay tới
const SPARKS := 48
# Đường đi của hai luồng: [mốc trong đời hiệu ứng, tâm luồng phải, độ tản, tâm luồng trái, độ tản].
const PATH := [[0.0,Vector2(45,-28),Vector2(20,15),Vector2(0,-14),Vector2(38,8)],
	[0.25,Vector2(40,-34),Vector2(16,14),Vector2(0,-23),Vector2(31,8)],[0.36,Vector2(37,-40),Vector2(12,15),Vector2(-5,-39),Vector2(21,11)],
	[0.52,Vector2(18,-54),Vector2(9,22),Vector2(-10,-60),Vector2(14,14)],[0.66,Vector2(10,-72),Vector2(8,19),Vector2(-7,-77),Vector2(10,14)],
	[0.8,Vector2(6,-83),Vector2(9,12),Vector2(2,-93),Vector2(9,12)],[1.0,Vector2(4,-96),Vector2(9,9),Vector2(2,-98),Vector2(9,11)]]
static var cloud_mesh:ArrayMesh
var waves := []
var busy := false

# calm: giảm chuyển động, chỉ còn vòng dưới chân, không có đốm bay.
func play(now:int,parent:Node,stage:Node,calm:=false):
	var wave = null
	for row in waves:
		if not row.ring.visible or waves.size()==WAVES and (wave==null or wave.ring.visible and row.start<wave.start):
			wave = row
	if wave==null:
		wave = {"ring":plate(),"glow":cloud()}
		parent.add_child(wave.ring)
		parent.move_child(wave.ring,stage.get_index())
		parent.add_child(wave.glow)
		parent.move_child(wave.glow,stage.get_index()+1)
		waves.append(wave)
	else:
		parent.move_child(wave.ring,stage.get_index()-1)    # vòng mới nằm trên vòng cũ, không thì bị nền vòng cũ làm mờ
	wave.start = now
	wave.ring.show()
	wave.glow.visible = not calm
	busy = true

func follow(now:int,foot:Vector2):
	if not busy:
		return
	busy = false
	for wave in waves:
		if not wave.ring.visible:
			continue
		var age:float = (now-wave.start)/LIFE
		if age>=1:
			wave.ring.hide()
			wave.glow.hide()
			continue
		busy = true
		wave.ring.position = foot+PLATE.position
		wave.ring.material.set_shader_parameter("age",age)
		wave.glow.position = foot
		var next := 1
		while PATH[next][0]<age:
			next += 1
		var part:float = inverse_lerp(PATH[next-1][0],PATH[next][0],age)
		wave.glow.material.set_shader_parameter("age",age)
		for i in 4:
			wave.glow.material.set_shader_parameter(["right","right_spread","left","left_spread"][i],PATH[next-1][i+1].lerp(PATH[next][i+1],part))

func plate() -> ColorRect:
	var ring := ColorRect.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = PLATE.size
	ring.material = ShaderMaterial.new()
	ring.material.shader = preload("heal_ring.gdshader")
	ring.material.set_shader_parameter("plate",Vector4(PLATE.position.x,PLATE.position.y,PLATE.size.x,PLATE.size.y))
	return ring

func cloud() -> MeshInstance2D:
	if not cloud_mesh:
		cloud_mesh = sparks()
	var glow := MeshInstance2D.new()
	glow.mesh = cloud_mesh
	glow.material = ShaderMaterial.new()
	glow.material.shader = preload("heal_glow.gdshader")
	RenderingServer.canvas_item_set_custom_rect(glow.get_canvas_item(),true,CLOUD)
	return glow

# Mỗi đốm là một ô vuông, mọi đốm vẽ trong một lệnh. COLOR mang số ngẫu nhiên của đốm: hướng, độ xa, lúc hiện, luồng nào.
static func sparks() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 430
	var spots := PackedVector2Array()
	var corners := PackedVector2Array()
	var seeds := PackedColorArray()
	var order := PackedInt32Array()
	for i in SPARKS:
		var seed := Color(random.randf(),random.randf(),random.randf(),float(i%2))
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			spots.append(corner)
			corners.append(corner)
			seeds.append(seed)
		for k in [0,1,2,0,2,3]:
			order.append(i*4+k)
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = spots
	parts[Mesh.ARRAY_TEX_UV] = corners
	parts[Mesh.ARRAY_COLOR] = seeds
	parts[Mesh.ARRAY_INDEX] = order
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parts)
	return result
