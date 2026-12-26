extends RefCounted

const LEFT := 8
const RIGHT := 9
const BOTH := [11,16,22,23]
const DELAY := 0.2
const REGION_LIMIT := 256

# Each draw binds its own atlas and instance data, so previews can share this material.
var material := preload("equipment_glow.tres")
var active := {}
var clipped := {}
var regions := {}
var time := 0.0

static func enabled(style:Dictionary) -> bool:
	return not style.is_empty() and style.star.a>0

static func coefficient(style:Dictionary) -> Color:
	# The source material multiplies both the RGB and alpha channels by brightness.
	# Leader, OtherRole and RolePreview set the shader's alpha threshold to 1.
	var color:Color = style.to
	var amount:float = style.threshold*style.threshold*color.a/100.0
	return Color(color.r*amount,color.g*amount,color.b*amount,1)

func clear():
	active.clear()
	clipped.clear()

func forget(id:int):
	active.erase(id)
	clipped.erase(id)

# A wardrobe reload replaces both hand renderers even if their tint is unchanged.
func reload_at(id:int,frame:int):
	if active.has(id):
		active[id].reload_frame = frame

func stale(actor:Dictionary,style:Dictionary) -> bool:
	return not actor or actor.style!=style or (actor.has("reload_frame") and Engine.get_process_frames()>=actor.reload_frame)

# Leaving the viewport doesn't disable a character. Retain only its
# per-hand start times while it is still reported by the scene.
func outside(id:int,style:Dictionary,prefs:Array):
	var actor:Dictionary = active.get(id,{})
	if stale(actor,style) or (prefs.size()>6 and prefs[6]!=0) or (prefs.size()>13 and prefs[13]!=0):
		return
	if not actor.has("clipped"):
		for layer in actor.layers.values():
			layer.mesh = null
		actor.clipped = true
	clipped[id] = actor

func begin(data:Dictionary) -> ShaderMaterial:
	var prefs:Array = data.get("display",[])
	var now:float = data.get("glow_elapsed",data.get("elapsed",0.0))
	if now<time:
		clear()
	time = now
	var current := {}
	if (prefs.size()<=13 or prefs[13]==0) and (prefs.size()<=5 or prefs[5]==0):
		prepare(current,0,data.get("glow",{}),data.get("outfit",[]))
	for player in data.get("players",[]):
		var settings:Array = player.get("prefs",prefs)
		if (settings.size()<=13 or settings[13]==0) and (settings.size()<=6 or settings[6]==0):
			if player.has("glow") and player.has("parts"):
				prepare(current,player.id,player.glow,player.parts)
	var visible := not current.is_empty()
	if clipped:
		current.merge(clipped)
		clipped.clear()
	active = current
	return material if visible else null

func prepare(current:Dictionary,id:int,style:Dictionary,parts:Array):
	if not enabled(style):
		return
	var actor:Dictionary = active.get(id,{})
	if stale(actor,style):
		actor = {"style":style.duplicate(),"color":coefficient(style),"layers":{}}
	actor.erase("clipped")
	current[id] = actor
	for part in parts:
		if part.size()<4 or not part[1]:
			continue
		var side:int = part[3]
		if side!=RIGHT and not (side==LEFT and int(style.get("category",-1)) in BOTH):
			continue
		if not actor.layers.has(side):
			actor.layers[side] = {"start":time,"mesh":null}

func quad(box:Array,atlas:Vector2) -> ArrayMesh:
	var rect := Rect2(box[0],box[1],box[2],box[3])
	var key := [atlas,rect]
	if not regions.has(key):
		var a := rect.position/atlas
		var b := rect.end/atlas
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([a,Vector2(b.x,a.y),Vector2(a.x,b.y),b])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,arrays)
		if regions.size()>=REGION_LIMIT:
			regions.erase(regions.keys()[0])
		regions[key] = mesh
	return regions[key]

func batch(id:int,part:Array,point:Vector2,tint:Color) -> MultiMesh:
	if not active.has(id) or part.size()<4 or not part[1]:
		return null
	var actor:Dictionary = active[id]
	if actor.has("clipped"):
		return null
	var state:Dictionary = actor.layers.get(int(part[3]),{})
	if not state or time+0.000001<state.start+DELAY:
		return null
	var mesh:MultiMesh = state.mesh
	if not mesh:
		mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_2D
		mesh.use_custom_data = true
		mesh.use_colors = true
		mesh.instance_count = 1
		mesh.set_instance_custom_data(0,actor.color)
		state.mesh = mesh
	var box:Array = part[2]
	var surface := quad(box,part[1].get_size())
	if mesh.mesh!=surface:
		mesh.mesh = surface
	var at := point+Vector2(box[4],box[5])
	mesh.set_instance_transform_2d(0,Transform2D(Vector2(box[2],0),Vector2(0,box[3]),at))
	mesh.set_instance_color(0,tint)
	return mesh

# Compile immutable draw data for one standing cycle, leaving shared wardrobe frames untouched.
static func preview(poses:Array,style:Dictionary) -> Dictionary:
	if not enabled(style) or poses.is_empty():
		return {}
	var effect := new()
	var starts := {}
	var frames := []
	effect.time = DELAY
	for index in poses.size():
		var pose:Array = poses[index]
		var layers := {}
		effect.prepare(effect.active,index,style,pose)
		for i in pose.size():
			var part:Array = pose[i]
			if part.size()<4 or not effect.active[index].layers.has(part[3]):
				continue
			var state:Dictionary = effect.active[index].layers[part[3]]
			state.start = 0.0
			var mesh := effect.batch(index,part,Vector2.ZERO,Color.WHITE)
			if mesh:
				var ready:float = starts.get_or_add(part[3],DELAY+index*0.5/poses.size())
				layers[i] = {"mesh":mesh,"ready":ready}
		frames.append(layers)
	return {"material":effect.material,"frames":frames} if starts else {}
