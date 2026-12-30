extends Node
# Cửa sổ hiện và tan như mực thấm giấy (KiemTheMobile#416). Cả cửa sổ dùng chung một vật liệu nên không thêm lần vẽ nào.
# Lúc tan thì cửa sổ đã đóng thật: `visible` là false và không nhận chạm. Chỉ có hình cũ được giữ trên màn thêm tan_ms.
const PressMotion = preload("press_motion.gd")
const SHADER = preload("muc-loang.gdshader")
const POOL := 4
const RISE := Vector2(0,18)                                  # cửa sổ mở thì trồi lên và nở ra từng này, như trang thử
const SHRUNK := 0.965
const FADE_MS := 160                                         # giảm chuyển động hoặc hết vật liệu thì chỉ mờ dần
var table:Dictionary
var spare:Array[ShaderMaterial] = []
var running:Array[Dictionary] = []

func _init(values:Dictionary,grain:Texture2D):
	table = values
	for i in POOL:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("vet",grain)
		spare.append(material)
	set_process(false)

func ink(grain:Texture2D):
	for material in spare+running.map(func(row): return row.material):
		if material:
			material.set_shader_parameter("vet",grain)

# Cửa sổ vừa hiện nhưng nội dung có thể còn đổi trong khung này: giấu hình tới lúc turn().
func hold(window:Control):
	stop(window)
	dim(window,0.0)

func turn(window:Control,closing:bool):
	stop(window)
	var row := {"window":window,"material":null,"nodes":[],"seen":[],"closing":closing,"ms":0.0,"span":float(FADE_MS)}
	if not table.chung.giam_chuyen_dong and spare and not window.material and not window.use_parent_material:
		var values:Dictionary = table.hien.cua_so
		row.material = spare.pop_back()
		row.span = float(values.tan_ms if closing else values.ms)
		row.material.set_shader_parameter("quet",values.quet)
		window.material = row.material
		PressMotion.share(window,row.nodes)
	if closing:
		linger(window,row.seen)
	running.append(row)
	paint(row)
	set_process(true)

# Node ẩn vẫn còn nét vẽ cũ, nên cho hiện lại ở tầng vẽ là thấy.
func linger(node:CanvasItem,seen:Array):
	RenderingServer.canvas_item_set_visible(node.get_canvas_item(),true)
	seen.append(node)
	for child in node.get_children():
		if child is CanvasItem and child.visible:
			linger(child,seen)

func _process(delta:float):
	for i in range(running.size()-1,-1,-1):
		var row := running[i]
		row.ms += delta*1000.0
		if not is_instance_valid(row.window) or row.ms>=row.span or not (row.closing or row.window.is_visible_in_tree()):
			finish(row)
		else:
			paint(row)

func paint(row:Dictionary):
	var window:Control = row.window
	var part := minf(1.0,row.ms/row.span)*PI/2
	var shown := cos(part) if row.closing else sin(part)
	dim(window,1.0 if row.material else shown)
	if row.material:
		var place := window.get_global_transform()*Rect2(Vector2.ZERO,window.size)
		row.material.set_shader_parameter("o",Vector4(place.position.x,place.position.y,place.size.x,place.size.y))
		row.material.set_shader_parameter("hien",shown)
		if not row.closing:
			window.offset_transform_enabled = true
			window.offset_transform_visual_only = true
			window.offset_transform_pivot_ratio = Vector2(0.5,0.5)
			window.offset_transform_position = RISE*(1.0-shown)
			window.offset_transform_scale = Vector2.ONE*lerpf(SHRUNK,1.0,shown)

static func dim(window:Control,alpha:float):
	RenderingServer.canvas_item_set_modulate(window.get_canvas_item(),window.modulate*Color(1,1,1,alpha))

func stop(window:Control):
	for row in running:
		if is_same(row.window,window):
			finish(row)
			return

func finish(row:Dictionary):
	running.erase(row)
	for node in row.nodes:
		if is_instance_valid(node):
			node.use_parent_material = false
	for node in row.seen:
		if is_instance_valid(node):
			RenderingServer.canvas_item_set_visible(node.get_canvas_item(),node.is_visible_in_tree())
	if row.material:
		spare.append(row.material)
	if is_instance_valid(row.window):
		if row.material:
			row.window.material = null
			row.window.offset_transform_enabled = false
		dim(row.window,1.0)
	if not running:
		set_process(false)
