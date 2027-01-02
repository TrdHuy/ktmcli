# Vật của map đang thấy: bỏ vật ngoài khung, giữ độ mờ của từng tán và vẽ.
extends RefCounted

const Prop = preload("contract/prop.gd")
# Dấu của vật lay trong INSTANCE_CUSTOM.a, xem equipment_glow.gdshader.
const SWAY := 2.0
# Mọi nhịp trong shader là bội của 0,05 rad/giây nên quay đúng một vòng sau chừng này giây. Đếm lại để số không lớn dần.
const PERIOD := TAU/0.05
# Loại lạ đã ghi log.
static var strange := {}
static var quad:ArrayMesh = null
var visible:Array[Prop] = []
# Prop -> chỗ hình trên màn, và độ rõ của tán chưa rõ hẳn.
var boxes := {}
var fades := {}
# Prop -> MultiMesh mang tham số lay, chỉ của vật đang thấy. Vật vẽ đứng yên thì null.
var meshes := {}
var time := 0.0
var origin := Vector2.ZERO

func clear():
	visible = []
	boxes = {}
	fades = {}
	meshes = {}

func sample(frame:Dictionary):
	var scenery:Array = frame.get("scenery",[])
	visible = []
	boxes = {}
	var now:float = frame.get("elapsed",0.0)
	var change:float = maxf(0.0,now-time)*(1.0-Prop.FADED)/Prop.FADE_SECONDS
	time = now
	if scenery.is_empty():
		fades = {}
		meshes = {}
		return
	origin = frame.origin
	var area:Rect2 = frame.area
	var next := {}
	var kept := {}
	for i in scenery.size():
		var prop:Prop = scenery[i]
		var box := Rect2(origin+Vector2(prop.box.position.x,-prop.box.end.y),prop.box.size)
		if not box.intersects(area):
			continue
		visible.append(prop)
		boxes[prop] = box
		kept[prop] = meshes[prop] if meshes.has(prop) else sway(prop,i)
		var shown:float = move_toward(fades.get(prop,1.0),Prop.FADED if prop.faded else 1.0,change)
		if shown<1.0:
			next[prop] = shown
	fades = next
	meshes = kept

# Thứ tự của vật trong gói tạo pha lay, để hai cây cạnh nhau không lay giống nhau.
func sway(prop:Prop,index:int) -> MultiMesh:
	if prop.kind in Prop.STILL:
		return null
	if prop.kind not in Prop.KINDS:
		if not strange.has(prop.kind):
			strange[prop.kind] = true
			print("SCENERY_KIND unknown=",prop.kind)
		return null
	if not quad:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE])
		arrays[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_VERTEX]
		quad = ArrayMesh.new()
		quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,arrays)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_custom_data = true
	mesh.use_colors = true
	mesh.instance_count = 1
	mesh.mesh = quad
	mesh.set_instance_custom_data(0,custom(prop,index))
	return mesh

func custom(prop:Prop,index:int) -> Color:
	return Color(index,maxf(prop.box.end.y-prop.foot.y,1.0),prop.hinge,SWAY)

# Đồng hồ của gió là đồng hồ của cảnh, nên dừng cảnh là cây đứng.
func blow(material:ShaderMaterial):
	material.set_shader_parameter("wind_time",fposmod(time,PERIOD))

# units đã xếp theo order(), mục cuối của mỗi dòng là Vector3(chỗ chân, ...). Bằng chỗ chân thì vật nằm sau người.
func arrange(units:Array):
	for prop in visible:
		var foot := origin.y-prop.foot.y
		units.append([Vector2(boxes[prop].position.x,foot),prop,Vector3(foot,-INF,-1)])
	units.sort_custom(func(a,b): return a[2]<b[2])

func draw(canvas:CanvasItem,prop:Prop):
	var tint := Color(1,1,1,fades.get(prop,1.0))
	var box:Rect2 = boxes[prop]
	var mesh:MultiMesh = meshes[prop]
	if not mesh:
		canvas.draw_texture_rect(prop.image,box,false,tint)
		return
	mesh.set_instance_transform_2d(0,Transform2D(Vector2(box.size.x,0),Vector2(0,box.size.y),box.position))
	mesh.set_instance_color(0,tint)
	canvas.draw_multimesh(mesh,prop.image)
