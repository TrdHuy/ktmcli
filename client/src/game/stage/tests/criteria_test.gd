extends RefCounted

# Tiêu chí xong của stage, với một con quái và hình dựng tại chỗ. Hình cả cảnh do scripts/test_game_module.gd so.
const Stage = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Phần có contract nhưng chưa cài. KTM_CRITERIA=1 thì báo lỗi, bình thường chỉ ghi ra.
func built(maker:String) -> bool:
	if door.get_script_method_list().any(func(m): return m.name==maker):
		return true
	if OS.get_environment("KTM_CRITERIA")=="1":
		problems.append("module.gd chưa có %s()"%maker)
	else:
		print("CHỜ CÀI ĐẶT ",maker,"()")
	return false

func run(root:Node):
	var stage:Stage.Stage = door.call("make")
	root.add_child(stage)
	var rows := [[7,100,"Sói",10.0,10.0,0,true]]
	var alive := {7:{"point":Vector2(10,10),"facing":0,"depth":0.0,"tint":Color.WHITE,"action":"normalstand1","phase":0.0,"period":1.0,"left":0.0}}
	var display := []
	display.resize(16)
	display.fill(0)
	var area := Rect2(-100,-100,200,200)
	check(not stage.live() and stage.frame().is_empty(),"mới dựng thì cảnh trống")
	stage.enter(true,[],{})
	var turn := stage.generation()
	stage.set_rows(rows)
	stage.set_monsters(alive,{})
	stage.collect(area,Vector2.ZERO)
	check(stage.live() and stage.onscreen().size()==1,"quái trong khung nhìn thì có mặt")
	if stage.onscreen().size()==1:
		var entry:Dictionary = stage.onscreen()[0]
		check(entry.has_all(["actor","key","pos","depth","tint","title","phase","hostile","portal"]) and entry.actor[0]==7 and entry.hostile,"mục có đủ khóa")
		check(not stage.entry_drawn(entry),"chưa có hình thì chưa vẽ được")
		var request := stage.next_clip(display)
		check(request.get("generation")==turn and stage.next_clip(display).is_empty(),"hỏi hình một lần")
		var image := ImageTexture.create_from_image(Image.create_empty(8,8,false,Image.FORMAT_RGBA8))
		stage.complete(request,{"image":image,"frames":[[0,0,8,8,0,0]]})
		stage.collect(area,Vector2.ZERO)
		stage.animate(0.0,display)
		check(stage.entry_drawn(stage.onscreen()[0]),"có hình thì vẽ được")
	stage.enter(false,[],{})
	check(not stage.live() and stage.generation()!=turn and stage.rows().is_empty() and stage.gates().is_empty(),"rời map thì bỏ hết đám đông")
	stage.release()
	check(stage.glow_preview([],{}).is_empty(),"không có vũ khí phát sáng thì không có gì vẽ thêm")
	stage.queue_free()
	var trail:Stage.Trail = door.call("make_trail")
	trail.advance(0.1)
	trail.clear()
	if built("make_air"):
		var air:Stage.Air = door.call("make_air")
		root.add_child(air)
		air.render(Vector2.ZERO,area,0.0)
		air.open({"smoke":PackedVector2Array([Vector2.ZERO]),"lamps":PackedVector2Array([Vector2.ZERO]),"petals":PackedVector3Array([Vector3(0,0,50)])})
		air.render(Vector2.ZERO,area,0.1)
		air.close()
		air.render(Vector2.ZERO,area,0.2)
		air.queue_free()
	return problems
