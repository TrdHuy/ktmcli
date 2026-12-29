# Vật của map đang thấy: bỏ vật ngoài khung, giữ độ mờ của từng tán và vẽ.
extends RefCounted

const Prop = preload("contract/prop.gd")
var visible:Array[Prop] = []
# Prop -> chỗ hình trên màn, và độ rõ của tán chưa rõ hẳn.
var boxes := {}
var fades := {}
var time := 0.0
var origin := Vector2.ZERO

func clear():
	visible = []
	boxes = {}
	fades = {}

func sample(frame:Dictionary):
	var scenery:Array = frame.get("scenery",[])
	visible = []
	boxes = {}
	var now:float = frame.get("elapsed",0.0)
	var change:float = maxf(0.0,now-time)*(1.0-Prop.FADED)/Prop.FADE_SECONDS
	time = now
	if scenery.is_empty():
		fades = {}
		return
	origin = frame.origin
	var area:Rect2 = frame.area
	var next := {}
	for prop:Prop in scenery:
		var box := Rect2(origin+Vector2(prop.box.position.x,-prop.box.end.y),prop.box.size)
		if not box.intersects(area):
			continue
		visible.append(prop)
		boxes[prop] = box
		var shown:float = move_toward(fades.get(prop,1.0),Prop.FADED if prop.faded else 1.0,change)
		if shown<1.0:
			next[prop] = shown
	fades = next

# units đã xếp theo order(), mục cuối của mỗi dòng là Vector3(chỗ chân, ...). Bằng chỗ chân thì vật nằm sau người.
func arrange(units:Array):
	for prop in visible:
		var foot := origin.y-prop.foot.y
		units.append([Vector2(boxes[prop].position.x,foot),prop,Vector3(foot,-INF,-1)])
	units.sort_custom(func(a,b): return a[2]<b[2])

func draw(canvas:CanvasItem,prop:Prop):
	canvas.draw_texture_rect(prop.image,boxes[prop],false,Color(1,1,1,fades.get(prop,1.0)))
