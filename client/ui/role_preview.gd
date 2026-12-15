extends Panel

const ItemBox = preload("res://ui/item_box.gd")
const POSITIONS := ["Mũ","Áo","Lưng","Vũ khí","Giày","Tay","Phù","Nhẫn","Liên",
	"Nang","Ngựa","Mặt nạ","Mật tịch","Trận","N.hành ấn","Phi phong","Quan ấn"]
const GRID := [[0,0],[0,1],[0,2],[4,0],[0,4],[0,3],[4,4],[4,2],[4,1],
	[4,3],[0,5],[1,0],[4,5],[1,5],[2,5],[3,0],[3,5]]
var glow := {}
var effects := {}
var age := 0.0
var events := []
var equipment := []
var slots := {}
var male := false
var skin := {}
var frames := []
var frame := 0
var elapsed := 0.0
var scale_factor := 1.0
var origin := Vector2.ZERO

func label_at(point:Vector2,extent:Vector2,font_size:int) -> Label:
	var label := Label.new()
	label.position = point
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override("font_size",font_size)
	add_child(label)
	return label

func preview_area() -> Rect2:
	return Rect2(517,153,238,320)

func animate(poses:Array,preview:Dictionary={}):
	if not visible or skin.is_empty() or poses.is_empty():
		return
	frames = poses
	effects = preview
	material = preview.get("material")
	var bounds := Rect2()
	for pose in frames:
		for part in pose:
			var box:Array = part[2]
			var rect := Rect2(box[4],box[5],box[2],box[3])
			bounds = bounds.merge(rect) if bounds.has_area() else rect
	if bounds.has_area():
		var area := preview_area()
		scale_factor = minf(area.size.x/bounds.size.x,area.size.y/bounds.size.y)
		origin = area.get_center()-bounds.get_center()*scale_factor
	frame = 0
	elapsed = 0
	set_process(frames.size()>1 or not effects.is_empty())
	queue_redraw()

func _process(dt:float):
	if effects and age<0.7:
		age += dt
		queue_redraw()
		if frames.size()==1 and age>=0.7:
			set_process(false)
	elapsed = fmod(elapsed+dt,0.5)
	var next := floori(elapsed*2*frames.size())
	if next!=frame:
		frame = next
		queue_redraw()

func _draw():
	if frames.is_empty():
		return
	var layers:Dictionary = effects.frames[frame] if effects else {}
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	for i in frames[frame].size():
		var part:Array = frames[frame][i]
		if layers.has(i) and age>=layers[i].ready:
			draw_multimesh(layers[i].mesh,part[1])
			continue
		var box:Array = part[2]
		var extent := Vector2(box[2],box[3])
		draw_texture_rect_region(part[1],Rect2(Vector2(box[4],box[5]),extent),Rect2(Vector2(box[0],box[1]),extent))
	draw_set_transform(Vector2.ZERO)
