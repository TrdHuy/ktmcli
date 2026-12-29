extends SceneTree
# Nước trên nền map (KiemTheMobile#368): chọn ô, ghép ảnh nền, không vẽ trên ô chưa có ảnh, trả bộ nhớ. Máy test không vẽ được shader.
const World = preload("res://src/game/world/module.gd")
const PART := 2048.0
const SIZE := Vector2(5300,3680)

func _initialize():
	run.call_deferred()

func picture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(4,4,false,Image.FORMAT_RGBA8))

func run():
	var water = World.make_water()
	root.add_child(water)
	var mask := picture()
	var flow := picture()
	# Ô nước 256 xếp từ mép trên xuống như gói thật, nên chỗ giáp hai ô nền cắt ngang giữa ô nước.
	var cells := []
	for y in 15:
		for x in 21:
			cells.append(Rect2(x*256,SIZE.y-(y+1)*256,256,256))
	var data := {"area":Rect2(Vector2.ZERO,SIZE),"mask":mask,"flow":flow,"flow_area":Rect2(0,0,5312,3680),"cells":cells}
	var sheets := {}
	for id in range(1,7):
		sheets[id] = picture()

	water.open(data)
	# Quanh điểm giao bốn ô nền: cột 0 và 1, hàng 0 và 1.
	var view := look(water,sheets,Vector2(2048,2048))
	assert(cells_of(water)==wanted(cells,view,water.SLACK),"đúng các ô nước quanh màn hình, mỗi ô một lần")
	assert(water.position==Vector2(640,400)-Vector2(2048,SIZE.y-2048),"lớp nước đặt ở góc trên bên trái của map")
	var centre:ShaderMaterial = water.pools[Vector2i.ZERO].material
	assert([0,1,2,3].map(func(i): return centre.get_shader_parameter("tile_%d"%i))==[sheets[4],sheets[5],sheets[1],sheets[2]])
	assert(centre.get_shader_parameter("at")==PackedVector2Array([Vector2(0,-416),Vector2(2048,-416),Vector2(0,1632),Vector2(2048,1632)]))
	assert(centre.get_shader_parameter("seam")==Vector2(2048,1632) and centre.get_shader_parameter("part")==Vector2(PART,PART))
	assert(centre.get_shader_parameter("map_size")==SIZE and centre.get_shader_parameter("flow_size")==Vector2(5312,3680))
	assert(centre.get_shader_parameter("mask")==mask and centre.get_shader_parameter("flow")==flow)
	# Shader đọc ra ngoài ô nước tối đa REACH: mọi điểm đọc được phải nằm trong bốn ô của nhóm.
	for first in water.pools:
		var span := Rect2(Vector2(first)*PART,Vector2.ONE*PART*2)
		for cell in water.pools[first].cells:
			var box := Rect2(cell.position.x,SIZE.y-cell.end.y,cell.size.x,cell.size.y).grow(water.REACH).intersection(data.area)
			assert(span.encloses(box),"nhóm %s không đủ ảnh cho ô %s"%[first,cell])

	# Đi vài px thì giữ nguyên lớp đã chọn, đi xa thì chọn lại.
	var pools:Dictionary = water.pools.duplicate()
	var covered:Rect2 = water.covered
	look(water,sheets,Vector2(2060,2048))
	assert(water.covered==covered and water.pools==pools)
	view = look(water,sheets,Vector2(3000,1000))
	assert(water.covered!=covered)
	for cell in wanted(cells,view):
		assert(cell in cells_of(water),"thiếu nước ở %s"%cell)

	# Vẫn trong một ô nền cũng vậy.
	look(water,sheets,Vector2(700,500))
	view = look(water,sheets,Vector2(1300,500))
	for cell in wanted(cells,view):
		assert(cell in cells_of(water),"thiếu nước ở %s"%cell)

	# Mép map: ô nước không thò ra ngoài, ô nền thiếu thì lấy ô cạnh.
	look(water,sheets,Vector2(5100,3500))
	for cell in cells_of(water):
		assert(Rect2(Vector2.ZERO,SIZE).encloses(cell))
	for pool in water.pools.values():
		for i in 4:
			assert(pool.material.get_shader_parameter("tile_%d"%i)!=null,"shader không được đọc ảnh rỗng")

	# Ô nền chưa có ảnh thì không vẽ nước trên đó, có ảnh rồi thì vẽ.
	var few := sheets.duplicate()
	few.erase(2)
	look(water,few,Vector2(2048,1000))
	assert(cells_of(water) and cells_of(water).all(func(cell): return cell.end.x<=2048 or cell.end.y<=1632))
	look(water,sheets,Vector2(2048,1000))
	assert(cells_of(water).any(func(cell): return cell.position.x>=2048 and cell.position.y>=1632))

	# Đồng hồ quay vòng đúng lúc cả hai dòng tròn chu kỳ, và mọi quãng đọc trong shader nằm trong REACH.
	look(water,sheets,Vector2(2048,1000),water.WRAP*3+7.5)
	var target:ShaderMaterial = water.pools.values()[0].material
	assert(absf(target.get_shader_parameter("seconds")-7.5)<0.001)
	var calls := RegEx.create_from_string("stream\\(still, p, direction, ([0-9.]+), ([0-9.]+)").search_all(target.shader.code)
	assert(calls.size()==2)
	for found in calls:
		var turns := water.WRAP/found.get_string(1).to_float() as float
		assert(absf(turns-roundf(turns))<0.0001)
		assert(found.get_string(2).to_float()/2<=water.REACH)

	# Rời map: không giữ ảnh nào.
	var held := [weakref(mask),weakref(flow),weakref(sheets[1])]
	data.clear()
	sheets.clear()
	few.clear()
	mask = null
	flow = null
	centre = null
	target = null
	pools.clear()
	water.close()
	assert(water.pools.is_empty() and water.get_child_count()==0)
	assert(held.all(func(item): return item.get_ref()==null),"còn giữ ảnh")
	look(water,{},Vector2(2048,1000))
	assert(water.pools.is_empty())
	water.free()
	pattern(preload("res://src/game/world/water.gdshader").code)
	print("PASS nước: chọn ô, ghép bốn ô nền, mép map, ô chưa có ảnh, đồng hồ, trả bộ nhớ, hàm băm")
	quit()

func body(code:String,head:String) -> String:
	var start := code.find(head)
	assert(start>=0,"thiếu "+head)
	return code.substr(start,code.find("\n}",start)-start).trim_prefix(head)

# Hàm băm của shader (KiemTheMobile#368). Máy test không có GPU, nên đọc công thức từ shader rồi tính lại bằng số nguyên 32 bit.
func pattern(code:String):
	var recipe := body(code,"float dice(ivec2 v) {")
	# Góc ô chỉ được tính bằng số nguyên. Số thực thì mỗi GPU làm tròn một kiểu, hai ô cạnh nhau ra hai số.
	for word in ["fract","sin","vec2","dot"]:
		assert(not word+"(" in recipe,"hàm băm còn dùng "+word)
	var corners := body(code,"float noise(vec2 v) {")
	assert(corners.count("dice(i")==4 and corners.count("dice(")==4 and "ivec2 i = ivec2(low)" in corners)
	var steps := []
	for line in recipe.replace("uint(","(").replace("float(","(").split(";",false):
		var text := line.strip_edges()
		if text:
			var sum := Expression.new()
			var right := text.trim_prefix("uint ").trim_prefix("h = ").trim_prefix("return ")
			assert(sum.parse(RegEx.create_from_string("(\\d)u\\b").sub(right,"$1",true),["v","h"])==OK,text)
			steps.append(sum)
	assert(steps.size()==5)
	var rows := {}
	for y in range(-40,40):
		for x in range(-40,40):
			var h := 0
			for i in 4:
				# Mọi thừa số đều dưới 2^32, nên 32 bit thấp của tích 64 bit vẫn đúng như uint của GPU.
				h = low_bits(steps[i],x,y,h)
			rows[Vector2i(x,y)] = steps[4].execute([Vector2i.ZERO,h])
	# Rải đều và ô cạnh nhau không dính nhau, để hoa văn nước giống bản đã duyệt.
	var count := float(rows.size())
	var high:float = rows.values().filter(func(value): return value>0.75).size()/count
	var mean:float = rows.values().reduce(func(sum,value): return sum+value,0.0)/count
	assert(rows.values().min()>=0.0 and rows.values().max()<1.0 and absf(mean-0.5)<0.02 and absf(high-0.25)<0.03,"băm lệch %f %f"%[mean,high])
	for side in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
		var shared := 0.0
		for spot:Vector2i in rows:
			shared += (rows[spot]-0.5)*(rows.get(spot+side,0.5)-0.5)
		assert(absf(shared/count*12.0)<0.06,"hai ô cạnh nhau dính nhau: %f"%(shared*12.0/count))

# GPU nhân số nguyên 32 bit và bỏ phần tràn; Expression tính 64 bit nên cắt lại từng bước.
func low_bits(step:Expression,x:int,y:int,h:int) -> int:
	return int(step.execute([Vector2i(x,y),h]))&0xffffffff

# Nhìn vào điểm focus của map (Y hướng lên) trên màn 1280x800. Trả vùng thấy được, Y hướng xuống.
func look(water,sheets:Dictionary,focus:Vector2,seconds:=1.0) -> Rect2:
	var origin := Vector2(640,400)-focus*Vector2(1,-1)
	var area := Rect2(0,0,1280,800)
	var positions := {}
	var tiles := {}
	for y in 2:
		for x in 3:
			var box := Rect2(origin+Vector2(x,-y-1)*PART,Vector2.ONE*PART)
			if box.intersects(area):
				positions[y*3+x+1] = box
				if sheets.has(y*3+x+1):
					tiles[y*3+x+1] = sheets[y*3+x+1]
	water.render(tiles,positions,origin,area,seconds)
	return Rect2(focus.x-640,SIZE.y-focus.y-400,1280,800)

func cells_of(water) -> Array:
	var result := []
	for pool in water.pools.values():
		result.append_array(pool.cells)
	result.sort_custom(func(a,b): return a.position.y<b.position.y or a.position.y==b.position.y and a.position.x<b.position.x)
	return result

func wanted(cells:Array,view:Rect2,slack:=0.0) -> Array:
	var result := []
	for cell in cells:
		var box:Rect2 = Rect2(cell.position.x,SIZE.y-cell.end.y,cell.size.x,cell.size.y).intersection(Rect2(Vector2.ZERO,SIZE))
		if box.intersects(view.grow(slack)):
			result.append(box)
	result.sort_custom(func(a,b): return a.position.y<b.position.y or a.position.y==b.position.y and a.position.x<b.position.x)
	return result
