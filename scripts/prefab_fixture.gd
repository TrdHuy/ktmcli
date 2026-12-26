extends RefCounted
# Bố cục tự viết cho các bài thử bảng dựng từ prefab: chỉ dùng chung tên node với prefab thật, không lấy gì của game.
const WHITE := [1.0,1.0,1.0,1.0]
const CANVAS := Vector2(2230,1080)

var tree := {"name":"Root","rect":[0,0,CANVAS.x,CANVAS.y],"children":[]}

func words(path:String,box:=[0,0,300,40],extra:={}):
	put(path,{"rect":box,"text":{"value":"mẫu","size":24.0,"color":[0,1,0,1],"align":["left","middle"],"wrap":false,"overflow":"show"}.merged(extra,true)})

func picture(path:String,box:=[0,0,100,60],extra:={}):
	put(path,{"rect":box,"image":{"sprite":"a/off","color":WHITE}}.merged(extra,true))

# Nút đổi hình khi bị khóa, như UIButtonSprite.
func button(path:String,box:=[0,0,100,60],extra:={}):
	picture(path,box,{"button":{"swap":{"target":path,"normal":"a/on","disabled":"a/off"}}}.merged(extra,true))

func toggle(path:String,box:=[0,0,100,60],group:="",extra:={}):
	var state := {"on":false,"swap":{"target":path,"off":"a/off","on":"a/on"}}
	if group:
		state.group = group
	picture(path,box,{"toggle":state}.merged(extra,true))

# Danh sách cuộn: khung, khung nhìn và phần cuộn. list là đường dẫn phần cuộn.
func scroll(list:String,box:=[0,0,400,400],flow:={"kind":"column","padding":[0,0,0,0],"gap":10.0}):
	var view := list.get_base_dir()
	put(view.get_base_dir(),{"rect":box,"scroll":{"content":list,"viewport":view,"axes":[flow.kind=="row",flow.kind!="row"]}})
	put(view,{"rect":[0,0,box[2],box[3]],"anchor":[0,0,1,1],"clip":true})
	put(list,{"rect":[0,0,box[2],0],"anchor":[0,0,1,0],"flow":flow})

# Thêm hoặc sửa node ở đường dẫn, tự tạo các node cha còn thiếu.
func put(path:String,node:Dictionary):
	var parent := tree
	var names := path.split("/")
	for name in names.slice(0,-1):
		parent = child(parent,name)
	child(parent,names[-1]).merge(node,true)

func child(parent:Dictionary,name:String) -> Dictionary:
	if not parent.has("children"):
		parent.children = []
	for found in parent.children:
		if found.name==name:
			return found
	parent.children.append({"name":name,"rect":[0,0,CANVAS.x,CANVAS.y]})
	return parent.children.back()

# without: bỏ hẳn một node, để thử gói thiếu phần cần dùng.
func layout(without:="") -> Dictionary:
	var root := tree.duplicate(true)
	if without:
		var parent := root
		for name in without.split("/").slice(0,-1):
			parent = child(parent,name)
		parent.children = parent.children.filter(func(found): return found.name!=without.get_file())
	return {"canvas":CANVAS,"root":root,"sprites":{"a/off":[0,0,8,8],"a/on":[8,0,8,8]},"font":null,
		"sheet":ImageTexture.create_from_image(Image.create(16,8,false,Image.FORMAT_RGBA8))}

# Bố cục thật trong gói nội dung đã dựng ở out/http. Rỗng khi máy chưa có gói hoặc gói cũ hơn bảng này.
static func real(panel:String) -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../out/http/v2/world.zip").simplify_path()
	var zip := ZIPReader.new()
	if not FileAccess.file_exists(path) or zip.open(path)!=OK:
		return {}
	return load("res://src/infra/content/panel_layouts.gd").read(zip).get(panel,{})

# Bấm thật vào giữa một Control, qua đúng đường nhận chạm của Godot.
static func tap(root:Window,control:Control):
	await root.get_tree().process_frame
	var point:Vector2 = control.get_global_transform_with_canvas()*(control.size/2)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
