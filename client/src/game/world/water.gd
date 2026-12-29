# Nước của map: mỗi nhóm 2x2 ô nền là một lớp con, vì shader đọc sang ô bên cạnh mà chỉ nhận được bốn ảnh.
extends "contract/water.gd"

const SHADER = preload("water.gdshader")
# Shader đọc xa nhất chừng này px: nửa quãng trôi của dòng nhanh cộng gợn sóng.
const REACH := 44.0
# Hai chu kỳ dòng chảy (2,6 và 0,75 giây) cùng tròn sau chừng này giây. Đếm lại để số trong shader không lớn dần.
const WRAP := 3588.0
# Vùng tính sẵn rộng hơn màn hình, để không chọn lại ô mỗi khung.
const SLACK := 128.0

# Ô nước của một nhóm, trong hệ của ảnh map (Y hướng xuống).
class Pool extends Node2D:
	var cells := []

	func _draw():
		for cell in cells:
			draw_rect(cell,Color.WHITE)

var data := {}
# Cột, hàng của ô nền dưới bên trái trong nhóm -> Pool.
var pools := {}
# Lần chọn gần nhất dùng cho vùng nào, với những ô nền nào.
var covered := Rect2()
var used := {}
var known := []

func open(water:Dictionary) -> void:
	close()
	data = water

func close() -> void:
	data = {}
	covered = Rect2()
	used = {}
	known = []
	arrange({})

func render(tiles:Dictionary,positions:Dictionary,origin:Vector2,area:Rect2,seconds:float) -> void:
	if data.is_empty():
		return
	position = origin-Vector2(0,data.area.size.y)
	var view:Rect2 = Rect2(area.position.x-origin.x,origin.y-area.end.y,area.size.x,area.size.y).intersection(data.area)
	if view.has_area() and not covered.encloses(view) or tiles!=used or positions.keys()!=known:
		covered = view.grow(SLACK)
		used = tiles.duplicate()
		known = positions.keys()
		choose(tiles,positions,origin)
	for pool in pools.values():
		pool.material.set_shader_parameter("seconds",fposmod(seconds,WRAP))

# Chọn ô nước trong vùng covered và chia vào nhóm.
func choose(tiles:Dictionary,positions:Dictionary,origin:Vector2):
	var sheets := {}
	var missing := []
	var part := Vector2.ZERO
	for id in positions:
		var box:Rect2 = positions[id]
		part = box.size
		var corner := Vector2(box.position.x-origin.x,origin.y-box.end.y)
		if tiles.has(id):
			sheets[Vector2i((corner/part).round())] = tiles[id]
		else:
			missing.append(Rect2(corner,part))
	var groups := {}
	if sheets:
		for whole:Rect2 in data.cells:
			var cell := whole.intersection(data.area)
			if not cell.intersects(covered) or missing.any(func(box): return cell.intersects(box)):
				continue
			var first := Vector2i(((cell.position-Vector2.ONE*REACH)/part).floor()).max(Vector2i.ZERO)
			groups.get_or_add(first,[]).append(Rect2(Vector2(cell.position.x,data.area.size.y-cell.end.y),cell.size))
	arrange(groups)
	for first in pools:
		dress(pools[first].material,first,sheets,part)

func arrange(groups:Dictionary):
	for first in pools.keys():
		if not groups.has(first):
			pools[first].free()
			pools.erase(first)
	for first in groups:
		var pool:Pool = pools.get(first)
		if not pool:
			pool = Pool.new()
			pool.material = ShaderMaterial.new()
			pool.material.shader = SHADER
			for key in ["mask","flow"]:
				pool.material.set_shader_parameter(key,data[key])
			pool.material.set_shader_parameter("map_size",data.area.size)
			pool.material.set_shader_parameter("flow_size",data.flow_area.size)
			pools[first] = pool
			add_child(pool)
		if pool.cells!=groups[first]:
			pool.cells = groups[first]
			pool.queue_redraw()

func dress(target:ShaderMaterial,first:Vector2i,sheets:Dictionary,part:Vector2):
	var corners := PackedVector2Array()
	for i in 4:
		var side := Vector2i(i%2,1-i/2)
		var spot := near(first,side,sheets)
		target.set_shader_parameter("tile_%d"%i,sheets.get(spot))
		corners.append(Vector2(spot.x*part.x,data.area.size.y-(spot.y+1)*part.y))
	target.set_shader_parameter("at",corners)
	target.set_shader_parameter("part",part)
	target.set_shader_parameter("seam",Vector2((first.x+1)*part.x,data.area.size.y-(first.y+1)*part.y))

# Ô bên cạnh ở ngoài màn hình hoặc ngoài map có thể không có ảnh. Lấy ô có ảnh gần nhất trong nhóm: ra khỏi ảnh thì điểm mép lặp lại.
static func near(first:Vector2i,side:Vector2i,sheets:Dictionary) -> Vector2i:
	for step in [side,Vector2i(side.x,1-side.y),Vector2i(1-side.x,side.y)]:
		if sheets.has(first+step):
			return first+step
	return first+Vector2i.ONE-side
