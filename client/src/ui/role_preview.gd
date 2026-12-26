extends Panel

const GLOW_DELAY := 0.2
const ItemBox = preload("item_box.gd")
const POSITIONS := ["Mũ","Áo","Lưng","Vũ khí","Giày","Tay","Phù","Nhẫn","Liên",
	"Nang","Ngựa","Mặt nạ","Mật tịch","Trận","N.hành ấn","Phi phong","Quan ấn"]
const GRID := [[0,0],[0,1],[0,2],[4,0],[0,4],[0,3],[4,4],[4,2],[4,1],
	[4,3],[0,5],[1,0],[4,5],[1,5],[2,5],[3,0],[3,5]]
var glow := {}
var effects := {}
var age := 0.0
var glow_times := {}
var latest_glow := 0.0
var events := []
var equipment := []
var slots := {}
var model_id := -1
var waiting_for_pose := false
var male := false
var skin := {}
var frames := []
var frame := 0
var elapsed := 0.0
var repeat_wait := false
var scale_factor := 1.0
var stretch := Vector2.ONE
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

func release_model():
	set_process(false)
	model_id = -1
	male = false
	skin = {}
	glow = {}
	waiting_for_pose = false
	frames = []
	effects = {}
	material = null
	frame = 0
	elapsed = 0
	repeat_wait = false
	reset_glow()
	scale_factor = 1.0
	origin = Vector2.ZERO
	queue_redraw()

func update_model(id:int,look:Dictionary):
	var next:Dictionary = look.get("skin",{})
	var style:Dictionary = look.get("glow",{})
	var sex:bool = look.get("male",false)
	if next.is_empty():
		if model_id!=-1:
			release_model()
		return
	if model_id==id and male==sex and skin==next and style==glow:
		return
	# An equipment refresh can retain the old pose until all replacement
	# layers arrive. A different role must never inherit that pose.
	if model_id!=id or male!=sex:
		release_model()
	model_id = id
	male = sex
	skin = next.duplicate()
	glow = style.duplicate()
	waiting_for_pose = true

func reset_glow():
	age = 0.0
	glow_times.clear()
	latest_glow = 0.0

func restart_idle():
	frame = 0
	elapsed = 0
	repeat_wait = false
	reset_glow()
	observe_hands()
	set_process(is_visible_in_tree() and (frames.size()>1 or not effects.is_empty()))
	queue_redraw()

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
		fit(bounds)
	waiting_for_pose = false
	restart_idle()

func fit(bounds:Rect2):
	var area := preview_area()
	scale_factor = minf(area.size.x/bounds.size.x,area.size.y/bounds.size.y)
	origin = area.get_center()-bounds.get_center()*scale_factor

func _process(dt:float):
	if effects:
		if age<latest_glow:
			queue_redraw()
		age += dt
		if frames.size()==1 and age>=latest_glow:
			set_process(false)
	if frames.size()<2:
		return
	# The preview uses a 0.5 s idle and yields once before replaying.
	if repeat_wait:
		repeat_wait = false
		frame = 0
	else:
		elapsed += dt
		if elapsed+0.000001<0.5/frames.size():
			return
		elapsed = 0
		if frame+1==frames.size():
			repeat_wait = true
			return
		frame += 1
	observe_hands()
	queue_redraw()

# Each hand starts its own delay when its first sprite actually appears.
# A frame can be late and the same poses may be shared by other panels.
func observe_hands():
	if effects.is_empty() or glow_times.size()==2:
		return
	for index in effects.frames[frame]:
		var hand:int = frames[frame][index][3]
		if not glow_times.has(hand):
			latest_glow = age+GLOW_DELAY
			glow_times[hand] = latest_glow

func glow_ready(index:int) -> bool:
	return age+0.000001>=glow_times[frames[frame][index][3]]

func _draw():
	if frames.is_empty():
		return
	var layers:Dictionary = effects.frames[frame] if effects else {}
	draw_set_transform(origin,0,stretch*scale_factor)
	for i in frames[frame].size():
		var part:Array = frames[frame][i]
		if layers.has(i) and glow_ready(i):
			draw_multimesh(layers[i].mesh,part[1])
			continue
		var box:Array = part[2]
		var extent := Vector2(box[2],box[3])
		draw_texture_rect_region(part[1],Rect2(Vector2(box[4],box[5]),extent),Rect2(Vector2(box[0],box[1]),extent))
	draw_set_transform(Vector2.ZERO)
