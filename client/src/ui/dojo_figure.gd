# Nhân vật múa chiêu trong chuỗi tân thủ (KiemTheMobile#517). Dữ liệu ghi ở PanelView, mục dojo_show: poses và effect cùng nhịp, mỗi giây RATE khung.
extends Control

const RATE := 20.0
# Ô chứa nhân vật đứng, theo điểm của hình: tâm ngang, chân, chiều cao.
const BODY := Vector3(-5,41,98)

var poses := []
var effect := []
var clock := 0.0
var shown := 0
var tall := 0.0                # chiều cao nhân vật trên màn
var feet := Vector2.ZERO       # chỗ đặt chân trong ô này
var calm := false              # giảm chuyển động: đứng yên, không có hiệu ứng

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))

func play(frames:Array,sparks:Array):
	poses = frames
	effect = sparks
	clock = 0.0
	shown = 0
	queue_redraw()

func _process(delta:float):
	if not poses:
		return
	clock += delta
	var next := poses.size()-1 if calm else int(clock*RATE)%poses.size()
	if next!=shown:
		shown = next
		queue_redraw()

func _draw():
	if not poses:
		return
	var fit := tall/BODY.z
	draw_set_transform(feet-Vector2(BODY.x,BODY.y)*fit,0,Vector2.ONE*fit)
	for part in poses[shown]:
		stamp(part[1],part[2])
	if not calm and shown<effect.size() and effect[shown]:
		stamp(effect[shown][0],effect[shown][1])
	draw_set_transform(Vector2.ZERO)

func stamp(picture:Texture2D,box:Array):
	var extent := Vector2(box[2],box[3])
	draw_texture_rect_region(picture,Rect2(Vector2(box[4],box[5]),extent),Rect2(Vector2(box[0],box[1]),extent))
