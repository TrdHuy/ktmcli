extends SceneTree
# Huy hiệu nhiệm vụ trên đầu NPC (KiemTheMobile#426): gói có đủ hai hình thì ui vẽ và game thôi phát hiệu ứng cũ, gói thiếu thì ngược lại.
# Không lúc nào hiện cả hai hay mất cả hai. Không cần hình game.
const Field = preload("res://src/game/field.gd")
const Kit = preload("res://src/ui/kit.gd")
const Marker = preload("res://src/ui/quest_marker.gd")
const Marks = preload("res://src/ui/quest_marks.gd")
const BASE := 0x7F000000
var failures := 0

class Pack:
	func bytes(_entry:String) -> PackedByteArray:
		return Image.create_empty(8,8,false,Image.FORMAT_RGBA8).save_webp_to_buffer()

class Labels:
	var layer = self
	var boxes := {}
	func vung(id:String) -> Rect2:
		return boxes.get(id,Rect2())

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func pack(names:Array) -> Dictionary:
	var pieces := {}
	for name in names:
		pieces[name] = {"rong":8,"cao":8,"pack":Pack.new()}
	return {"nhan-ten":pieces}

# Số hiệu ứng game phát cho một NPC đang có nhiệm vụ.
func auras(groups:Dictionary) -> int:
	var game = Field.new()
	root.add_child(game)
	game.visuals = {"kit":groups}
	game.creature_step({"monsters":{},"residents":{5:{1:5,2:42,5:150,6:120}},"npc_states":[{1:42,2:1}],"population":{},"steering":[],"rate":60},0.1)
	var count:int = game.magic.auras.size()
	game.free()
	return count

func places(marks:Control,states:Array,plates,change:={}) -> Array:
	var state := {"focus":Vector2.ZERO,"zoom":1.0,"display":PackedInt32Array([0,0,0,0]),"trial":{"actors":[]}}
	state.merge(change,true)
	var actors := []
	var residents := {}
	var tasks := []
	var headers := {}
	for i in states.size():
		var actor := [i+1,100+i,false]
		actors.append({"actor":actor,"pos":Vector2(200*i,600),"hostile":false,"portal":false})
		residents[i+1] = {1:i+1,2:100+i}
		tasks.append({1:100+i,2:states[i]})
		headers[actor] = {"id":str(i+1),"height":150.0,"ready":100,"name":"Xa Phu","title":""}
	var badge := PlaceholderTexture2D.new()
	marks.refresh(state,actors,residents,tasks,headers,plates,{"quest_badges":[badge,badge]},change.get("now",500))
	return marks.rows

func run():
	var both := Marker.PIECES.map(func(path): return path.get_file())
	for names in [[],both.slice(0,1),both.slice(1),both]:
		var kit := Kit.new(pack(names))
		var textures := {}
		kit.install(textures,{})
		var drawn:bool = textures.has("quest_badges")
		check(drawn==(names.size()==2),"ui dùng huy hiệu khi gói có %s"%[names])
		check(auras(pack(names))==(0 if drawn else 1),"game phát hiệu ứng cũ khi gói có %s"%[names])
	check(auras({})==1,"gói cũ không có nhóm nhãn")
	check(Marker.PIECES[1].ends_with("nhan") and Marker.PIECES[0].ends_with("tra"),"số lẻ là nhận, số chẵn là trả")
	check(not Marker.stamp(null,{},1,Vector2.ZERO,10),"thiếu hình thì báo để vẽ hình cũ")
	var marks := Marks.new()
	root.add_child(marks)
	var factor := minf(root.size.x/2230.0,root.size.y/1080.0)
	var labels := Labels.new()
	labels.boxes = {"q1":Rect2(-50,380,100,60)}
	var rows := places(marks,[1,2,3,4,5,6,0,7],labels)
	check(rows.map(func(row): return row[0])==[1,2,3,4,5,6],"sáu trạng thái có huy hiệu, 0 và số lạ thì không")
	var half := (Marks.SIDE/2+Marks.SWAY)*factor
	check(rows[0][1].y+half<380 and rows[0][1].x==0,"huy hiệu ở trên nhãn mới kể cả lúc nhấp nhô xuống")
	check(rows[1][1].y+half<450 and rows[1][1].x==200,"chưa có nhãn thì ở trên đầu")
	var bare:float = places(marks,[1],null,{"display":PackedInt32Array([0,0,0,1])})[0][1].y
	check(bare>places(marks,[1],null)[0][1].y,"nhãn cũ: tắt tên thì huy hiệu xuống sát đầu")
	check(places(marks,[1],null,{"now":50}).is_empty(),"nhãn chưa tới lúc hiện thì huy hiệu cũng chưa")
	check(places(marks,[1],null,{"trial":{"actors":[1]}}).is_empty(),"cảnh giới thiệu không có huy hiệu")
	marks.free()
	print("PASS quest badges replace the old aura only when both pictures are in the pack" if failures==0 else "FAILED %d"%failures)
	quit(mini(failures,1))
